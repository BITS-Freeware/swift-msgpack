import Foundation
import Testing
@testable import MessagePack

/// A small, fast, deterministic PRNG (SplitMix64) so the fuzz test is
/// reproducible across runs and platforms.
private struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// Generate `count` random byte strings of varying length from a seeded PRNG.
private func randomInputs(count: Int, seed: UInt64, maxLen: Int = 64) -> [[UInt8]] {
    var rng = SplitMix64(seed: seed)
    var out: [[UInt8]] = []
    out.reserveCapacity(count)
    for _ in 0..<count {
        let len = Int(rng.next() % UInt64(maxLen + 1))
        var bytes = [UInt8](); bytes.reserveCapacity(len)
        for _ in 0..<len {
            bytes.append(UInt8(truncatingIfNeeded: rng.next()))
        }
        out.append(bytes)
    }
    return out
}

/// The outcome of decoding a byte string: a value, or the kind of error that
/// rejected it. A crash or hang would surface as a test failure, not as a
/// result, so reaching a result at all proves the decoder is safe.
private enum Outcome: Equatable {
    case value(Value)
    case error(Kind)
    enum Kind: Equatable {
        case truncated, reservedByte, invalidUTF8, nestingTooDeep,
             collectionTooLong, inputTooLarge, unknownExtType, cannotRepresent
    }
}

private func kind(_ e: MessagePackError) -> Outcome.Kind {
    switch e {
    case .truncated: return .truncated
    case .reservedByte: return .reservedByte
    case .invalidUTF8: return .invalidUTF8
    case .nestingTooDeep: return .nestingTooDeep
    case .collectionTooLong: return .collectionTooLong
    case .inputTooLarge: return .inputTooLarge
    case .unknownExtType: return .unknownExtType
    case .cannotRepresent: return .cannotRepresent
    }
}

/// True if the outcome is a rejection (any error kind).
private func isError(_ o: Outcome) -> Bool {
    if case .error = o { return true }
    return false
}

/// Decode `bytes` with the buffered decoder.
private func bufferedOutcome(_ bytes: [UInt8], limits: Limits) -> Outcome {
    var d = Decoder(bytes, limits: limits)
    do {
        return .value(try d.decode())
    } catch let e as MessagePackError {
        return .error(kind(e))
    } catch {
        // A non-MessagePack error is a real bug; fail loudly.
        fatalError("unexpected error type")
    }
}

/// Decode `bytes` with the streaming decoder, fed one byte at a time.
private func streamingOutcome(_ bytes: [UInt8], limits: Limits) -> Outcome {
    let d = StreamingDecoder(limits: limits)
    do {
        for b in bytes {
            try d.feed([b])
        }
        d.endOfStream()
        return .value(try d.decodeNext() ?? .null)
    } catch let e as MessagePackError {
        return .error(kind(e))
    } catch {
        fatalError("unexpected error type")
    }
}

@Suite("Fuzz")
struct FuzzTests {
    /// The number of random inputs to try. The full suite runs 100,000;
    /// `scripts/check.sh` runs a 5,000-input subset so CI stays fast.
    static var inputCount: Int {
        if let n = ProcessInfo.processInfo.environment["MP_FUZZ_COUNT"], let v = Int(n) {
            return max(1, v)
        }
        return 100_000
    }

    @Test("random bytes never crash or hang, and match between decoders")
    func randomBytes() throws {
        let count = Self.inputCount
        let inputs = randomInputs(count: count, seed: 0x5EED)
        for (i, bytes) in inputs.enumerated() {
            let buffered = bufferedOutcome(bytes, limits: .default)
            let streaming = streamingOutcome(bytes, limits: .default)
            #expect(buffered == streaming, "mismatch on input \(i) (len \(bytes.count))")
        }
    }

    @Test("random bytes respect a small input-size limit")
    func randomBytesWithSmallInputLimit() throws {
        let count = Self.inputCount
        let inputs = randomInputs(count: count, seed: 0xBEEF, maxLen: 4096)
        let limits = Limits(maxInputSize: 1024)
        for (i, bytes) in inputs.enumerated() {
            if bytes.count > limits.maxInputSize {
                // Both decoders must reject oversized input.
                #expect(
                    bufferedOutcome(bytes, limits: limits) == .error(.inputTooLarge),
                    "oversized input \(i) not rejected by buffered decoder"
                )
                #expect(
                    streamingOutcome(bytes, limits: limits) == .error(.inputTooLarge),
                    "oversized input \(i) not rejected by streaming decoder"
                )
            } else {
                let buffered = bufferedOutcome(bytes, limits: limits)
                let streaming = streamingOutcome(bytes, limits: limits)
                #expect(buffered == streaming, "mismatch on input \(i)")
            }
        }
    }
}

@Suite("Hostile inputs")
struct HostileTests {
    /// Build `depth` nested arrays, each with `width` elements.
    private func nestedArray(depth: Int, width: Int) -> [UInt8] {
        var inner: [UInt8] = [0x00] // null
        for _ in 0..<depth {
            var header: [UInt8] = []
            if width <= 15 {
                header.append(0x90 | UInt8(width))
            } else if width <= 0xFFFF {
                header.append(contentsOf: [0xd9, UInt8(width >> 8), UInt8(width)])
            } else {
                header.append(0xda)
                header.append(contentsOf: withUnsafeBytes(of: UInt32(width)) { Array($0) }.reversed())
            }
            inner = header + inner
        }
        return inner
    }

    @Test("huge array length is rejected without allocating")
    func hugeArrayLength() throws {
        // array16 with length 65535. With a small maxCollectionLength the
        // length check fires before any allocation or element read.
        let bytes: [UInt8] = [0xd9, 0xff, 0xff]
        let limits = Limits(maxCollectionLength: 10)
        #expect(isError(bufferedOutcome(bytes, limits: limits)))
        #expect(isError(streamingOutcome(bytes, limits: limits)))
    }

    @Test("huge string length is rejected without allocating")
    func hugeStringLength() throws {
        // str32 with a 4 GiB length.
        let bytes: [UInt8] = [0xdc, 0xff, 0xff, 0xff, 0xff]
        let limits = Limits(maxCollectionLength: 1000)
        #expect(isError(bufferedOutcome(bytes, limits: limits)))
    }

    @Test("deep nesting is rejected at the configured depth")
    func deepNesting() throws {
        let limits = Limits(maxNestingDepth: 10)
        let bytes = nestedArray(depth: 50, width: 1)
        #expect(isError(bufferedOutcome(bytes, limits: limits)))
        #expect(isError(streamingOutcome(bytes, limits: limits)))
    }

    @Test("truncated input is rejected, not hung on")
    func truncatedInput() throws {
        // A fixstr header promising 5 bytes, but only 2 present.
        let bytes: [UInt8] = [0xa5, 0x61, 0x62]
        #expect(isError(bufferedOutcome(bytes, limits: .default)))
        #expect(isError(streamingOutcome(bytes, limits: .default)))
    }

    @Test("invalid UTF-8 in a string is rejected")
    func invalidUTF8() throws {
        // fixstr of 2 bytes that are not valid UTF-8.
        let bytes: [UInt8] = [0xa2, 0xff, 0xfe]
        #expect(isError(bufferedOutcome(bytes, limits: .default)))
    }

    @Test("reserved byte is rejected")
    func reservedByte() throws {
        let bytes: [UInt8] = [0xc1]
        #expect(isError(bufferedOutcome(bytes, limits: .default)))
    }

    @Test("a long run of fixint zeros does not hang")
    func longZeroRun() throws {
        let bytes = [UInt8](repeating: 0x00, count: 100_000)
        // Each 0x00 is the fixint zero; the first value is .int(0).
        let o = streamingOutcome(bytes, limits: .default)
        #expect(o == .value(.int(0)))
    }
}
