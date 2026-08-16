//
//  Joystick.swift
//  HORUS ARM
//
//  Pure maths behind the two virtual joysticks: dead zone, response curve,
//  input smoothing and velocity integration. Kept free of SwiftUI so every
//  rule can be unit tested.
//
//  The joysticks are velocity controls: deflection sets a rate of change for
//  the stored target angle, it does not map to an absolute angle. Releasing a
//  stick returns the knob to centre and leaves the arm exactly where it is.
//

import Foundation

/// Which of the two sticks an event belongs to.
enum JoystickSide: String, CaseIterable, Identifiable {
    case left
    case right

    var id: String { rawValue }

    /// Axis driven by horizontal displacement.
    var horizontalAxis: ArmAxis { self == .left ? .base : .gripper }
    /// Axis driven by vertical displacement.
    var verticalAxis: ArmAxis { self == .left ? .shoulder : .elbow }
}

/// A normalized stick displacement. `y` is positive upwards.
struct JoystickVector: Equatable {
    var x: Double
    var y: Double

    static let zero = JoystickVector(x: 0, y: 0)

    var magnitude: Double { (x * x + y * y).squareRoot() }
    var isCentered: Bool { magnitude <= 0.0001 }
}

enum Joystick {
    /// Normalized dead zone radius.
    static let deadZone: Double = 0.12
    /// Target updates per second while a stick is held.
    static let updatesPerSecond: Double = 20
    /// Seconds between target updates.
    static let tickInterval: TimeInterval = 1.0 / Joystick.updatesPerSecond
    /// Exponential smoothing factor applied to raw finger input, 0...1.
    static let smoothingFactor: Double = 0.35
    /// Exponent of the response curve — >1 gives fine control near centre.
    static let responseExponent: Double = 1.6

    /// Converts a raw drag translation into a stick vector clamped to the unit
    /// disc. `translationY` uses the UIKit convention (positive downwards) and
    /// is flipped so that pushing up is positive.
    static func vector(translationX: Double, translationY: Double, radius: Double) -> JoystickVector {
        guard radius > 0, translationX.isFinite, translationY.isFinite else { return .zero }
        var x = translationX / radius
        var y = -translationY / radius
        let magnitude = (x * x + y * y).squareRoot()
        if magnitude > 1 {
            x /= magnitude
            y /= magnitude
        }
        return JoystickVector(x: x, y: y)
    }

    /// Removes the dead zone and rescales the remaining travel back to 0...1.
    static func applyDeadZone(_ value: Double, deadZone: Double = Joystick.deadZone) -> Double {
        guard value.isFinite else { return 0 }
        let limit = min(max(deadZone, 0), 0.95)
        let magnitude = abs(value)
        guard magnitude > limit else { return 0 }
        let scaled = min((magnitude - limit) / (1 - limit), 1)
        return value < 0 ? -scaled : scaled
    }

    /// Dead zone plus response curve, giving the final -1...1 control value.
    static func shaped(_ value: Double, deadZone: Double = Joystick.deadZone) -> Double {
        let linear = applyDeadZone(value, deadZone: deadZone)
        guard linear != 0 else { return 0 }
        let curved = pow(abs(linear), Joystick.responseExponent)
        return linear < 0 ? -curved : curved
    }

    /// Applies the dead zone radially so diagonal pushes behave like straight ones.
    static func shaped(_ vector: JoystickVector, deadZone: Double = Joystick.deadZone) -> JoystickVector {
        let magnitude = vector.magnitude
        guard magnitude > 0 else { return .zero }
        let shapedMagnitude = shaped(magnitude, deadZone: deadZone)
        guard shapedMagnitude != 0 else { return .zero }
        return JoystickVector(x: vector.x / magnitude * shapedMagnitude,
                              y: vector.y / magnitude * shapedMagnitude)
    }

    /// One step of exponential smoothing.
    static func smooth(previous: Double, target: Double, factor: Double = Joystick.smoothingFactor) -> Double {
        let alpha = min(max(factor, 0), 1)
        return previous + (target - previous) * alpha
    }

    static func smooth(previous: JoystickVector, target: JoystickVector, factor: Double = Joystick.smoothingFactor) -> JoystickVector {
        JoystickVector(x: smooth(previous: previous.x, target: target.x, factor: factor),
                       y: smooth(previous: previous.y, target: target.y, factor: factor))
    }

    /// Integrates one tick of velocity into an axis target and clamps it.
    ///
    /// - Parameters:
    ///   - current: current continuous target angle in degrees.
    ///   - control: shaped -1...1 control value.
    ///   - axis: axis being driven, supplying rate and safe limits.
    ///   - dt: elapsed time for this tick in seconds.
    static func integrate(current: Double, control: Double, axis: ArmAxis, dt: TimeInterval) -> Double {
        guard control != 0, dt > 0, current.isFinite else { return axis.clamp(current) }
        let delta = control * axis.joystickMaximumRate * dt
        return axis.clamp(current + delta)
    }

    /// True when the control is pushing further into a limit the axis already sits on.
    static func isPushingIntoLimit(current: Double, control: Double, axis: ArmAxis) -> Bool {
        guard control != 0 else { return false }
        let lower = Double(axis.range.lowerBound)
        let upper = Double(axis.range.upperBound)
        if control > 0 { return current >= upper - 0.0001 }
        return current <= lower + 0.0001
    }
}
