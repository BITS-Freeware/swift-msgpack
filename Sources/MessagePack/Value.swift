import Foundation

/// A single MessagePack value, preserving the exact format family it was
/// decoded from (or will be encoded as).
///
/// Signed and unsigned 64-bit integers are kept apart, as are 32- and 64-bit
/// floats. Strings are validated UTF-8; invalid UTF-8 is preserved as raw
/// bytes and reported by the string accessors.
public enum Value: Equatable, Hashable, Sendable {
    case null
    case bool(Bool)
    /// A signed 64-bit integer.
    case int(Int64)
    /// An unsigned 64-bit integer.
    case uint(UInt64)
    case float32(Float32)
    case float64(Double)
    /// A string. Always valid UTF-8.
    case str(String)
    /// Raw bytes.
    case bin(Data)
    /// An array of values, in order.
    case array([Value])
    /// A map with ordered entries and keys of any type.
    case map(Map)
    /// An extension value: a signed 8-bit type and a byte payload.
    case ext(Int8, Data)

    /// The kind of this value, for pattern matching and reporting.
    public var kind: Kind {
        switch self {
        case .null: return .null
        case .bool: return .bool
        case .int: return .int
        case .uint: return .uint
        case .float32: return .float32
        case .float64: return .float64
        case .str: return .str
        case .bin: return .bin
        case .array: return .array
        case .map: return .map
        case .ext: return .ext
        }
    }

    /// The family of a value, independent of the concrete payload.
    public enum Kind: Equatable, Hashable, Sendable {
        case null, bool, int, uint, float32, float64, str, bin, array, map, ext
    }
}

// MARK: - Equality and hashing

/// Equality and hashing compare floats by their exact bit pattern, not by
/// numeric value. This keeps the "exact format" promise: `-0.0` and `0.0`
/// are distinct (they encode to different wire bytes), and a NaN is equal to
/// a NaN with the same payload (synthesized `==` would say a NaN is never
/// equal to anything, not even itself).
extension Value {
    public static func == (lhs: Value, rhs: Value) -> Bool {
        switch (lhs, rhs) {
        case (.null, .null):
            return true
        case (.bool(let a), .bool(let b)):
            return a == b
        case (.int(let a), .int(let b)):
            return a == b
        case (.uint(let a), .uint(let b)):
            return a == b
        case (.float32(let a), .float32(let b)):
            return a.bitPattern == b.bitPattern
        case (.float64(let a), .float64(let b)):
            return a.bitPattern == b.bitPattern
        case (.str(let a), .str(let b)):
            return a == b
        case (.bin(let a), .bin(let b)):
            return a == b
        case (.array(let a), .array(let b)):
            return a == b
        case (.map(let a), .map(let b)):
            return a == b
        case (.ext(let ta, let da), .ext(let tb, let db)):
            return ta == tb && da == db
        default:
            return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch self {
        case .null:
            hasher.combine(0)
        case .bool(let v):
            hasher.combine(1); hasher.combine(v)
        case .int(let v):
            hasher.combine(2); hasher.combine(v)
        case .uint(let v):
            hasher.combine(3); hasher.combine(v)
        case .float32(let v):
            hasher.combine(4); hasher.combine(v.bitPattern)
        case .float64(let v):
            hasher.combine(5); hasher.combine(v.bitPattern)
        case .str(let v):
            hasher.combine(6); hasher.combine(v)
        case .bin(let v):
            hasher.combine(7); hasher.combine(v)
        case .array(let v):
            hasher.combine(8); hasher.combine(v)
        case .map(let v):
            hasher.combine(9); hasher.combine(v)
        case .ext(let t, let d):
            hasher.combine(10); hasher.combine(t); hasher.combine(d)
        }
    }
}

// MARK: - Exact integer accessors

extension Value {
    /// The value as a signed 64-bit integer, or `nil` if it is not an integer
    /// or does not fit in `Int64`.
    public var asInt: Int64? {
        switch self {
        case .int(let v): return v
        case .uint(let v): return Int64(exactly: v)
        default: return nil
        }
    }

    /// The value as an unsigned 64-bit integer, or `nil` if it is not an
    /// integer or is negative.
    public var asUInt: UInt64? {
        switch self {
        case .uint(let v): return v
        case .int(let v): return v >= 0 ? UInt64(v) : nil
        default: return nil
        }
    }

    /// The value as a 32-bit float, or `nil` if it is not a 32-bit float.
    public var asFloat32: Float32? {
        if case .float32(let v) = self { return v }
        return nil
    }

    /// The value as a 64-bit float, or `nil` if it is not a 64-bit float.
    public var asFloat64: Double? {
        if case .float64(let v) = self { return v }
        return nil
    }

    /// The value as a string, or `nil` if it is not a string.
    public var asString: String? {
        if case .str(let v) = self { return v }
        return nil
    }

    /// The value as raw bytes, or `nil` if it is not a binary value.
    public var asData: Data? {
        if case .bin(let v) = self { return v }
        return nil
    }

    /// The value as an array, or `nil` if it is not an array.
    public var asArray: [Value]? {
        if case .array(let v) = self { return v }
        return nil
    }

    /// The value as a map, or `nil` if it is not a map.
    public var asMap: Map? {
        if case .map(let v) = self { return v }
        return nil
    }

    /// The extension type and payload, or `nil` if it is not an extension.
    public var asExt: (type: Int8, data: Data)? {
        if case .ext(let t, let d) = self { return (t, d) }
        return nil
    }

    /// The value as a boolean, or `nil` if it is not a boolean.
    public var asBool: Bool? {
        if case .bool(let v) = self { return v }
        return nil
    }
}

// MARK: - Map

/// An ordered MessagePack map. Keys may be any value type. Duplicate keys are
/// preserved; use `duplicateKeys` to detect them.
public struct Map: Equatable, Hashable, Sendable {
    /// A single key/value entry.
    public struct Entry: Equatable, Hashable, Sendable {
        public let key: Value
        public let value: Value
        public init(key: Value, value: Value) {
            self.key = key
            self.value = value
        }
    }

    public private(set) var entries: [Entry]

    public init() {
        self.entries = []
    }

    public init(entries: [Entry]) {
        self.entries = entries
    }

    /// The number of entries, including duplicates.
    public var count: Int { entries.count }

    /// The value for the first entry with the given key, or `nil`.
    public subscript(key: Value) -> Value? {
        for e in entries where e.key == key {
            return e.value
        }
        return nil
    }

    /// Append a key/value entry.
    public mutating func insert(key: Value, value: Value) {
        entries.append(Entry(key: key, value: value))
    }

    /// The keys that appear more than once, in first-seen order.
    public var duplicateKeys: [Value] {
        var seen = Set<Value>()
        var dups = [Value]()
        var reported = Set<Value>()
        for e in entries {
            if seen.contains(e.key) {
                if !reported.contains(e.key) {
                    dups.append(e.key)
                    reported.insert(e.key)
                }
            } else {
                seen.insert(e.key)
            }
        }
        return dups
    }

    /// Whether any key appears more than once.
    public var hasDuplicateKeys: Bool {
        var seen = Set<Value>()
        for e in entries {
            if !seen.insert(e.key).inserted {
                return true
            }
        }
        return false
    }
}
