import Foundation

/// The `Decoder`-protocol implementation for `MessagePackDecoder`.
///
/// The decoder walks a `Value` tree (produced by the raw `Decoder`). Each
/// container holds the `Value` it is positioned at and the coding path to
/// that value, so nested containers and errors report the right location.
final class MessagePackDecoderCore: Swift.Decoder {
    let context: MessagePackDecodingContext
    let value: Value
    let codingPath: [CodingKey]

    init(context: MessagePackDecodingContext, value: Value, codingPath: [CodingKey]) {
        self.context = context
        self.value = value
        self.codingPath = codingPath
    }

    var userInfo: [CodingUserInfoKey: Any] { [:] }

    func container<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> {
        guard case .map(let map) = value else {
            throw context.typeMismatch("a map", at: codingPath)
        }
        return KeyedDecodingContainer(
            MessagePackKeyedDecodingContainer<Key>(
                context: context, map: map, codingPath: codingPath
            )
        )
    }

    func unkeyedContainer() throws -> UnkeyedDecodingContainer {
        guard case .array(let elements) = value else {
            throw context.typeMismatch("an array", at: codingPath)
        }
        return MessagePackUnkeyedDecodingContainer(
            context: context, elements: elements, codingPath: codingPath
        )
    }

    func singleValueContainer() throws -> SingleValueDecodingContainer {
        MessagePackSingleValueDecodingContainer(
            context: context, value: value, codingPath: codingPath
        )
    }
}

// MARK: - Keyed container

final class MessagePackKeyedDecodingContainer<Key: CodingKey>: KeyedDecodingContainerProtocol {
    private let context: MessagePackDecodingContext
    private let map: Map
    let codingPath: [CodingKey]

    init(context: MessagePackDecodingContext, map: Map, codingPath: [CodingKey]) {
        self.context = context
        self.map = map
        self.codingPath = codingPath
    }

    var allKeys: [Key] {
        map.entries.compactMap { entry -> Key? in
            switch entry.key {
            case .str(let s):
                return Key(stringValue: s)
            case .int(let i):
                return Key(intValue: Int(i))
            case .uint(let u):
                return Key(intValue: Int(u))
            default:
                return nil
            }
        }
    }


    /// The `Value` for the given key, or `nil` if it is absent.
    private func value(for key: Key) -> Value? {
        map[context.keyValue(for: key)]
    }

    func contains(_ key: Key) -> Bool {
        value(for: key) != nil
    }

    func decodeNil(forKey key: Key) throws -> Bool {
        guard let v = value(for: key) else {
            throw context.valueNotFound(key, expected: "a value", at: codingPath + [key])
        }
        return v == .null
    }

    private func decodeValue<T>(_ type: T.Type, forKey key: Key) throws -> T {
        let path = codingPath + [key]
        guard let v = value(for: key) else {
            throw context.keyNotFound(key, at: path)
        }
        return try decodePrimitive(type, from: v, at: path)
    }

    func decode(_ type: Bool.Type, forKey key: Key) throws -> Bool {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: String.Type, forKey key: Key) throws -> String {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: Double.Type, forKey key: Key) throws -> Double {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: Float.Type, forKey key: Key) throws -> Float {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: Int.Type, forKey key: Key) throws -> Int {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: Int8.Type, forKey key: Key) throws -> Int8 {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: Int16.Type, forKey key: Key) throws -> Int16 {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: Int32.Type, forKey key: Key) throws -> Int32 {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: Int64.Type, forKey key: Key) throws -> Int64 {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: UInt.Type, forKey key: Key) throws -> UInt {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: UInt8.Type, forKey key: Key) throws -> UInt8 {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: UInt16.Type, forKey key: Key) throws -> UInt16 {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: UInt32.Type, forKey key: Key) throws -> UInt32 {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: UInt64.Type, forKey key: Key) throws -> UInt64 {
        try decodeValue(type, forKey: key)
    }

    func decode(_ type: Date.Type, forKey key: Key) throws -> Date {
        let path = codingPath + [key]
        guard let v = value(for: key) else {
            throw context.keyNotFound(key, at: path)
        }
        return try context.date(from: v, at: path)
    }

    func decode(_ type: Data.Type, forKey key: Key) throws -> Data {
        let path = codingPath + [key]
        guard let v = value(for: key) else {
            throw context.keyNotFound(key, at: path)
        }
        guard case .bin(let d) = v else {
            throw context.typeMismatch("binary data", at: path)
        }
        return d
    }

    func decode<T: Decodable>(_ type: T.Type, forKey key: Key) throws -> T {
        let path = codingPath + [key]
        guard let v = value(for: key) else {
            throw context.keyNotFound(key, at: path)
        }
        if type == Date.self {
            return try context.date(from: v, at: path) as! T
        }
        if type == Data.self {
            guard case .bin(let d) = v else {
                throw context.typeMismatch("binary data", at: path)
            }
            return d as! T
        }
        return try T(from: MessagePackDecoderCore(context: context, value: v, codingPath: path))
    }

    func nestedContainer<NestedKey: CodingKey>(
        keyedBy keyType: NestedKey.Type,
        forKey key: Key
    ) throws -> KeyedDecodingContainer<NestedKey> {
        let path = codingPath + [key]
        guard let v = value(for: key), case .map(let nested) = v else {
            throw context.typeMismatch("a map", at: path)
        }
        return KeyedDecodingContainer(
            MessagePackKeyedDecodingContainer<NestedKey>(
                context: context, map: nested, codingPath: path
            )
        )
    }

    func nestedUnkeyedContainer(forKey key: Key) throws -> UnkeyedDecodingContainer {
        let path = codingPath + [key]
        guard let v = value(for: key), case .array(let elements) = v else {
            throw context.typeMismatch("an array", at: path)
        }
        return MessagePackUnkeyedDecodingContainer(
            context: context, elements: elements, codingPath: path
        )
    }

    func superDecoder() throws -> Swift.Decoder {
        MessagePackDecoderCore(context: context, value: .map(map), codingPath: codingPath)
    }

    func superDecoder(forKey key: Key) throws -> Swift.Decoder {
        let path = codingPath + [key]
        guard let v = value(for: key) else {
            throw context.valueNotFound(key, expected: "a value", at: path)
        }
        return MessagePackDecoderCore(context: context, value: v, codingPath: path)
    }
}
