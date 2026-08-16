//
//  MovementThrottle.swift
//  HORUS ARM
//
//  Slider drags and joystick ticks produce far more state changes than a BLE
//  link should carry. This throttle caps movement writes at 20 per second and
//  keeps exactly one pending pose — the newest — so old movements can never
//  pile up behind the finger.
//
//  The clock is passed in rather than read internally so the behaviour is
//  fully deterministic under unit test.
//

import Foundation

final class MovementThrottle {
    /// Maximum movement writes per second.
    static let defaultMaximumWritesPerSecond: Double = 20

    /// Shortest allowed interval between two movement writes.
    let minimumInterval: TimeInterval

    private var lastSendTime: TimeInterval?
    private(set) var pendingPose: ArmPose?

    init(maximumWritesPerSecond: Double = MovementThrottle.defaultMaximumWritesPerSecond) {
        let rate = max(1, maximumWritesPerSecond)
        minimumInterval = 1.0 / rate
    }

    var hasPendingPose: Bool { pendingPose != nil }

    /// Offers a pose for transmission.
    ///
    /// - Returns: the pose to write immediately, or `nil` when the pose was
    ///   stored as the single pending pose (replacing any earlier one).
    func submit(_ pose: ArmPose, now: TimeInterval) -> ArmPose? {
        if remainingDelay(now: now) > 0 {
            pendingPose = pose
            return nil
        }
        lastSendTime = now
        pendingPose = nil
        return pose
    }

    /// Seconds that must still elapse before another write is permitted.
    func remainingDelay(now: TimeInterval) -> TimeInterval {
        guard let last = lastSendTime else { return 0 }
        let elapsed = now - last
        guard elapsed < minimumInterval else { return 0 }
        // A backwards clock jump must not stall transmission forever.
        guard elapsed >= 0 else { return 0 }
        return minimumInterval - elapsed
    }

    /// Releases the pending pose once the throttle window has elapsed.
    func flush(now: TimeInterval) -> ArmPose? {
        guard let pose = pendingPose, remainingDelay(now: now) <= 0 else { return nil }
        pendingPose = nil
        lastSendTime = now
        return pose
    }

    /// Drops any pose still waiting to be transmitted (STOP, disconnect,
    /// backgrounding, preset application).
    @discardableResult
    func cancelPending() -> ArmPose? {
        defer { pendingPose = nil }
        return pendingPose
    }

    /// Forgets the pending pose and the rate window.
    func reset() {
        pendingPose = nil
        lastSendTime = nil
    }
}
