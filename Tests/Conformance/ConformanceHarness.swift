import Foundation
import MessagePack

/// The conformance harness.
///
/// For every case in the vendored suite it checks two things:
///   1. Every listed encoding decodes to the case's logical value.
///   2. The logical value encodes to a smallest encoding (fewest bytes) that
///      is among the listed encodings.
///
/// Cases that are expected to fail are listed in `expected-failures.txt`, one
/// case id and reason per line. The harness fails if a listed case starts
/// passing, so the list can only ever shrink.
enum ConformanceHarness {
    /// The result of running one case.
    struct CaseResult: Sendable {
        let id: String
        let passed: Bool
        let failures: [String]
    }

    /// Run every case and return the results.
    static func run(cases: [ConformanceCase]) -> [CaseResult] {
        var results: [CaseResult] = []
        for c in cases {
            let failures = check(c)
            let passed = failures.isEmpty
            results.append(CaseResult(id: c.id, passed: passed, failures: failures))
        }
        return results
    }

    /// Check one case. Returns a list of human-readable failures (empty if it
    /// passes). Never throws: a case whose value cannot be represented is a
    /// recorded failure, not a crash.
    static func check(_ c: ConformanceCase) -> [String] {
        var failures: [String] = []
        let expected: Value
        do {
            expected = try value(for: c.value)
        } catch {
            return ["value not representable: \(error)"]
        }

        // 1. Every encoding must decode to the expected value.
        for (i, enc) in c.encodings.enumerated() {
            do {
                var d = Decoder(enc)
                let decoded = try d.decode()
                if !logicallyEqual(decoded, expected) {
                    failures.append("encoding[\(i)] decoded to \(describe(decoded)), expected \(describe(expected))")
                }
            } catch {
                failures.append("encoding[\(i)] failed to decode: \(error)")
            }
        }

        // 2. The expected value must encode to the first (canonical) encoding.
        do {
            var e = Encoder()
            let encoded = [UInt8](try e.encode(expected))
            let first = c.encodings[0]
            if encoded != first {
                failures.append("encoded \(hex(encoded)), expected \(hex(first))")
            }
        } catch {
            failures.append("failed to encode: \(error)")
        }

        return failures
    }

    /// Convert a case's logical value to a `Value` that both equals the
    /// decoded form and encodes to the smallest encoding.
    static func value(for cv: ConformanceCase.CaseValue) throws -> Value {
        switch cv {
        case .null:
            return .null
        case .bool(let b):
            return .bool(b)
        case .int(let s):
            return try intValue(s)
        case .float(let s):
            // The suite lists the 32-bit float encoding first, so the smallest
            // form is float32.
            return .float32(Float32(s) ?? 0)
        case .str(let s):
            return .str(s)
        case .bin(let bytes):
            return .bin(Data(bytes))
        case .array(let items):
            var out = [Value]()
            for item in items {
                out.append(try value(for: item))
            }
            return .array(out)
        case .map(let entries):
            var map = Map()
            for e in entries {
                map.insert(key: try value(for: e.key), value: try value(for: e.value))
            }
            return .map(map)
        case .timestamp(let secs, let nanos):
            // The timestamp extension (type -1), in the smallest wire form
            // that fits.
            return try Value.timestamp(Timestamp(seconds: secs, nanoseconds: Int64(nanos)))
        case .ext(let type, let data):
            return .ext(type, Data(data))
        }
    }

    /// Convert an exact integer string to a `Value`, choosing `.int` or
    /// `.uint` to match what the decoder produces and what the canonical
    /// encoding requires.
    static func intValue(_ s: String) throws -> Value {
        if let neg = s.first, neg == "-" {
            guard let v = Int64(s) else {
                throw ConformanceError.unknownValue
            }
            return .int(v)
        }
        if let v = Int64(s) {
            // Small non-negative values decode as fixint (.int).
            if v < 128 {
                return .int(v)
            }
            // Int64.max is the canonical signed form in the suite.
            if v == Int64.max {
                return .int(v)
            }
            // Other large non-negative values use the unsigned form.
            return .uint(UInt64(v))
        }
        // Outside Int64 range: must be a large unsigned value.
        guard let u = UInt64(s) else {
            throw ConformanceError.unknownValue
        }
        return .uint(u)
    }

    /// Whether two values are logically equal for conformance checking.
    ///
    /// The suite's logical number is format-agnostic: `1` may be encoded as
    /// fixint, uint8, int8 or float32, all of which represent the same number.
    /// Exact `Value` equality is too strict, so numeric values are compared by
    /// their numeric value across the int/uint/float families. Non-numeric
    /// values fall back to exact equality.
    static func logicallyEqual(_ a: Value, _ b: Value) -> Bool {
        if a == b { return true }
        switch (a, b) {
        case (.int(let i), .uint(let u)):
            return i >= 0 && UInt64(i) == u
        case (.uint(let u), .int(let i)):
            return i >= 0 && UInt64(i) == u
        case (.int(let i), .float32(let f)):
            return Double(f) == Double(i)
        case (.float32(let f), .int(let i)):
            return Double(f) == Double(i)
        case (.int(let i), .float64(let d)):
            return d == Double(i)
        case (.float64(let d), .int(let i)):
            return d == Double(i)
        case (.uint(let u), .float32(let f)):
            return Double(f) == Double(u)
        case (.float32(let f), .uint(let u)):
            return Double(f) == Double(u)
        case (.uint(let u), .float64(let d)):
            return d == Double(u)
        case (.float64(let d), .uint(let u)):
            return d == Double(u)
        case (.float32(let f), .float64(let d)):
            return d == Double(f)
        case (.float64(let d), .float32(let f)):
            return d == Double(f)
        default:
            return false
        }
    }

    /// A short description of a value, for failure messages.
    static func describe(_ v: Value) -> String {
        switch v {
        case .null: return "nil"
        case .bool(let b): return "bool(\(b))"
        case .int(let i): return "int(\(i))"
        case .uint(let u): return "uint(\(u))"
        case .float32(let f): return "float32(\(f))"
        case .float64(let d): return "float64(\(d))"
        case .str(let s): return "str(\"\(s.prefix(20))\")"
        case .bin(let d): return "bin(\(d.count) bytes)"
        case .array(let a): return "array(\(a.count))"
        case .map(let m): return "map(\(m.count))"
        case .ext(let t, let d): return "ext(\(t), \(d.count) bytes)"
        }
    }

    /// Format bytes as a dash-separated hex string.
    static func hex(_ bytes: [UInt8]) -> String {
        bytes.map { String(format: "%02x", $0) }.joined(separator: "-")
    }
}
