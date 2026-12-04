import Foundation

/// A single conformance case from the vendored msgpack-test-suite.
///
/// Each case has a logical value (given in the suite's JSON) and a list of
/// valid encodings. The first encoding is the smallest (canonical) one.
struct ConformanceCase: Sendable {
    /// The source file the case came from, e.g. `20.number-positive.yaml`.
    let file: String
    /// A stable identifier for the case within its file.
    let id: String
    /// The logical value, as an exact integer when the suite gives a number.
    let value: CaseValue
    /// The valid encodings, in order; the first is the smallest.
    let encodings: [[UInt8]]

    /// A logical value as the suite expresses it.
    enum CaseValue: Sendable {
        case null
        case bool(Bool)
        /// An exact integer, possibly outside the 64-bit range.
        case int(String)
        /// An exact floating-point number, as the suite's decimal string.
        case float(String)
        case str(String)
        case bin([UInt8])
        case array([CaseValue])
        case map([(key: CaseValue, value: CaseValue)])
        /// A timestamp: (seconds, nanoseconds).
        case timestamp(seconds: Int64, nanos: Int32)
        /// An extension: (type, payload).
        case ext(type: Int8, data: [UInt8])
    }
}

/// Loads the vendored msgpack-test-suite and parses it into cases.
enum ConformanceSuite {
    /// Load every case from the vendored suite.
    ///
    /// - Parameter directory: The directory containing
    ///   `msgpack-test-suite.json`.
    static func load(from directory: URL) throws -> [ConformanceCase] {
        let url = directory.appendingPathComponent("msgpack-test-suite.json")
        let data = try Data(contentsOf: url)
        guard let text = String(data: data, encoding: .utf8) else {
            throw ConformanceError.badFormat
        }
        let json = try JsonParser.parse(text)
        guard let top = json.asObject else {
            throw ConformanceError.badFormat
        }
        var cases: [ConformanceCase] = []
        // Sort by file name so the order is deterministic.
        for (file, value) in top.sorted(by: { $0.key < $1.key }) {
            guard let arr = value.asArray else {
                throw ConformanceError.badFormat
            }
            for (i, raw) in arr.enumerated() {
                let caseValue = try parseValue(raw)
                guard let encs = raw.member("msgpack")?.asArray else {
                    throw ConformanceError.missingEncodings
                }
                var encStrings: [String] = []
                for e in encs {
                    guard let s = e.asString else {
                        throw ConformanceError.missingEncodings
                    }
                    encStrings.append(s)
                }
                let encodings = try encStrings.map { try parseHex($0) }
                cases.append(ConformanceCase(
                    file: file,
                    id: "\(file)#\(i)",
                    value: caseValue,
                    encodings: encodings
                ))
            }
        }
        return cases
    }

    /// Parse the logical value out of a raw case object.
    private static func parseValue(_ raw: JsonValue) throws -> ConformanceCase.CaseValue {
        if raw.member("nil") != nil {
            return .null
        }
        if let b = raw.member("bool")?.asBool {
            return .bool(b)
        }
        if let n = raw.member("number") {
            return numberValue(n)
        }
        if let b = raw.member("bignum")?.asString {
            return .int(b)
        }
        if let s = raw.member("string")?.asString {
            return .str(s)
        }
        if let b = raw.member("binary")?.asString {
            return .bin(try parseHex(b))
        }
        if let a = raw.member("array")?.asArray {
            return try .array(a.map { try parseAny($0) })
        }
        if let m = raw.member("map")?.asObject {
            // JSON objects have string keys.
            var entries: [(key: ConformanceCase.CaseValue, value: ConformanceCase.CaseValue)] = []
            for (k, v) in m {
                entries.append((key: .str(k), value: try parseAny(v)))
            }
            return .map(entries)
        }
        if let t = raw.member("timestamp")?.asArray {
            let secs = (t.first?.asNumber).map { Int64($0) ?? 0 } ?? 0
            let nanos = (t.count > 1 ? t[1].asNumber : nil).map { Int32($0) ?? 0 } ?? 0
            return .timestamp(seconds: secs, nanos: nanos)
        }
        if let e = raw.member("ext")?.asArray {
            let type = (e.first?.asNumber).map { Int8($0) ?? 0 } ?? 0
            let data = try parseHex(e.count > 1 ? (e[1].asString ?? "") : "")
            return .ext(type: type, data: data)
        }
        throw ConformanceError.unknownValue
    }

    /// Parse an arbitrary JSON value (used inside arrays and maps).
    private static func parseAny(_ any: JsonValue) throws -> ConformanceCase.CaseValue {
        switch any {
        case .null:
            return .null
        case .bool(let b):
            return .bool(b)
        case .number(let s):
            return numberValue(.number(s))
        case .string(let s):
            return .str(s)
        case .array(let a):
            return try .array(a.map { try parseAny($0) })
        case .object(let m):
            var entries: [(key: ConformanceCase.CaseValue, value: ConformanceCase.CaseValue)] = []
            for (k, v) in m {
                entries.append((key: .str(k), value: try parseAny(v)))
            }
            return .map(entries)
        }
    }

    /// Convert a JSON number to a `CaseValue`, distinguishing floats from
    /// integers. A number with a fractional part or an exponent is a float;
    /// otherwise it is an integer. The exact decimal text is preserved so
    /// large integers are not corrupted by a floating-point round-trip.
    private static func numberValue(_ n: JsonValue) -> ConformanceCase.CaseValue {
        guard let s = n.asNumber else {
            return .int(String(describing: n))
        }
        if s.contains(".") || s.contains("e") || s.contains("E") {
            return .float(s)
        }
        return .int(s)
    }

    /// Parse a dash-separated hex string into bytes.
    static func parseHex(_ s: String) throws -> [UInt8] {
        let parts = s.split(separator: "-").map(String.init)
        var out: [UInt8] = []
        out.reserveCapacity(parts.count)
        for p in parts {
            guard p.count == 2, let b = UInt8(p, radix: 16) else {
                throw ConformanceError.badHex
            }
            out.append(b)
        }
        return out
    }
}

enum ConformanceError: Error, Equatable {
    case badFormat
    case missingEncodings
    case badHex
    case unknownValue
}

