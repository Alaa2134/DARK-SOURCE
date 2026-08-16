//
//  LineAssembler.swift
//  HORUS ARM
//
//  BLE notifications arrive in arbitrary chunks: a single line can be split
//  across packets and several lines can share one packet. This assembler keeps
//  an incoming byte buffer, splits only on "\n", retains any incomplete final
//  fragment and hands back complete lines.
//

import Foundation

struct LineAssembler {
    /// Newline byte the protocol terminates every message with.
    static let terminator: UInt8 = 0x0A
    /// A misbehaving peer must never be able to grow the buffer without bound.
    static let maximumBufferedBytes = 4096

    private var buffer = Data()

    /// Number of bytes currently held back as an incomplete fragment.
    var bufferedByteCount: Int { buffer.count }

    /// Set when a fragment exceeded `maximumBufferedBytes` and was discarded.
    private(set) var didDiscardOverflow = false

    init() {}

    /// Appends received bytes and returns every complete line they finished.
    mutating func append(_ data: Data) -> [String] {
        guard !data.isEmpty else { return [] }
        buffer.append(data)

        let pieces = buffer.split(separator: LineAssembler.terminator,
                                  omittingEmptySubsequences: false)

        // `split` always returns at least one element; the last one is the
        // still-incomplete remainder (empty when the data ended with "\n").
        guard let remainder = pieces.last else {
            buffer.removeAll(keepingCapacity: true)
            return []
        }

        buffer = Data(remainder)

        if buffer.count > LineAssembler.maximumBufferedBytes {
            buffer.removeAll(keepingCapacity: true)
            didDiscardOverflow = true
        }

        return pieces.dropLast().map { chunk in
            String(decoding: chunk, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// Convenience for tests and for text-based sources.
    mutating func append(_ text: String) -> [String] {
        append(Data(text.utf8))
    }

    /// Drops any partial fragment. Called whenever the link is torn down so a
    /// stale half-line can never merge with the next connection's traffic.
    mutating func reset() {
        buffer.removeAll(keepingCapacity: false)
        didDiscardOverflow = false
    }
}
