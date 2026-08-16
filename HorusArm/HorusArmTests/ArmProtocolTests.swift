//
//  ArmProtocolTests.swift
//  HORUS ARM
//
//  Command formatting and POS: parsing, including malformed input.
//

import XCTest
@testable import HorusArm

final class ArmProtocolTests: XCTestCase {

    // MARK: - Command formatting

    func testAllCommandFormatting() {
        let pose = ArmPose(base: 90, shoulder: 90, elbow: 90, gripper: 55)
        XCTAssertEqual(ArmCommand.all(pose).body, "ALL:90,90,90,55")
        XCTAssertEqual(ArmCommand.all(pose).line, "ALL:90,90,90,55\n")
    }

    func testEveryCommandEndsWithNewline() {
        let commands: [ArmCommand] = [.all(.home), .home, .stop, .get, .ping, .speed(90)]
        for command in commands {
            XCTAssertTrue(command.line.hasSuffix("\n"), "\(command.body) is missing its terminator")
            XCTAssertFalse(command.body.contains("\n"))
            XCTAssertEqual(command.data, Data(command.line.utf8))
        }
    }

    func testControlCommandBodies() {
        XCTAssertEqual(ArmCommand.home.body, "HOME")
        XCTAssertEqual(ArmCommand.stop.body, "STOP")
        XCTAssertEqual(ArmCommand.get.body, "GET")
        XCTAssertEqual(ArmCommand.ping.body, "PING")
        XCTAssertEqual(ArmCommand.speed(90).body, "SPEED:90")
    }

    func testSpeedIsClampedIntoRange() {
        XCTAssertEqual(ArmCommand.speed(0).body, "SPEED:20")
        XCTAssertEqual(ArmCommand.speed(19).body, "SPEED:20")
        XCTAssertEqual(ArmCommand.speed(20).body, "SPEED:20")
        XCTAssertEqual(ArmCommand.speed(180).body, "SPEED:180")
        XCTAssertEqual(ArmCommand.speed(500).body, "SPEED:180")
    }

    /// No code path may emit an ALL: command outside the mechanical envelope.
    func testAllCommandClampsUnsafeAngles() {
        let unsafe = ArmPose(base: 300, shoulder: -40, elbow: 1000, gripper: 0)
        XCTAssertEqual(ArmCommand.all(unsafe).body, "ALL:170,25,165,20")
    }

    func testOnlyAllIsAMovementCommand() {
        XCTAssertTrue(ArmCommand.all(.home).isMovement)
        for command in [ArmCommand.home, .stop, .get, .ping, .speed(90)] {
            XCTAssertFalse(command.isMovement)
        }
    }

    // MARK: - Response parsing

    func testParsePositionLine() {
        XCTAssertEqual(ArmResponse.parse("POS:90,90,90,55"),
                       .position(ArmPose(base: 90, shoulder: 90, elbow: 90, gripper: 55)))
    }

    func testParsePositionToleratesWhitespaceAndCarriageReturn() {
        XCTAssertEqual(ArmResponse.parse("  POS: 100 , 80 ,120, 40 \r"),
                       .position(ArmPose(base: 100, shoulder: 80, elbow: 120, gripper: 40)))
    }

    func testParsePositionClampsToSafeRange() {
        XCTAssertEqual(ArmResponse.parse("POS:0,0,0,0"),
                       .position(ArmPose(base: 10, shoulder: 25, elbow: 20, gripper: 20)))
        XCTAssertEqual(ArmResponse.parse("POS:999,999,999,999"),
                       .position(ArmPose(base: 170, shoulder: 150, elbow: 165, gripper: 90)))
    }

    func testParseAcknowledgements() {
        XCTAssertEqual(ArmResponse.parse("OK:HOME"), .ok("HOME"))
        XCTAssertEqual(ArmResponse.parse("OK:STOP"), .ok("STOP"))
        XCTAssertEqual(ArmResponse.parse("OK:ALL"), .ok("ALL"))
        XCTAssertEqual(ArmResponse.parse("OK:SPEED"), .ok("SPEED"))
        XCTAssertEqual(ArmResponse.parse("ok:home"), .ok("HOME"))
    }

    func testParsePongAndError() {
        XCTAssertEqual(ArmResponse.parse("PONG"), .pong)
        XCTAssertEqual(ArmResponse.parse("pong"), .pong)
        XCTAssertEqual(ArmResponse.parse("ERR:SERVO"), .error("SERVO"))
        XCTAssertEqual(ArmResponse.parse("ERR:"), .error("UNKNOWN"))
    }

    func testBlankLinesAreIgnored() {
        XCTAssertNil(ArmResponse.parse(""))
        XCTAssertNil(ArmResponse.parse("   "))
        XCTAssertNil(ArmResponse.parse("\r"))
    }

    func testMalformedPositionLinesDoNotBecomePositions() {
        let malformed = [
            "POS:90,90,90",          // too few fields
            "POS:90,90,90,55,10",    // too many fields
            "POS:",                  // empty payload
            "POS:a,b,c,d",           // not numeric
            "POS:90,,90,55",         // empty field
            "POS:90.5,90,90,55"      // not an integer
        ]
        for line in malformed {
            guard let response = ArmResponse.parse(line) else {
                XCTFail("\(line) should still produce a response")
                continue
            }
            if case .position = response {
                XCTFail("\(line) must not be accepted as a position")
            }
        }
    }

    func testUnknownLinesArePreservedVerbatim() {
        XCTAssertEqual(ArmResponse.parse("HELLO WORLD"), .unknown("HELLO WORLD"))
    }

    func testParsePoseHelperRejectsWrongArity() {
        XCTAssertNil(ArmResponse.parsePose("1,2,3"))
        XCTAssertNil(ArmResponse.parsePose("1,2,3,4,5"))
        XCTAssertEqual(ArmResponse.parsePose("90,90,90,55"), ArmPose.home)
    }
}
