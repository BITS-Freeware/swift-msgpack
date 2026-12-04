import Foundation

// MARK: - Encode node

/// A node in the tree the encoder builds. Reference type: containers hold a
/// node and mutate it in place as values are encoded. A node starts empty
/// (`.null`) and is filled by the container that owns it.
final class EncodeNode: @unchecked Sendable {
    /// What kind of value this node will materialize to.
    enum Kind {
        case leaf
        case array
        case map
    }

    enum Leaf {
        case null
        case bool(Bool)
        case int(Int64)
        case uint(UInt64)
        case float32(Float32)
        case float64(Double)
        case str(String)
        case bin(Data)
        /// An already-resolved `Value` (used for `Date` under a strategy).
        case value(Value)
    }

    /// The kind of value this node holds.
    var kind: Kind = .leaf
    /// The leaf value, set by a single-value container.
    var value: Leaf = .null
    /// The array entries, appended by an unkeyed container.
    var arrayEntries: [EncodeNode] = []
    /// The map entries, appended by a keyed container.
    var mapEntries: [(key: Value, value: EncodeNode)] = []

    init(_ leaf: Leaf = .null) {
        self.value = leaf
    }

    /// Materialize this node into a `Value` tree.
    ///
    /// - Throws: `MessagePackError.cannotRepresent` if a timestamp is
    ///   outside the range the 96-bit form can carry.
    func materialize() throws -> Value {
        switch kind {
        case .map:
            var map = Map()
            for entry in mapEntries {
                map.insert(key: entry.key, value: try entry.value.materialize())
            }
            return .map(map)
        case .array:
            var elements = [Value]()
            elements.reserveCapacity(arrayEntries.count)
            for entry in arrayEntries {
                elements.append(try entry.materialize())
            }
            return .array(elements)
        case .leaf:
            switch value {
            case .null:
                return .null
            case .bool(let b):
                return .bool(b)
            case .int(let v):
                return .int(v)
            case .uint(let v):
                return .uint(v)
            case .float32(let v):
                return .float32(v)
            case .float64(let v):
                return .float64(v)
            case .str(let s):
                return .str(s)
            case .bin(let d):
                return .bin(d)
            case .value(let v):
                return v
            }
        }
    }
}

// MARK: - Coding keys

/// A coding key for an element of an unkeyed container, by index.
struct CodingKeyIndex: CodingKey {
    let rawValue: Int
    var stringValue: String { "\(rawValue)" }
    var intValue: Int? { rawValue }
    init?(stringValue: String) {
        guard let i = Int(stringValue) else { return nil }
        self.rawValue = i
    }
    init?(intValue: Int) {
        self.rawValue = intValue
    }
}
