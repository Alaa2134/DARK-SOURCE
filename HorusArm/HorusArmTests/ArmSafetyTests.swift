//
//  ArmSafetyTests.swift
//  HORUS ARM
//
//  Safe-range clamping for every axis and pose helper.
//

import XCTest
@testable import HorusArm

final class ArmSafetyTests: XCTestCase {

    func testAxisRangesMatchTheMechanicalEnvelope() {
        XCTAssertEqual(ArmAxis.base.range, 10...170)
        XCTAssertEqual(ArmAxis.shoulder.range, 25...150)
        XCTAssertEqual(ArmAxis.elbow.range, 20...165)
        XCTAssertEqual(ArmAxis.gripper.range, 20...90)
    }

    func testHomeValues() {
        XCTAssertEqual(ArmAxis.base.homeValue, 90)
        XCTAssertEqual(ArmAxis.shoulder.homeValue, 90)
        XCTAssertEqual(ArmAxis.elbow.homeValue, 90)
        XCTAssertEqual(ArmAxis.gripper.homeValue, 55)
        XCTAssertEqual(ArmPose.home, ArmPose(base: 90, shoulder: 90, elbow: 90, gripper: 55))
    }

    func testIntegerClampingAtAndBeyondEveryBound() {
        for axis in ArmAxis.allCases {
            XCTAssertEqual(axis.clamp(axis.range.lowerBound - 1), axis.range.lowerBound)
            XCTAssertEqual(axis.clamp(axis.range.lowerBound), axis.range.lowerBound)
            XCTAssertEqual(axis.clamp(axis.range.upperBound), axis.range.upperBound)
            XCTAssertEqual(axis.clamp(axis.range.upperBound + 1), axis.range.upperBound)
            XCTAssertEqual(axis.clamp(-9999), axis.range.lowerBound)
            XCTAssertEqual(axis.clamp(9999), axis.range.upperBound)
        }
    }

    func testDoubleClampingHandlesNonFiniteValues() {
        XCTAssertEqual(ArmAxis.base.clamp(Double.nan), Double(ArmAxis.base.homeValue))
        XCTAssertEqual(ArmAxis.base.clamp(Double.infinity), Double(ArmAxis.base.range.upperBound))
        XCTAssertEqual(ArmAxis.base.clamp(-Double.infinity), Double(ArmAxis.base.range.lowerBound))
        XCTAssertEqual(ArmAxis.elbow.clamp(90.4), 90.4, accuracy: 0.0001)
    }

    func testPoseClampingIsPerAxis() {
        let unsafe = ArmPose(base: 5, shoulder: 200, elbow: 10, gripper: 120)
        XCTAssertEqual(unsafe.clamped, ArmPose(base: 10, shoulder: 150, elbow: 20, gripper: 90))
        XCTAssertFalse(unsafe.isWithinSafeLimits)
        XCTAssertTrue(ArmPose.home.isWithinSafeLimits)
    }

    func testNormalizedPosition() {
        XCTAssertEqual(ArmAxis.base.normalized(10), 0, accuracy: 0.0001)
        XCTAssertEqual(ArmAxis.base.normalized(170), 1, accuracy: 0.0001)
        XCTAssertEqual(ArmAxis.base.normalized(90), 0.5, accuracy: 0.0001)
        // Out-of-range input is clamped before normalising.
        XCTAssertEqual(ArmAxis.base.normalized(500), 1, accuracy: 0.0001)
    }

    func testSubscriptReadsAndWritesEveryAxis() {
        var pose = ArmPose.home
        for (index, axis) in ArmAxis.allCases.enumerated() {
            pose[axis] = axis.range.lowerBound + index
            XCTAssertEqual(pose[axis], axis.range.lowerBound + index)
        }
    }

    func testMaximumDeviationFromHome() {
        XCTAssertEqual(ArmPose.home.maximumDeviation(from: .home), 0)
        let tilted = ArmPose(base: 120, shoulder: 90, elbow: 90, gripper: 55)
        XCTAssertEqual(tilted.maximumDeviation(from: .home), 30)
        let far = ArmPose(base: 90, shoulder: 25, elbow: 90, gripper: 55)
        XCTAssertEqual(far.maximumDeviation(from: .home), 65)
    }

    func testGripperOpenClosedDetection() {
        XCTAssertTrue(ArmPose(base: 90, shoulder: 90, elbow: 90, gripper: 20).isGripperClosed)
        XCTAssertFalse(ArmPose(base: 90, shoulder: 90, elbow: 90, gripper: 90).isGripperClosed)
        // The home gripper angle (55) sits just below the midpoint.
        XCTAssertTrue(ArmPose.home.isGripperClosed)
    }
}
