//
//  Haptics.swift
//  HORUS ARM
//
//  Thin wrapper over UIKit feedback generators. Generators are kept alive and
//  prepared so the response is immediate during joystick use, and every call
//  is funnelled onto the main thread.
//

import UIKit

enum Haptics {
    private static let impactLight = UIImpactFeedbackGenerator(style: .light)
    private static let impactMedium = UIImpactFeedbackGenerator(style: .medium)
    private static let impactHeavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let impactRigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notifier = UINotificationFeedbackGenerator()
    private static let selector = UISelectionFeedbackGenerator()

    /// Warms the Taptic Engine ahead of an interaction.
    static func prepare() {
        onMain {
            impactLight.prepare()
            impactMedium.prepare()
            impactRigid.prepare()
        }
    }

    /// A light tap: Home, gripper toggle, joystick recentring.
    static func light(intensity: CGFloat = 1.0) {
        onMain { impactLight.impactOccurred(intensity: intensity) }
    }

    /// A medium tap: first joystick movement, preset applied.
    static func medium(intensity: CGFloat = 1.0) {
        onMain { impactMedium.impactOccurred(intensity: intensity) }
    }

    /// A crisp tap used when an axis reaches a mechanical limit.
    static func limit() {
        onMain { impactRigid.impactOccurred(intensity: 0.7) }
    }

    /// Connection established.
    static func success() {
        onMain { notifier.notificationOccurred(.success) }
    }

    /// A recoverable problem: write failed, device not found.
    static func warning() {
        onMain { notifier.notificationOccurred(.warning) }
    }

    /// Emergency STOP: deliberately the strongest pattern in the app.
    static func emergency() {
        onMain {
            notifier.notificationOccurred(.warning)
            impactHeavy.impactOccurred(intensity: 1.0)
        }
    }

    /// Segmented control and picker changes.
    static func selectionChanged() {
        onMain {
            selector.selectionChanged()
            selector.prepare()
        }
    }

    private static func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }
}
