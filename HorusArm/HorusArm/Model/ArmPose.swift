//
//  ArmPose.swift
//  HORUS ARM
//
//  The four-axis state of the EEZYbotARM MK2 together with its mechanical
//  safety envelope. Everything in this file is pure value logic so it can be
//  unit tested without CoreBluetooth or SwiftUI.
//

import Foundation

/// The four servo axes of the EEZYbotARM MK2.
enum ArmAxis: String, CaseIterable, Identifiable, Codable {
    case base
    case shoulder
    case elbow
    case gripper

    var id: String { rawValue }

    /// Mechanically safe range for the axis, in degrees.
    ///
    /// These limits are enforced on every path that can move the arm: sliders,
    /// joysticks, presets and values received from the ESP32.
    var range: ClosedRange<Int> {
        switch self {
        case .base: return 10...170
        case .shoulder: return 25...150
        case .elbow: return 20...165
        case .gripper: return 20...90
        }
    }

    /// The safe resting angle used by the built-in Home pose.
    var homeValue: Int {
        switch self {
        case .base, .shoulder, .elbow: return 90
        case .gripper: return 55
        }
    }

    /// Localization key for the full axis name.
    var localizationKey: String { "axis_\(rawValue)" }

    /// Degrees travelled per second at full joystick deflection.
    var joystickMaximumRate: Double {
        switch self {
        case .base: return 70
        case .shoulder: return 55
        case .elbow: return 60
        case .gripper: return 65
        }
    }

    func clamp(_ value: Int) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    func clamp(_ value: Double) -> Double {
        // NaN has no ordering, so it falls back to the safe resting angle.
        // Infinities do have one and clamp to the matching limit.
        guard !value.isNaN else { return Double(homeValue) }
        return min(max(value, Double(range.lowerBound)), Double(range.upperBound))
    }

    /// Position of `value` inside the safe range, expressed as 0...1.
    func normalized(_ value: Int) -> Double {
        let lower = Double(range.lowerBound)
        let upper = Double(range.upperBound)
        guard upper > lower else { return 0 }
        return (Double(clamp(value)) - lower) / (upper - lower)
    }
}

/// A complete four-axis arm pose in degrees.
struct ArmPose: Equatable, Hashable, Codable {
    var base: Int
    var shoulder: Int
    var elbow: Int
    var gripper: Int

    init(base: Int, shoulder: Int, elbow: Int, gripper: Int) {
        self.base = base
        self.shoulder = shoulder
        self.elbow = elbow
        self.gripper = gripper
    }

    /// The safe resting pose: 90, 90, 90, 55.
    static let home = ArmPose(base: 90, shoulder: 90, elbow: 90, gripper: 55)

    /// Gripper angle treated as fully closed.
    static let gripperClosed = 20
    /// Gripper angle treated as fully open.
    static let gripperOpen = 90

    subscript(axis: ArmAxis) -> Int {
        get {
            switch axis {
            case .base: return base
            case .shoulder: return shoulder
            case .elbow: return elbow
            case .gripper: return gripper
            }
        }
        set {
            switch axis {
            case .base: base = newValue
            case .shoulder: shoulder = newValue
            case .elbow: elbow = newValue
            case .gripper: gripper = newValue
            }
        }
    }

    /// A copy with every axis forced inside its safe range.
    var clamped: ArmPose {
        ArmPose(base: ArmAxis.base.clamp(base),
                shoulder: ArmAxis.shoulder.clamp(shoulder),
                elbow: ArmAxis.elbow.clamp(elbow),
                gripper: ArmAxis.gripper.clamp(gripper))
    }

    /// True when every axis already sits inside its safe range.
    var isWithinSafeLimits: Bool { self == clamped }

    /// Largest absolute per-axis difference against another pose, in degrees.
    func maximumDeviation(from other: ArmPose) -> Int {
        ArmAxis.allCases.reduce(0) { partial, axis in
            max(partial, abs(self[axis] - other[axis]))
        }
    }

    /// True when the gripper is closer to its closed angle than to its open angle.
    var isGripperClosed: Bool {
        abs(gripper - ArmPose.gripperClosed) <= abs(gripper - ArmPose.gripperOpen)
    }
}
