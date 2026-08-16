//
//  IdleTimerCoordinator.swift
//  HORUS ARM
//
//  The screen is only kept awake while the app is connected AND the operator
//  has touched a control recently. Disconnecting, backgrounding or simply
//  leaving the arm alone restores the normal idle timer.
//
//  All entry points are called from the main thread.
//

import UIKit

final class IdleTimerCoordinator {
    static let shared = IdleTimerCoordinator()

    /// How long after the last control interaction the screen stays awake.
    static let activityWindow: TimeInterval = 30
    /// How often the window is re-evaluated while it is open.
    private static let monitorInterval: TimeInterval = 5

    private var isConnected = false
    private var lastActivity: Date?
    private var monitorTimer: Timer?

    private init() {}

    deinit {
        monitorTimer?.invalidate()
    }

    /// Called whenever a slider, joystick or action button is used. Cheap
    /// enough to call on every drag event.
    func noteActivity() {
        lastActivity = Date()
        apply()
        startMonitor()
    }

    func setConnected(_ connected: Bool) {
        guard isConnected != connected else { return }
        isConnected = connected
        if !connected {
            lastActivity = nil
            stopMonitor()
        }
        apply()
    }

    /// Backgrounding or shutdown: always hand the idle timer back to the system.
    func suspend() {
        lastActivity = nil
        stopMonitor()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private var isActive: Bool {
        guard isConnected, let last = lastActivity else { return false }
        return Date().timeIntervalSince(last) < IdleTimerCoordinator.activityWindow
    }

    private func apply() {
        let shouldStayAwake = isActive
        if UIApplication.shared.isIdleTimerDisabled != shouldStayAwake {
            UIApplication.shared.isIdleTimerDisabled = shouldStayAwake
        }
    }

    private func startMonitor() {
        guard monitorTimer == nil else { return }
        let timer = Timer(timeInterval: IdleTimerCoordinator.monitorInterval,
                          repeats: true) { [weak self] _ in
            guard let self else { return }
            self.apply()
            if !self.isActive { self.stopMonitor() }
        }
        monitorTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopMonitor() {
        monitorTimer?.invalidate()
        monitorTimer = nil
    }
}
