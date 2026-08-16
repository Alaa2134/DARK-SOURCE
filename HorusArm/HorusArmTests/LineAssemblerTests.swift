//
//  LineAssemblerTests.swift
//  HORUS ARM
//
//  Fragmented and combined BLE notification handling.
//

import XCTest
@testable import HorusArm

final class LineAssemblerTests: XCTestCase {

    func testSingleCompleteLine() {
        var assembler = LineAssembler()
        XCTAssertEqual(assembler.append("POS:90,90,90,55\n"), ["POS:90,90,90,55"])
        XCTAssertEqual(assembler.bufferedByteCount, 0)
    }

    func testSeveralLinesInOnePacket() {
        var assembler = LineAssembler()
        let lines = assembler.append("POS:90,90,90,55\nOK:ALL\nPONG\n")
        XCTAssertEqual(lines, ["POS:90,90,90,55", "OK:ALL", "PONG"])
    }

    func testFragmentedLineIsHeldUntilTerminated() {
        var assembler = LineAssembler()
        XCTAssertEqual(assembler.append("POS:90,"), [])
        XCTAssertEqual(assembler.append("90,9"), [])
        XCTAssertEqual(assembler.append("0,55"), [])
        XCTAssertEqual(assembler.append("\n"), ["POS:90,90,90,55"])
    }

    func testTrailingFragmentIsRetained() {
        var assembler = LineAssembler()
        let lines = assembler.append("OK:HOME\nPOS:10,25")
        XCTAssertEqual(lines, ["OK:HOME"])
        XCTAssertGreaterThan(assembler.bufferedByteCount, 0)
        XCTAssertEqual(assembler.append(",20,20\n"), ["POS:10,25,20,20"])
    }

    func testCarriageReturnsAreTrimmed() {
        var assembler = LineAssembler()
        XCTAssertEqual(assembler.append("OK:STOP\r\nPONG\r\n"), ["OK:STOP", "PONG"])
    }

    func testEmptyLinesSurviveAsEmptyStrings() {
        var assembler = LineAssembler()
        // The parser drops blank lines; the assembler must not lose framing.
        XCTAssertEqual(assembler.append("\n\nPONG\n"), ["", "", "PONG"])
    }

    func testResetDropsPartialFragment() {
        var assembler = LineAssembler()
        _ = assembler.append("POS:90,90")
        assembler.reset()
        XCTAssertEqual(assembler.bufferedByteCount, 0)
        XCTAssertEqual(assembler.append(",90,55\n"), [",90,55"])
    }

    func testOverlongFragmentIsDiscarded() {
        var assembler = LineAssembler()
        let flood = String(repeating: "X", count: LineAssembler.maximumBufferedBytes + 64)
        XCTAssertEqual(assembler.append(flood), [])
        XCTAssertEqual(assembler.bufferedByteCount, 0)
        XCTAssertTrue(assembler.didDiscardOverflow)
        // Still usable afterwards.
        XCTAssertEqual(assembler.append("PONG\n"), ["PONG"])
    }

    func testEmptyDataIsANoOp() {
        var assembler = LineAssembler()
        XCTAssertEqual(assembler.append(Data()), [])
    }

    /// End-to-end: fragmented bytes into parsed responses.
    func testFragmentedStreamParsesIntoResponses() {
        var assembler = LineAssembler()
        var responses: [ArmResponse] = []
        for chunk in ["PO", "S:90,90,", "90,55\nOK:", "ALL\nERR:BUSY\nPO"] {
            for line in assembler.append(chunk) {
                if let response = ArmResponse.parse(line) { responses.append(response) }
            }
        }
        XCTAssertEqual(responses, [.position(.home), .ok("ALL"), .error("BUSY")])
    }
}
