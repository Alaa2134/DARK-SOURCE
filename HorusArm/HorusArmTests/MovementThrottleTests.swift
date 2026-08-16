//
//  MovementThrottleTests.swift
//  HORUS ARM
//
//  Slider/joystick throttling: at most 20 writes per second, and only ever one
//  pending pose — the newest.
//

import XCTest
@testable import HorusArm

final class MovementThrottleTests: XCTestCase {

    private func pose(_ base: Int) -> ArmPose {
        ArmPose(base: base, shoulder: 90, elbow: 90, gripper: 55)
    }

    func testDefaultRateIsTwentyPerSecond() {
        let throttle = MovementThrottle()
        XCTAssertEqual(throttle.minimumInterval, 0.05, accuracy: 0.0001)
    }

    func testFirstSubmissionIsSentImmediately() {
        let throttle = MovementThrottle()
        XCTAssertEqual(throttle.submit(pose(10), now: 100), pose(10))
        XCTAssertNil(throttle.pendingPose)
    }

    func testSubmissionInsideTheWindowIsDeferred() {
        let throttle = MovementThrottle()
        _ = throttle.submit(pose(10), now: 0)
        XCTAssertNil(throttle.submit(pose(20), now: 0.01))
        XCTAssertEqual(throttle.pendingPose, pose(20))
    }

    /// Old movements must never build up: the newest pose replaces the pending one.
    func testOnlyTheNewestPendingPoseSurvives() {
        let throttle = MovementThrottle()
        _ = throttle.submit(pose(10), now: 0)
        for (index, time) in stride(from: 0.005, to: 0.05, by: 0.005).enumerated() {
            XCTAssertNil(throttle.submit(pose(20 + index), now: time))
        }
        XCTAssertEqual(throttle.pendingPose, pose(28))
        XCTAssertEqual(throttle.flush(now: 0.05), pose(28))
        XCTAssertNil(throttle.pendingPose)
    }

    func testFlushWaitsForTheWindowToElapse() {
        let throttle = MovementThrottle()
        _ = throttle.submit(pose(10), now: 0)
        _ = throttle.submit(pose(20), now: 0.01)
        XCTAssertNil(throttle.flush(now: 0.04))
        XCTAssertEqual(throttle.pendingPose, pose(20))
        XCTAssertEqual(throttle.flush(now: 0.051), pose(20))
    }

    func testFlushWithoutPendingPoseReturnsNil() {
        let throttle = MovementThrottle()
        XCTAssertNil(throttle.flush(now: 0))
        _ = throttle.submit(pose(10), now: 0)
        XCTAssertNil(throttle.flush(now: 10))
    }

    func testRemainingDelayShrinksAsTimePasses() {
        let throttle = MovementThrottle()
        XCTAssertEqual(throttle.remainingDelay(now: 0), 0, accuracy: 0.0001)
        _ = throttle.submit(pose(10), now: 0)
        XCTAssertEqual(throttle.remainingDelay(now: 0), 0.05, accuracy: 0.0001)
        XCTAssertEqual(throttle.remainingDelay(now: 0.03), 0.02, accuracy: 0.0001)
        XCTAssertEqual(throttle.remainingDelay(now: 0.05), 0, accuracy: 0.0001)
        XCTAssertEqual(throttle.remainingDelay(now: 5), 0, accuracy: 0.0001)
    }

    func testBackwardsClockDoesNotStallTransmission() {
        let throttle = MovementThrottle()
        _ = throttle.submit(pose(10), now: 100)
        XCTAssertEqual(throttle.remainingDelay(now: 1), 0, accuracy: 0.0001)
        XCTAssertEqual(throttle.submit(pose(20), now: 1), pose(20))
    }

    func testCancelPendingReturnsAndClearsTheStoredPose() {
        let throttle = MovementThrottle()
        _ = throttle.submit(pose(10), now: 0)
        _ = throttle.submit(pose(20), now: 0.01)
        XCTAssertEqual(throttle.cancelPending(), pose(20))
        XCTAssertNil(throttle.pendingPose)
        XCTAssertFalse(throttle.hasPendingPose)
        XCTAssertNil(throttle.flush(now: 10))
    }

    func testResetClearsTheRateWindow() {
        let throttle = MovementThrottle()
        _ = throttle.submit(pose(10), now: 0)
        throttle.reset()
        XCTAssertEqual(throttle.submit(pose(20), now: 0.001), pose(20))
    }

    /// A one second drag at 60 Hz must not exceed 20 writes.
    func testSustainedDragStaysWithinTwentyWritesPerSecond() {
        let throttle = MovementThrottle()
        var sent = 0
        var time = 0.0
        for step in 0..<60 {
            time = Double(step) / 60.0
            if throttle.submit(pose(10 + step % 100), now: time) != nil { sent += 1 }
            if throttle.flush(now: time) != nil { sent += 1 }
        }
        XCTAssertLessThanOrEqual(sent, 20)
        XCTAssertGreaterThan(sent, 15, "The throttle should still keep the arm responsive")
    }
}
