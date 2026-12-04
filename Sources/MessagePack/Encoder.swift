import Foundation

/// Encodes `Value`s to MessagePack bytes.
///
/// The encoder always writes the smallest format that can represent a value:
/// fixint before int8/uint8, fixstr before str8, fixarray before array16, and
/// so on.
public struct Encoder: Sendable {
    private var bytes: [UInt8] = []

    public init() {}

    /// Encode a single value and return the resulting bytes.
    public mutating func encode(_ value: Value) throws -> Data {
        bytes.removeAll(keepingCapacity: true)
        try write(value)
        return Data(bytes)
    }

    /// Append the encoding of a value to the current output.
    public mutating func append(_ value: Value) throws {
        try write(value)
    }

    /// The bytes encoded so far.
    public var output: Data { Data(bytes) }

    /// Return the bytes encoded so far and reset the output.
    ///
    /// This is O(n) in the number of bytes currently pending, not in the
    /// total number of bytes encoded over the encoder's lifetime. A
    /// streaming encoder uses it to move each value's bytes out as they are
    /// produced, so the encoder's buffer stays bounded by the largest single
    /// value.
    public mutating func drain() -> [UInt8] {
        defer { bytes.removeAll(keepingCapacity: true) }
        return bytes
    }

    /// Encode a value as an extension of the given type, using the given
    /// registry.
    ///
    /// The handler registered for `type` produces the payload; the result is
    /// written as an extension of `type`.
    ///
    /// - Throws: `MessagePackError.unknownExtType` if no handler for `type`
    ///   is registered in `registry`.
    public mutating func encodeExtension<T: Sendable>(
        _ type: Int8,
        value: T,
        registry: ExtensionRegistry
    ) throws {
        guard let payload = try registry.encode(type, value: value) else {
            throw MessagePackError.unknownExtType(type)
        }
        try write(.ext(type, payload))
    }

    // MARK: - Core

    private mutating func write(_ value: Value) throws {
        switch value {
        case .null:
            bytes.append(0xc0)
        case .bool(let b):
            bytes.append(b ? 0xc3 : 0xc2)
        case .int(let v):
            writeInt(v)
        case .uint(let v):
            writeUInt(v)
        case .float32(let v):
            bytes.append(0xca)
            writeUInt32(v.bitPattern)
        case .float64(let v):
            bytes.append(0xcb)
            writeUInt64(v.bitPattern)
        case .str(let s):
            let data = Array(s.utf8)
            writeStrHeader(data.count)
            bytes.append(contentsOf: data)
        case .bin(let d):
            let arr = [UInt8](d)
            writeBinHeader(arr.count)
            bytes.append(contentsOf: arr)
        case .array(let items):
            writeArrayHeader(items.count)
            for item in items {
                try write(item)
            }
        case .map(let map):
            writeMapHeader(map.count)
            for entry in map.entries {
                try write(entry.key)
                try write(entry.value)
            }
        case .ext(let type, let data):
            let arr = [UInt8](data)
            writeExtHeader(arr.count)
            bytes.append(UInt8(bitPattern: type))
            bytes.append(contentsOf: arr)
        }
    }

    // MARK: - Integer formats

    private mutating func writeInt(_ v: Int64) {
        if v >= 0 {
            let u = UInt64(v)
            if v < 128 {
                bytes.append(UInt8(v))
            } else if u <= 0xff {
                bytes.append(0xcc); bytes.append(UInt8(u))
            } else if u <= 0xffff {
                bytes.append(0xcd); writeUInt16(UInt16(u))
            } else if u <= 0xffff_ffff {
                bytes.append(0xce); writeUInt32(UInt32(u))
            } else {
                bytes.append(0xd3); writeUInt64(UInt64(bitPattern: v))
            }
        } else {
            if v >= -32 {
                bytes.append(UInt8(bitPattern: Int8(v)))
            } else if v >= -128 {
                bytes.append(0xd0); bytes.append(UInt8(bitPattern: Int8(v)))
            } else if v >= -32768 {
                bytes.append(0xd1); writeUInt16(UInt16(bitPattern: Int16(v)))
            } else if v >= -2_147_483_648 {
                bytes.append(0xd2); writeUInt32(UInt32(bitPattern: Int32(v)))
            } else {
                bytes.append(0xd3); writeUInt64(UInt64(bitPattern: v))
            }
        }
    }

    private mutating func writeUInt(_ v: UInt64) {
        if v < 128 {
            bytes.append(UInt8(v))
        } else if v <= 0xff {
            bytes.append(0xcc); bytes.append(UInt8(v))
        } else if v <= 0xffff {
            bytes.append(0xcd); writeUInt16(UInt16(v))
        } else if v <= 0xffff_ffff {
            bytes.append(0xce); writeUInt32(UInt32(v))
        } else {
            bytes.append(0xcf); writeUInt64(v)
        }
    }

    // MARK: - Headers

    private mutating func writeStrHeader(_ length: Int) {
        if length < 32 {
            bytes.append(0xa0 | UInt8(length))
        } else if length <= 0xff {
            bytes.append(0xd9); bytes.append(UInt8(length))
        } else if length <= 0xffff {
            bytes.append(0xda); writeUInt16(UInt16(length))
        } else {
            bytes.append(0xdb); writeUInt32(UInt32(length))
        }
    }

    private mutating func writeBinHeader(_ length: Int) {
        if length <= 0xff {
            bytes.append(0xc4); bytes.append(UInt8(length))
        } else if length <= 0xffff {
            bytes.append(0xc5); writeUInt16(UInt16(length))
        } else {
            bytes.append(0xc6); writeUInt32(UInt32(length))
        }
    }

    private mutating func writeArrayHeader(_ length: Int) {
        if length < 16 {
            bytes.append(0x90 | UInt8(length))
        } else if length <= 0xffff {
            bytes.append(0xdc); writeUInt16(UInt16(length))
        } else {
            bytes.append(0xdd); writeUInt32(UInt32(length))
        }
    }

    private mutating func writeMapHeader(_ length: Int) {
        if length < 16 {
            bytes.append(0x80 | UInt8(length))
        } else if length <= 0xffff {
            bytes.append(0xde); writeUInt16(UInt16(length))
        } else {
            bytes.append(0xdf); writeUInt32(UInt32(length))
        }
    }

    private mutating func writeExtHeader(_ length: Int) {
        switch length {
        case 1: bytes.append(0xd4)
        case 2: bytes.append(0xd5)
        case 4: bytes.append(0xd6)
        case 8: bytes.append(0xd7)
        case 16: bytes.append(0xd8)
        default:
            if length <= 0xff {
                bytes.append(0xc7); bytes.append(UInt8(length))
            } else if length <= 0xffff {
                bytes.append(0xc8); writeUInt16(UInt16(length))
            } else {
                bytes.append(0xc9); writeUInt32(UInt32(length))
            }
        }
    }

    // MARK: - Big-endian primitives

    private mutating func writeUInt16(_ v: UInt16) {
        bytes.append(UInt8(v >> 8))
        bytes.append(UInt8(v & 0xff))
    }

    private mutating func writeUInt32(_ v: UInt32) {
        bytes.append(UInt8(v >> 24))
        bytes.append(UInt8((v >> 16) & 0xff))
        bytes.append(UInt8((v >> 8) & 0xff))
        bytes.append(UInt8(v & 0xff))
    }

    private mutating func writeUInt64(_ v: UInt64) {
        bytes.append(UInt8(v >> 56))
        bytes.append(UInt8((v >> 48) & 0xff))
        bytes.append(UInt8((v >> 40) & 0xff))
        bytes.append(UInt8((v >> 32) & 0xff))
        bytes.append(UInt8((v >> 24) & 0xff))
        bytes.append(UInt8((v >> 16) & 0xff))
        bytes.append(UInt8((v >> 8) & 0xff))
        bytes.append(UInt8(v & 0xff))
    }
}
