//
//  ArmController.swift
//  HORUS ARM
//
//  The single source of truth for the four axis targets. Precision sliders,
//  the two joysticks and the presets all mutate the same state, and every
//  outgoing movement is funnelled through one throttled `ALL:` transmitter.
//
//  Feedback loops are prevented explicitly: positions received from the ESP32
//  are applied with `isApplyingRemotePosition` raised, and nothing transmits
//  while that flag is set.
//

import Foundation
import Combine

enum ControlMode: String, CaseIterable, Identifiable {
    case precision
    case dual

    var id: String { rawValue }

    var localizationKey: String {
        switch self {
        case .precision: return "mode_precision"
        case .dual: return "mode_dual"
        }
    }

    var symbolName: String {
        switch self {
        case .precision: return "slider.horizontal.3"
        case .dual: return "dpad.fill"
        }
    }
}

final class ArmController: ObservableObject {

    // MARK: Published state

    @Published private(set) var pose: ArmPose = .home
    @Published private(set) var speed: Int = ArmCommand.defaultSpeed
    @Published private(set) var isApplyingRemotePosition = false
    @Published var controlMode: ControlMode = .precision {
        didSet {
            guard oldValue != controlMode else { return }
            stopJoysticks()
            Haptics.selectionChanged()
        }
    }

    /// True when commands can actually reach the arm.
    @Published private(set) var canControl = false
    /// The most recent line from the ESP32, ready for the diagnostics panel.
    @Published private(set) var lastResponseText: String = ""
    /// Localization key describing the last response category.
    @Published private(set) var lastResponseKey: String = "diag_no_data"
    /// Raised briefly whenever a fresh POS: frame lands, for micro-interactions.
    @Published private(set) var positionUpdateCounter: Int = 0

    let ble: BLEManager

    // MARK: Private state

    private let throttle: MovementThrottle
    private var flushTimer: Timer?

    /// Continuous (sub-degree) targets used by joystick integration so slow
    /// deflections are not lost to integer rounding.
    private var continuousTargets: [ArmAxis: Double] = [:]

    private var joystickTimer: Timer?
    private var rawInput: [JoystickSide: JoystickVector] = [:]
    private var smoothedInput: [JoystickSide: JoystickVector] = [:]
    private var engagedSides: Set<JoystickSide> = []
    private var movedSinceEngage: Set<JoystickSide> = []
    private var axesAtLimit: Set<ArmAxis> = []
    private var lastTickTime: TimeInterval?

    private var cancellables = Set<AnyCancellable>()

    // MARK: Init

    init(ble: BLEManager, throttle: MovementThrottle = MovementThrottle()) {
        self.ble = ble
        self.throttle = throttle
        syncContinuousTargets()

        ble.responses
            .sink { [weak self] response in self?.handle(response) }
            .store(in: &cancellables)

        Publishers.CombineLatest(ble.statePublisher, ble.readinessPublisher)
            .sink { [weak self] state, ready in
                self?.updateControlAvailability(state: state, ready: ready)
            }
            .store(in: &cancellables)
    }

    deinit {
        flushTimer?.invalidate()
        joystickTimer?.invalidate()
    }

    // MARK: - Availability

    private func updateControlAvailability(state: BLEConnectionState, ready: Bool) {
        let available = state.isConnected && ready
        guard canControl != available else { return }
        canControl = available

        if !available {
            // The link is gone: freeze. Nothing queued may fire on reconnect.
            stopJoysticks()
            cancelPendingMovement()
            IdleTimerCoordinator.shared.setConnected(false)
        } else {
            IdleTimerCoordinator.shared.setConnected(true)
        }
    }

    // MARK: - Incoming

    private func handle(_ response: ArmResponse) {
        switch response {
        case .position(let remote):
            applyRemotePosition(remote)
            lastResponseKey = "diag_position"
            positionUpdateCounter &+= 1
        case .ok(let what):
            lastResponseKey = "diag_ack"
            if what == "STOP" { cancelPendingMovement() }
        case .pong:
            lastResponseKey = "diag_pong"
        case .error:
            lastResponseKey = "diag_error"
            Haptics.warning()
        case .unknown:
            lastResponseKey = "diag_unknown"
        }
        lastResponseText = ble.lastReceivedLine
    }

    /// Applies a position reported by the arm. This never transmits: the guard
    /// flag makes any accidental write path a no-op, and the pending pose is
    /// left untouched so an in-progress drag still wins.
    private func applyRemotePosition(_ remote: ArmPose) {
        isApplyingRemotePosition = true
        pose = remote.clamped
        syncContinuousTargets()
        isApplyingRemotePosition = false
    }

    // MARK: - Precision controls

    func setAxis(_ axis: ArmAxis, to value: Int) {
        guard !isApplyingRemotePosition else { return }
        let clamped = axis.clamp(value)
        guard pose[axis] != clamped else { return }
        pose[axis] = clamped
        continuousTargets[axis] = Double(clamped)
        IdleTimerCoordinator.shared.noteActivity()
        transmitPose()
    }

    /// Movement speed in degrees per second. Not transmitted until committed.
    func setSpeed(_ value: Int) {
        let clamped = ArmCommand.clampSpeed(value)
        guard speed != clamped else { return }
        speed = clamped
    }

    /// Sends `SPEED:` — called when the speed slider drag ends.
    func commitSpeed() {
        guard canControl else { return }
        ble.send(.speed(speed))
        IdleTimerCoordinator.shared.noteActivity()
    }

    // MARK: - Actions

    var needsHomeConfirmation: Bool {
        pose.maximumDeviation(from: .home) > 30
    }

    func home() {
        guard canControl else { return }
        cancelPendingMovement()
        stopJoysticks()
        ble.send(.home)
        // The firmware moves to the home pose; mirror it locally without
        // emitting an ALL: command of our own.
        isApplyingRemotePosition = true
        pose = .home
        syncContinuousTargets()
        isApplyingRemotePosition = false
        Haptics.light()
        IdleTimerCoordinator.shared.noteActivity()
    }

    /// Emergency freeze. Always allowed while a peripheral is attached, never
    /// throttled, and it clears anything waiting to be transmitted.
    func emergencyStop() {
        cancelPendingMovement()
        stopJoysticks()
        ble.sendEmergencyStop()
        Haptics.emergency()
    }

    func toggleGripper() {
        guard canControl else { return }
        let target = pose.isGripperClosed ? ArmPose.gripperOpen : ArmPose.gripperClosed
        setAxis(.gripper, to: target)
        Haptics.light()
    }

    /// Applies a stored pose as a single, safe `ALL:` command.
    func apply(preset: ArmPreset) {
        guard canControl else { return }
        cancelPendingMovement()
        stopJoysticks()
        let safe = preset.pose.clamped
        pose = safe
        syncContinuousTargets()
        ble.send(.all(safe))
        throttleMarkImmediateSend(safe)
        Haptics.medium()
        IdleTimerCoordinator.shared.noteActivity()
    }

    func requestPosition() {
        guard canControl else { return }
        ble.send(.get)
    }

    func ping() {
        guard canControl else { return }
        ble.send(.ping)
    }

    // MARK: - Transmission

    private func transmitPose() {
        guard canControl, !isApplyingRemotePosition else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if let ready = throttle.submit(pose, now: now) {
            ble.send(.all(ready))
        } else {
            scheduleFlush()
        }
    }

    /// Keeps the throttle window aligned when a pose is sent outside `submit`.
    private func throttleMarkImmediateSend(_ pose: ArmPose) {
        _ = throttle.submit(pose, now: ProcessInfo.processInfo.systemUptime)
    }

    private func scheduleFlush() {
        guard flushTimer == nil else { return }
        let delay = max(throttle.remainingDelay(now: ProcessInfo.processInfo.systemUptime), 0.005)
        // Scheduled in common modes so it keeps firing while a slider or
        // joystick drag has the run loop in tracking mode.
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.flushTimer = nil
            guard self.canControl else {
                self.throttle.cancelPending()
                return
            }
            if let pose = self.throttle.flush(now: ProcessInfo.processInfo.systemUptime) {
                self.ble.send(.all(pose))
            } else if self.throttle.hasPendingPose {
                self.scheduleFlush()
            }
        }
        flushTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    /// Drops any movement that has not left the device yet.
    func cancelPendingMovement() {
        throttle.cancelPending()
        flushTimer?.invalidate()
        flushTimer = nil
        ble.cancelQueuedMovementCommands()
    }

    private func syncContinuousTargets() {
        for axis in ArmAxis.allCases {
            continuousTargets[axis] = Double(pose[axis])
        }
        axesAtLimit.removeAll()
    }

    // MARK: - Joysticks

    /// Called continuously while a stick is held.
    func updateJoystick(_ side: JoystickSide, vector: JoystickVector) {
        guard canControl else { return }
        rawInput[side] = vector
        if engagedSides.insert(side).inserted {
            smoothedInput[side] = .zero
        }
        IdleTimerCoordinator.shared.noteActivity()
        startJoystickTimerIfNeeded()
    }

    /// Called when the finger lifts: the knob recentres, the arm stays put.
    func releaseJoystick(_ side: JoystickSide) {
        let wasEngaged = engagedSides.remove(side) != nil
        rawInput[side] = .zero
        smoothedInput[side] = .zero
        movedSinceEngage.remove(side)
        if wasEngaged { Haptics.light(intensity: 0.5) }
        if engagedSides.isEmpty { stopJoystickTimer() }
    }

    /// Hard stop for every stick: mode change, STOP, background, disconnect.
    func stopJoysticks() {
        engagedSides.removeAll()
        movedSinceEngage.removeAll()
        rawInput.removeAll()
        smoothedInput.removeAll()
        stopJoystickTimer()
    }

    private func startJoystickTimerIfNeeded() {
        guard joystickTimer == nil else { return }
        lastTickTime = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: Joystick.tickInterval, repeats: true) { [weak self] _ in
            self?.joystickTick()
        }
        joystickTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopJoystickTimer() {
        joystickTimer?.invalidate()
        joystickTimer = nil
        lastTickTime = nil
    }

    private func joystickTick() {
        guard canControl else {
            stopJoysticks()
            return
        }
        guard !engagedSides.isEmpty else {
            stopJoystickTimer()
            return
        }

        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(max(now - (lastTickTime ?? now), 0.001), 0.2)
        lastTickTime = now

        var updated = pose
        var didMove = false

        for side in JoystickSide.allCases {
            var sideMoved = false
            let raw: JoystickVector = engagedSides.contains(side) ? (rawInput[side] ?? .zero) : .zero
            let previous: JoystickVector = smoothedInput[side] ?? .zero
            let smoothed = Joystick.smooth(previous: previous, target: raw)
            smoothedInput[side] = smoothed

            let control = Joystick.shaped(smoothed)
            let pairs: [(ArmAxis, Double)] = [(side.horizontalAxis, control.x),
                                              (side.verticalAxis, control.y)]

            for (axis, value) in pairs {
                guard value != 0 else {
                    axesAtLimit.remove(axis)
                    continue
                }
                let current = continuousTargets[axis] ?? Double(pose[axis])

                if Joystick.isPushingIntoLimit(current: current, control: value, axis: axis) {
                    if axesAtLimit.insert(axis).inserted { Haptics.limit() }
                    continue
                }
                axesAtLimit.remove(axis)

                let next = Joystick.integrate(current: current, control: value, axis: axis, dt: dt)
                continuousTargets[axis] = next
                let rounded = axis.clamp(Int(next.rounded()))
                if updated[axis] != rounded {
                    updated[axis] = rounded
                    didMove = true
                    sideMoved = true
                }
            }

            if engagedSides.contains(side), sideMoved, movedSinceEngage.insert(side).inserted {
                Haptics.medium(intensity: 0.6)
            }
        }

        guard didMove else { return }
        pose = updated
        transmitPose()
    }

    // MARK: - App lifecycle

    /// Backgrounding: freeze motion, drop anything pending, release the screen.
    func enterBackground() {
        stopJoysticks()
        cancelPendingMovement()
        IdleTimerCoordinator.shared.suspend()
    }

    func enterForeground() {
        if canControl {
            IdleTimerCoordinator.shared.setConnected(true)
            requestPosition()
        }
    }
}
