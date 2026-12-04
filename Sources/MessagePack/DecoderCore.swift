import Foundation

/// The shared decode engine.
///
/// `DecoderCore` reads values from a growable byte buffer and enforces
/// `Limits`. It is the single implementation of the decode rules; the
/// buffered `Decoder` wraps it over a fixed buffer, and `StreamingDecoder`
/// wraps it over a buffer that grows as chunks are fed.
///
/// The engine never allocates from a length it has not checked against the
/// bytes that remain, and it enforces the limits before recursing or
/// allocating. Every error carries the byte offset where the problem was
/// found.
public final class DecoderCore: @unchecked Sendable {
    private var data: [UInt8]
    private var pos: Int
    private let limits: Limits
    private let registry: ExtensionRegistry?

    /// Create a core over the given bytes with the given limits.
    public init(_ data: [UInt8], limits: Limits = .default) {
        self.data = data
        self.pos = 0
        self.limits = limits
        self.registry = nil
    }

    /// Create a core over the given bytes with the given limits and an
    /// extension registry.
    public init(
        _ data: [UInt8],
        limits: Limits = .default,
        registry: ExtensionRegistry
    ) {
        self.data = data
        self.pos = 0
        self.limits = limits
        self.registry = registry
    }

    /// The number of bytes consumed so far.
    public var consumed: Int { pos }

    /// Whether the core has reached the end of the buffer.
    public var isAtEnd: Bool { pos >= data.count }

    /// Append bytes to the end of the buffer.
    ///
    /// Used by `StreamingDecoder` to grow the buffer as chunks are fed.
    public func append(_ bytes: [UInt8]) {
        data.append(contentsOf: bytes)
    }

    /// Restore the read position to a previously saved offset.
    ///
    /// A decode that fails partway through a value (because the value is not
    /// yet complete) leaves the position advanced past the value's header.
    /// A streaming decoder calls this to retry the whole value from its start
    /// once more data has been fed.
    public func rewind(to offset: Int) {
        pos = offset
    }

    /// Decode a single value from the start of the buffer.
    ///
    /// Enforces `maxInputSize` against the whole buffer, so a buffered
    /// decode rejects input larger than the limit before doing any work.
    public func decode() throws -> Value {
        guard pos < data.count else {
            throw MessagePackError.truncated(offset: pos)
        }
        if data.count > limits.maxInputSize {
            throw MessagePackError.inputTooLarge(offset: 0)
        }
        return try decodeValue(depth: 0)
    }

    /// Decode the next value from the current position.
    ///
    /// Does not re-check `maxInputSize`; the caller (a streaming decoder)
    /// enforces the input-size limit as bytes are fed.
    public func decodeNext() throws -> Value {
        guard pos < data.count else {
            throw MessagePackError.truncated(offset: pos)
        }
        return try decodeValue(depth: 0)
    }

    /// Decode the next value as an extension of the given type.
    ///
    /// The next value must be an extension whose type is `type` and for
    /// which this core's registry has a handler; the handler's decoded
    /// value is returned.
    ///
    /// - Throws: `MessagePackError.unknownExtType` if the value is not an
    ///   extension of `type`, or if no handler for `type` is registered.
    public func decodeExtension<T: Sendable>(_ type: Int8) throws -> T {
        let v = try decodeNext()
        guard case .ext(let t, let data) = v, t == type else {
            throw MessagePackError.unknownExtType(type)
        }
        guard let registry,
              let result: T = try registry.decode(type, payload: data) else {
            throw MessagePackError.unknownExtType(type)
        }
        return result
    }

    // MARK: - Core

    private func decodeValue(depth: Int) throws -> Value {
        let b = try peek()
        switch b {
        case 0xc0:
            advance(1)
            return .null
        case 0xc2:
            advance(1)
            return .bool(false)
        case 0xc3:
            advance(1)
            return .bool(true)
        case 0xc1:
            throw MessagePackError.reservedByte(offset: pos)

        // Positive fixint.
        case 0x00...0x7f:
            advance(1)
            return .int(Int64(b))
        // Negative fixint.
        case 0xe0...0xff:
            advance(1)
            return .int(Int64(Int8(bitPattern: b)))

        // Unsigned integers.
        case 0xcc: advance(1); return .uint(try readUInt(1))
        case 0xcd: advance(1); return .uint(try readUInt(2))
        case 0xce: advance(1); return .uint(try readUInt(4))
        case 0xcf: advance(1); return .uint(try readUInt(8))
        // Signed integers.
        case 0xd0: advance(1); return .int(try readInt(1))
        case 0xd1: advance(1); return .int(try readInt(2))
        case 0xd2: advance(1); return .int(try readInt(4))
        case 0xd3: advance(1); return .int(try readInt(8))
        // Floats.
        case 0xca: advance(1); return .float32(try readFloat32())
        case 0xcb: advance(1); return .float64(try readFloat64())

        // fixstr.
        case 0xa0...0xbf:
            advance(1); return try readString(Int(b & 0x1f))
        case 0xd9: advance(1); return try readString(Int(try readUInt(1)))
        case 0xda: advance(1); return try readString(Int(try readUInt(2)))
        case 0xdb: advance(1); return try readString(Int(try readUInt(4)))

        // Bin.
        case 0xc4: advance(1); return try readBin(Int(try readUInt(1)))
        case 0xc5: advance(1); return try readBin(Int(try readUInt(2)))
        case 0xc6: advance(1); return try readBin(Int(try readUInt(4)))

        // fixarray.
        case 0x90...0x9f:
            advance(1); return try readArray(Int(b & 0x0f), depth: depth)
        case 0xdc: advance(1); return try readArray(Int(try readUInt(2)), depth: depth)
        case 0xdd: advance(1); return try readArray(Int(try readUInt(4)), depth: depth)

        // fixmap.
        case 0x80...0x8f:
            advance(1); return try readMap(Int(b & 0x0f), depth: depth)
        case 0xde: advance(1); return try readMap(Int(try readUInt(2)), depth: depth)
        case 0xdf: advance(1); return try readMap(Int(try readUInt(4)), depth: depth)

        // fixext. The marker byte encodes the length; advance past it before
        // reading the type byte.
        case 0xd4: advance(1); return try readExt(1)
        case 0xd5: advance(1); return try readExt(2)
        case 0xd6: advance(1); return try readExt(4)
        case 0xd7: advance(1); return try readExt(8)
        case 0xd8: advance(1); return try readExt(16)
        // ext.
        case 0xc7: advance(1); return try readExt(Int(try readUInt(1)))
        case 0xc8: advance(1); return try readExt(Int(try readUInt(2)))
        case 0xc9: advance(1); return try readExt(Int(try readUInt(4)))

        default:
            // Unreachable: every byte is covered above.
            throw MessagePackError.truncated(offset: pos)
        }
    }

    // MARK: - Primitives

    private func peek() throws -> UInt8 {
        guard pos < data.count else {
            throw MessagePackError.truncated(offset: pos)
        }
        return data[pos]
    }

    private func advance(_ n: Int) {
        pos += n
    }

    /// Read exactly `n` bytes as a big-endian unsigned integer.
    private func readUInt(_ n: Int) throws -> UInt64 {
        guard pos + n <= data.count else {
            throw MessagePackError.truncated(offset: pos)
        }
        var v: UInt64 = 0
        for i in 0..<n {
            v = (v << 8) | UInt64(data[pos + i])
        }
        advance(n)
        return v
    }

    /// Read exactly `n` bytes as a big-endian signed integer.
    private func readInt(_ n: Int) throws -> Int64 {
        let u = try readUInt(n)
        guard n < 8 else {
            return Int64(bitPattern: u)
        }
        let bits = n * 8
        let signMask = UInt64(1) << (bits - 1)
        if u & signMask != 0 {
            // Negative: the n-byte value is two's-complement.
            return Int64(u) - (Int64(1) << bits)
        }
        return Int64(u)
    }

    private func readFloat32() throws -> Float32 {
        let bits = try readUInt(4)
        return Float32(bitPattern: UInt32(truncatingIfNeeded: bits))
    }

    private func readFloat64() throws -> Double {
        let bits = try readUInt(8)
        return Double(bitPattern: bits)
    }

    // MARK: - Collections

    private func readString(_ length: Int) throws -> Value {
        guard length >= 0, length <= limits.maxCollectionLength else {
            throw MessagePackError.collectionTooLong(offset: pos)
        }
        guard pos + length <= data.count else {
            throw MessagePackError.truncated(offset: pos)
        }
        let bytes = Array(data[pos..<pos + length])
        advance(length)
        guard let s = String(bytes: bytes, encoding: .utf8) else {
            throw MessagePackError.invalidUTF8(offset: pos - length)
        }
        return .str(s)
    }

    private func readBin(_ length: Int) throws -> Value {
        guard length >= 0, length <= limits.maxCollectionLength else {
            throw MessagePackError.collectionTooLong(offset: pos)
        }
        guard pos + length <= data.count else {
            throw MessagePackError.truncated(offset: pos)
        }
        let bytes = Array(data[pos..<pos + length])
        advance(length)
        return .bin(Data(bytes))
    }

    private func readArray(_ length: Int, depth: Int) throws -> Value {
        guard depth + 1 <= limits.maxNestingDepth else {
            throw MessagePackError.nestingTooDeep(offset: pos)
        }
        guard length >= 0, length <= limits.maxCollectionLength else {
            throw MessagePackError.collectionTooLong(offset: pos)
        }
        var result = [Value]()
        result.reserveCapacity(length)
        for _ in 0..<length {
            result.append(try decodeValue(depth: depth + 1))
        }
        return .array(result)
    }

    private func readMap(_ length: Int, depth: Int) throws -> Value {
        guard depth + 1 <= limits.maxNestingDepth else {
            throw MessagePackError.nestingTooDeep(offset: pos)
        }
        guard length >= 0, length <= limits.maxCollectionLength else {
            throw MessagePackError.collectionTooLong(offset: pos)
        }
        var map = Map()
        for _ in 0..<length {
            let key = try decodeValue(depth: depth + 1)
            let value = try decodeValue(depth: depth + 1)
            map.insert(key: key, value: value)
        }
        return .map(map)
    }

    private func readExt(_ length: Int) throws -> Value {
        guard length >= 0, length <= limits.maxCollectionLength else {
            throw MessagePackError.collectionTooLong(offset: pos)
        }
        let type = try readInt(1)
        guard pos + length <= data.count else {
            throw MessagePackError.truncated(offset: pos)
        }
        let bytes = Array(data[pos..<pos + length])
        advance(length)
        return .ext(Int8(truncatingIfNeeded: type), Data(bytes))
    }
}
