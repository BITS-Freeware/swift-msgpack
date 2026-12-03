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
        let json = try JSONSerialization.jsonObject(with: data)
        guard let dict = json as? [String: Any] else {
            throw ConformanceError.badFormat
        }
        var cases: [ConformanceCase] = []
        // Sort by file name so the order is deterministic.
        for file in dict.keys.sorted() {
            guard let arr = dict[file] as? [[String: Any]] else {
                throw ConformanceError.badFormat
            }
            for (i, raw) in arr.enumerated() {
                let caseValue = try parseValue(raw)
                guard let encs = raw["msgpack"] as? [String] else {
                    throw ConformanceError.missingEncodings
                }
                let encodings = try encs.map { try parseHex($0) }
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

    /// Parse the logical value out of a raw case dictionary.
    private static func parseValue(_ raw: [String: Any]) throws -> ConformanceCase.CaseValue {
        if raw["nil"] != nil {
            return .null
        }
        if let b = raw["bool"] as? Bool {
            return .bool(b)
        }
        if let n = raw["number"] {
            return numberValue(n)
        }
        if let b = raw["bignum"] as? String {
            return .int(b)
        }
        if let s = raw["string"] as? String {
            return .str(s)
        }
        if let b = raw["binary"] as? String {
            return .bin(try parseHex(b))
        }
        if let a = raw["array"] as? [Any] {
            return try .array(a.map { try parseAny($0) })
        }
        if let m = raw["map"] as? [String: Any] {
            // JSON objects have string keys.
            var entries: [(key: ConformanceCase.CaseValue, value: ConformanceCase.CaseValue)] = []
            for (k, v) in m {
                entries.append((key: .str(k), value: try parseAny(v)))
            }
            return .map(entries)
        }
        if let t = raw["timestamp"] as? [Any] {
            let secs = (t[0] as? NSNumber)?.int64Value ?? 0
            let nanos = (t[1] as? NSNumber)?.int32Value ?? 0
            return .timestamp(seconds: secs, nanos: nanos)
        }
        if let e = raw["ext"] as? [Any] {
            let type = Int8((e[0] as? NSNumber)?.int8Value ?? 0)
            let data = try parseHex(e[1] as? String ?? "")
            return .ext(type: type, data: data)
        }
        throw ConformanceError.unknownValue
    }

    /// Parse an arbitrary JSON value (used inside arrays and maps).
    private static func parseAny(_ any: Any) throws -> ConformanceCase.CaseValue {
        if any is NSNull {
            return .null
        }
        // A real JSON boolean is a CFBoolean; a JSON number is an NSNumber
        // that is *not* a CFBoolean. `as? Bool` is unreliable here because
        // NSNumber bridges to Bool for any non-zero value.
        if CFGetTypeID(any as CFTypeRef) == CFBooleanGetTypeID() {
            return .bool((any as! NSNumber).boolValue)
        }
        if let n = any as? NSNumber {
            return numberValue(n)
        }
        if let s = any as? String {
            return .str(s)
        }
        if let a = any as? [Any] {
            return try .array(a.map { try parseAny($0) })
        }
        if let m = any as? [String: Any] {
            var entries: [(key: ConformanceCase.CaseValue, value: ConformanceCase.CaseValue)] = []
            for (k, v) in m {
                entries.append((key: .str(k), value: try parseAny(v)))
            }
            return .map(entries)
        }
        throw ConformanceError.unknownValue
    }

    /// Convert a JSON number to an exact integer string.
    ///
    /// `NSNumber.stringValue` preserves the exact representation the number
    /// was parsed from, so large integers (e.g. `18446744073709551615`) are
    /// not corrupted by a double round-trip.
    private static func exactNumberString(_ n: Any) -> String {
        if let num = n as? NSNumber {
            return num.stringValue
        }
        return String(describing: n)
    }

    /// Convert a JSON number to a `CaseValue`, distinguishing floats from
    /// integers. `CFNumberIsFloatType` reports `true` for numbers the JSON
    /// parser stored as a floating-point type (e.g. `0.5`), and `false` for
    /// integer-valued numbers (e.g. `1`, `4294967296`).
    private static func numberValue(_ n: Any) -> ConformanceCase.CaseValue {
        guard let num = n as? NSNumber else {
            return .int(String(describing: n))
        }
        if CFNumberIsFloatType(num) {
            return .float(num.stringValue)
        }
        return .int(num.stringValue)
    }

    /// Parse a dash-separated hex string into bytes.
    static func parseHex(_ s: String) throws -> [UInt8] {
        let parts = s.split(separator: "-").map(String.init)
        var out = [UInt8]()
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
