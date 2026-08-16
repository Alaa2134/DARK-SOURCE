//
//  JoystickTests.swift
//  HORUS ARM
//
//  Dead zone, response curve, smoothing and velocity integration.
//

import XCTest
@testable import HorusArm

final class JoystickTests: XCTestCase {

    func testDeadZoneConstant() {
        XCTAssertEqual(Joystick.deadZone, 0.12, accuracy: 0.0001)
        XCTAssertEqual(Joystick.updatesPerSecond, 20, accuracy: 0.0001)
        XCTAssertEqual(Joystick.tickInterval, 0.05, accuracy: 0.0001)
    }

    func testInputInsideTheDeadZoneProducesNoMotion() {
        for value in [0.0, 0.05, 0.1199, -0.05, -0.12] {
            XCTAssertEqual(Joystick.applyDeadZone(value), 0, accuracy: 0.0001,
                           "\(value) should be inside the dead zone")
            XCTAssertEqual(Joystick.shaped(value), 0, accuracy: 0.0001)
        }
    }

    func testDeadZoneRescalesRemainingTravel() {
        // Just outside the dead zone the output starts from ~0, not from 0.12.
        XCTAssertEqual(Joystick.applyDeadZone(0.13), (0.13 - 0.12) / 0.88, accuracy: 0.0001)
        XCTAssertEqual(Joystick.applyDeadZone(1.0), 1.0, accuracy: 0.0001)
        XCTAssertEqual(Joystick.applyDeadZone(-1.0), -1.0, accuracy: 0.0001)
        XCTAssertEqual(Joystick.applyDeadZone(1.6), 1.0, accuracy: 0.0001, "Output stays clamped to 1")
    }

    func testDeadZoneIsSymmetric() {
        for value in stride(from: 0.13, through: 1.0, by: 0.07) {
            XCTAssertEqual(Joystick.applyDeadZone(value), -Joystick.applyDeadZone(-value), accuracy: 0.0001)
        }
    }

    func testResponseCurveIsMonotonicAndBounded() {
        var previous = 0.0
        for value in stride(from: 0.0, through: 1.0, by: 0.05) {
            let shaped = Joystick.shaped(value)
            XCTAssertGreaterThanOrEqual(shaped, previous - 0.0001)
            XCTAssertLessThanOrEqual(shaped, 1.0001)
            previous = shaped
        }
        XCTAssertEqual(Joystick.shaped(1.0), 1.0, accuracy: 0.0001)
    }

    func testRadialDeadZoneForVectors() {
        let inside = JoystickVector(x: 0.06, y: 0.06)     // magnitude ≈ 0.085
        XCTAssertEqual(Joystick.shaped(inside), .zero)

        let outside = JoystickVector(x: 0.8, y: 0.0)
        XCTAssertGreaterThan(Joystick.shaped(outside).x, 0)
        XCTAssertEqual(Joystick.shaped(outside).y, 0, accuracy: 0.0001)
    }

    func testVectorFromTranslationClampsToTheUnitDisc() {
        let vector = Joystick.vector(translationX: 200, translationY: -200, radius: 50)
        XCTAssertEqual(vector.magnitude, 1.0, accuracy: 0.0001)
        // Screen coordinates grow downwards; pushing up must be positive y.
        XCTAssertGreaterThan(vector.y, 0)
        XCTAssertGreaterThan(vector.x, 0)
    }

    func testVectorHandlesDegenerateInput() {
        XCTAssertEqual(Joystick.vector(translationX: 10, translationY: 10, radius: 0), .zero)
        XCTAssertEqual(Joystick.vector(translationX: .nan, translationY: 0, radius: 50), .zero)
    }

    func testSmoothingMovesTowardsTheTargetWithoutOvershooting() {
        var value = 0.0
        for _ in 0..<40 {
            value = Joystick.smooth(previous: value, target: 1.0)
            XCTAssertLessThanOrEqual(value, 1.0)
        }
        XCTAssertEqual(value, 1.0, accuracy: 0.01)
    }

    func testIntegrationAdvancesAtTheAxisRate() {
        let start = 90.0
        let result = Joystick.integrate(current: start, control: 1.0, axis: .base, dt: 1.0)
        XCTAssertEqual(result, min(start + ArmAxis.base.joystickMaximumRate,
                                   Double(ArmAxis.base.range.upperBound)), accuracy: 0.0001)
    }

    func testIntegrationClampsToSafeLimits() {
        for axis in ArmAxis.allCases {
            let high = Joystick.integrate(current: Double(axis.range.upperBound),
                                          control: 1.0, axis: axis, dt: 1.0)
            XCTAssertEqual(high, Double(axis.range.upperBound), accuracy: 0.0001)

            let low = Joystick.integrate(current: Double(axis.range.lowerBound),
                                         control: -1.0, axis: axis, dt: 1.0)
            XCTAssertEqual(low, Double(axis.range.lowerBound), accuracy: 0.0001)
        }
    }

    func testZeroControlLeavesTheTargetUntouched() {
        XCTAssertEqual(Joystick.integrate(current: 91.4, control: 0, axis: .elbow, dt: 0.05),
                       91.4, accuracy: 0.0001)
    }

    func testLimitDetection() {
        XCTAssertTrue(Joystick.isPushingIntoLimit(current: 170, control: 0.5, axis: .base))
        XCTAssertFalse(Joystick.isPushingIntoLimit(current: 170, control: -0.5, axis: .base))
        XCTAssertTrue(Joystick.isPushingIntoLimit(current: 10, control: -0.5, axis: .base))
        XCTAssertFalse(Joystick.isPushingIntoLimit(current: 90, control: 0.5, axis: .base))
        XCTAssertFalse(Joystick.isPushingIntoLimit(current: 170, control: 0, axis: .base))
    }

    func testAxisAssignmentMatchesTheControlLayout() {
        XCTAssertEqual(JoystickSide.left.horizontalAxis, .base)
        XCTAssertEqual(JoystickSide.left.verticalAxis, .shoulder)
        XCTAssertEqual(JoystickSide.right.horizontalAxis, .gripper)
        XCTAssertEqual(JoystickSide.right.verticalAxis, .elbow)
    }

    /// Holding the stick for a second must sweep a sane amount of travel.
    func testHeldStickIntegratesSmoothlyOverTicks() {
        var value = 90.0
        var smoothed = 0.0
        for _ in 0..<Int(Joystick.updatesPerSecond) {
            smoothed = Joystick.smooth(previous: smoothed, target: 1.0)
            value = Joystick.integrate(current: value,
                                       control: Joystick.shaped(smoothed),
                                       axis: .base,
                                       dt: Joystick.tickInterval)
        }
        XCTAssertGreaterThan(value, 100)
        XCTAssertLessThanOrEqual(value, Double(ArmAxis.base.range.upperBound))
    }
}
