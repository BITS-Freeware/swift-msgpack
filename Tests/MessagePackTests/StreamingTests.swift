import Foundation
import Testing
@testable import MessagePack

/// Encode a single value with a fresh buffered encoder and return its bytes.
private func encodeOne(_ value: Value) throws -> [UInt8] {
    var e = Encoder()
    return [UInt8](try e.encode(value))
}

/// Split `bytes` into chunks of at most `size` bytes.
private func chunks(_ bytes: [UInt8], size: Int) -> [[UInt8]] {
    guard size > 0 else { return [bytes] }
    var out: [[UInt8]] = []
    var i = 0
    while i < bytes.count {
        let end = min(i + size, bytes.count)
        out.append(Array(bytes[i..<end]))
        i = end
    }
    return out
}

/// Feed `bytes` to a streaming decoder in chunks of `size`, then decode up to
/// `count` values. Returns the decoded values.
private func decodeInChunks(
    _ bytes: [UInt8],
    chunkSize: Int,
    count: Int,
    limits: Limits = .default
) throws -> [Value] {
    let decoder = StreamingDecoder(limits: limits)
    for c in chunks(bytes, size: chunkSize) {
        try decoder.feed(c)
    }
    decoder.endOfStream()
    var out: [Value] = []
    for _ in 0..<count {
        let v = try decoder.decodeNext()
        if let v {
            out.append(v)
        } else {
            break
        }
    }
    return out
}

@Suite("Streaming decode")
struct StreamingDecodeTests {
    @Test("single value, whole chunk")
    func singleValueWholeChunk() throws {
        let bytes = try encodeOne(.str("hello"))
        let got = try decodeInChunks([UInt8](bytes), chunkSize: 100, count: 1)
        #expect(got == [.str("hello")])
    }

    @Test("single value, one byte per chunk")
    func singleValueOneBytePerChunk() throws {
        let bytes = try encodeOne(.int(-12345))
        let got = try decodeInChunks([UInt8](bytes), chunkSize: 1, count: 1)
        #expect(got == [.int(-12345)])
    }

    @Test("value spanning arbitrary chunk boundaries")
    func valueSpanningChunkBoundaries() throws {
        let value = Value.map(
            Map(entries: [
                .init(key: .str("k"), value: .array([.int(1), .int(2), .int(3)])),
                .init(key: .int(7), value: .str("abc")),
            ])
        )
        let bytes = try encodeOne(value)
        for size in [1, 2, 3, 5, 7, 16] {
            let got = try decodeInChunks([UInt8](bytes), chunkSize: size, count: 1)
            #expect(got == [value], "chunk size \(size)")
        }
    }

    @Test("multiple values in one stream")
    func multipleValuesInOneStream() throws {
        let values: [Value] = [
            .null, .bool(true), .int(-42), .uint(1_000_000),
            .str("hi"), .bin(Data([1, 2, 3])),
            .array([.int(1), .int(2)]),
            .float64(3.5),
        ]
        var all: [UInt8] = []
        let enc = StreamingEncoder()
        for v in values {
            all.append(contentsOf: try enc.encode(v))
        }
        let got = try decodeInChunks(all, chunkSize: 3, count: values.count)
        #expect(got == values)
    }

    @Test("incomplete value before endOfStream returns nil")
    func incompleteBeforeEndReturnsNil() throws {
        let bytes = try encodeOne(.str("hello"))
        let decoder = StreamingDecoder()
        try decoder.feed(Array(bytes.prefix(3)))
        let v = try decoder.decodeNext()
        #expect(v == nil)
        try decoder.feed(Array(bytes.dropFirst(3)))
        let v2 = try decoder.decodeNext()
        #expect(v2 == .str("hello"))
    }

    @Test("incomplete value after endOfStream throws truncated")
    func incompleteAfterEndThrows() throws {
        let bytes = try encodeOne(.str("hello"))
        let decoder = StreamingDecoder()
        try decoder.feed(Array(bytes.prefix(3)))
        decoder.endOfStream()
        #expect(throws: MessagePackError.self) {
            _ = try decoder.decodeNext()
        }
    }

    @Test("empty stream after endOfStream throws truncated")
    func emptyStreamAfterEndThrows() throws {
        let decoder = StreamingDecoder()
        decoder.endOfStream()
        #expect(throws: MessagePackError.self) {
            _ = try decoder.decodeNext()
        }
    }

    @Test("input larger than maxInputSize is rejected on feed")
    func inputLargerThanLimitRejectedOnFeed() throws {
        let limits = Limits(maxInputSize: 10)
        let decoder = StreamingDecoder(limits: limits)
        #expect(throws: MessagePackError.self) {
            try decoder.feed([UInt8](repeating: 0x00, count: 11))
        }
    }
}

@Suite("Streaming encode")
struct StreamingEncodeTests {
    @Test("each value is returned whole")
    func eachValueReturnedWhole() throws {
        let enc = StreamingEncoder()
        let a = try enc.encode(.str("a"))
        let b = try enc.encode(.int(99))
        var e1 = Encoder()
        var e2 = Encoder()
        #expect(a == [UInt8](try e1.encode(.str("a"))))
        #expect(b == [UInt8](try e2.encode(.int(99))))
    }

    @Test("buffer does not grow across calls")
    func bufferDoesNotGrowAcrossCalls() throws {
        let enc = StreamingEncoder()
        for i in 0..<1000 {
            let bytes = try enc.encode(.int(Int64(i)))
            var e = Encoder()
            let expected = [UInt8](try e.encode(.int(Int64(i))))
            #expect(bytes == expected, "i=\(i)")
        }
    }

    @Test("round trip through streaming encode and decode")
    func roundTripStreaming() throws {
        let values: [Value] = [
            .null, .bool(false), .bool(true),
            .int(Int64.min), .int(Int64.max),
            .uint(UInt64.max),
            .float32(-1.5), .float64(2.25),
            .str(""), .str("unicode: \u{1F600}"),
            .bin(Data([0, 1, 255])),
            .array([]),
            .array([.int(1), .str("x"), .array([.bool(true)])]),
        ]
        var all: [UInt8] = []
        let enc = StreamingEncoder()
        for v in values {
            all.append(contentsOf: try enc.encode(v))
        }
        let got = try decodeInChunks(all, chunkSize: 4, count: values.count)
        #expect(got == values)
    }
}
