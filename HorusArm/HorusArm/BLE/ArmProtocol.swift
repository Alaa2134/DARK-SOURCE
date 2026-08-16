//
//  ArmProtocol.swift
//  HORUS ARM
//
//  The complete wire protocol spoken with the ESP32 over the Nordic UART
//  service. Commands are UTF-8/ASCII and always terminated with "\n".
//
//  App -> ESP32
//      ALL:<base>,<shoulder>,<elbow>,<gripper>
//      HOME
//      STOP
//      GET
//      PING
//      SPEED:<20...180>
//
//  ESP32 -> App
//      POS:<base>,<shoulder>,<elbow>,<gripper>
//      OK:HOME | OK:STOP | OK:ALL | OK:SPEED
//      PONG
//      ERR:<reason>
//

import Foundation

/// A command transmitted to the ESP32.
enum ArmCommand: Equatable {
    case all(ArmPose)
    case home
    case stop
    case get
    case ping
    case speed(Int)

    /// Movement speed limits in degrees per second.
    static let speedRange = 20...180
    /// Default movement speed in degrees per second.
    static let defaultSpeed = 90

    static func clampSpeed(_ value: Int) -> Int {
        min(max(value, speedRange.lowerBound), speedRange.upperBound)
    }

    /// The command text without its terminator.
    ///
    /// Angles are clamped to the mechanical envelope here as a last line of
    /// defence, so no code path can emit an unsafe `ALL:` command.
    var body: String {
        switch self {
        case .all(let pose):
            let safe = pose.clamped
            return "ALL:\(safe.base),\(safe.shoulder),\(safe.elbow),\(safe.gripper)"
        case .home:
            return "HOME"
        case .stop:
            return "STOP"
        case .get:
            return "GET"
        case .ping:
            return "PING"
        case .speed(let value):
            return "SPEED:\(ArmCommand.clampSpeed(value))"
        }
    }

    /// The command text including the trailing newline.
    var line: String { body + "\n" }

    /// Bytes written to the RX characteristic.
    var data: Data { Data(line.utf8) }

    /// Movement commands are throttled and replaced; everything else is not.
    var isMovement: Bool {
        if case .all = self { return true }
        return false
    }
}

/// A single complete line received from the ESP32.
enum ArmResponse: Equatable {
    case position(ArmPose)
    case ok(String)
    case pong
    case error(String)
    case unknown(String)

    /// Parses one complete line. Returns `nil` for blank lines.
    ///
    /// The parser is deliberately forgiving about whitespace, carriage returns
    /// and letter case, and never trusts the received angles: a `POS:` line is
    /// only accepted with exactly four integer fields, and each field is
    /// clamped into its safe range.
    static func parse(_ rawLine: String) -> ArmResponse? {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return nil }
        let upper = line.uppercased()

        if upper.hasPrefix("POS:") {
            let payload = String(line.dropFirst("POS:".count))
            guard let pose = parsePose(payload) else { return .unknown(line) }
            return .position(pose)
        }

        if upper.hasPrefix("OK:") {
            let payload = String(line.dropFirst("OK:".count))
                .trimmingCharacters(in: .whitespaces)
                .uppercased()
            guard !payload.isEmpty else { return .unknown(line) }
            return .ok(payload)
        }

        if upper.hasPrefix("ERR:") {
            let payload = String(line.dropFirst("ERR:".count))
                .trimmingCharacters(in: .whitespaces)
            return .error(payload.isEmpty ? "UNKNOWN" : payload)
        }

        if upper == "PONG" {
            return .pong
        }

        return .unknown(line)
    }

    /// Parses the `<base>,<shoulder>,<elbow>,<gripper>` payload of a `POS:` line.
    static func parsePose(_ payload: String) -> ArmPose? {
        let fields = payload.split(separator: ",", omittingEmptySubsequences: false)
        guard fields.count == 4 else { return nil }

        var values: [Int] = []
        values.reserveCapacity(4)
        for field in fields {
            let trimmed = field.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, let value = Int(trimmed) else { return nil }
            values.append(value)
        }

        return ArmPose(base: values[0],
                       shoulder: values[1],
                       elbow: values[2],
                       gripper: values[3]).clamped
    }
}
