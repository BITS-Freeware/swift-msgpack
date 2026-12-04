import Foundation

// MARK: - Unkeyed container

final class MessagePackUnkeyedDecodingContainer: UnkeyedDecodingContainer {
    private let context: MessagePackDecodingContext
    private let elements: [Value]
    let codingPath: [CodingKey]
    private var index = 0

    init(context: MessagePackDecodingContext, elements: [Value], codingPath: [CodingKey]) {
        self.context = context
        self.elements = elements
        self.codingPath = codingPath
    }

    var count: Int? { elements.count }
    var isAtEnd: Bool { index >= elements.count }
    var currentIndex: Int { index }

    private var current: Value {
        precondition(index < elements.count, "index out of range")
        return elements[index]
    }

    private func advance() {
        index += 1
    }

    private func path() -> [CodingKey] {
        codingPath + [CodingKeyIndex(intValue: index)!]
    }

    func decodeNil() throws -> Bool {
        defer { advance() }
        return current == .null
    }

    private func decodeValue<T>(_ type: T.Type) throws -> T {
        let v = current
        defer { advance() }
        return try decodePrimitive(type, from: v, at: path())
    }

    func decode(_ type: Bool.Type) throws -> Bool { try decodeValue(type) }
    func decode(_ type: String.Type) throws -> String { try decodeValue(type) }
    func decode(_ type: Double.Type) throws -> Double { try decodeValue(type) }
    func decode(_ type: Float.Type) throws -> Float { try decodeValue(type) }
    func decode(_ type: Int.Type) throws -> Int { try decodeValue(type) }
    func decode(_ type: Int8.Type) throws -> Int8 { try decodeValue(type) }
    func decode(_ type: Int16.Type) throws -> Int16 { try decodeValue(type) }
    func decode(_ type: Int32.Type) throws -> Int32 { try decodeValue(type) }
    func decode(_ type: Int64.Type) throws -> Int64 { try decodeValue(type) }
    func decode(_ type: UInt.Type) throws -> UInt { try decodeValue(type) }
    func decode(_ type: UInt8.Type) throws -> UInt8 { try decodeValue(type) }
    func decode(_ type: UInt16.Type) throws -> UInt16 { try decodeValue(type) }
    func decode(_ type: UInt32.Type) throws -> UInt32 { try decodeValue(type) }
    func decode(_ type: UInt64.Type) throws -> UInt64 { try decodeValue(type) }

    func decode(_ type: Date.Type) throws -> Date {
        let v = current
        defer { advance() }
        return try context.date(from: v, at: path())
    }

    func decode(_ type: Data.Type) throws -> Data {
        let v = current
        defer { advance() }
        guard case .bin(let d) = v else {
            throw context.typeMismatch("binary data", at: path())
        }
        return d
    }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        let v = current
        defer { advance() }
        if type == Date.self {
            return try context.date(from: v, at: path()) as! T
        }
        if type == Data.self {
            guard case .bin(let d) = v else {
                throw context.typeMismatch("binary data", at: path())
            }
            return d as! T
        }
        return try T(from: MessagePackDecoderCore(context: context, value: v, codingPath: path()))
    }

    func nestedContainer<NestedKey: CodingKey>(
        keyedBy keyType: NestedKey.Type
    ) throws -> KeyedDecodingContainer<NestedKey> {
        let v = current
        defer { advance() }
        guard case .map(let nested) = v else {
            throw context.typeMismatch("a map", at: path())
        }
        return KeyedDecodingContainer(
            MessagePackKeyedDecodingContainer<NestedKey>(
                context: context, map: nested, codingPath: path()
            )
        )
    }

    func nestedUnkeyedContainer() throws -> UnkeyedDecodingContainer {
        let v = current
        defer { advance() }
        guard case .array(let nested) = v else {
            throw context.typeMismatch("an array", at: path())
        }
        return MessagePackUnkeyedDecodingContainer(
            context: context, elements: nested, codingPath: path()
        )
    }

    func superDecoder() throws -> Swift.Decoder {
        let v = current
        defer { advance() }
        return MessagePackDecoderCore(context: context, value: v, codingPath: path())
    }
}

// MARK: - Single-value container

final class MessagePackSingleValueDecodingContainer: SingleValueDecodingContainer {
    private let context: MessagePackDecodingContext
    private let value: Value
    let codingPath: [CodingKey]

    init(context: MessagePackDecodingContext, value: Value, codingPath: [CodingKey]) {
        self.context = context
        self.value = value
        self.codingPath = codingPath
    }


    func decodeNil() -> Bool {
        value == .null
    }

    private func decodeValue<T>(_ type: T.Type) throws -> T {
        try decodePrimitive(type, from: value, at: codingPath)
    }

    func decode(_ type: Bool.Type) throws -> Bool { try decodeValue(type) }
    func decode(_ type: String.Type) throws -> String { try decodeValue(type) }
    func decode(_ type: Double.Type) throws -> Double { try decodeValue(type) }
    func decode(_ type: Float.Type) throws -> Float { try decodeValue(type) }
    func decode(_ type: Int.Type) throws -> Int { try decodeValue(type) }
    func decode(_ type: Int8.Type) throws -> Int8 { try decodeValue(type) }
    func decode(_ type: Int16.Type) throws -> Int16 { try decodeValue(type) }
    func decode(_ type: Int32.Type) throws -> Int32 { try decodeValue(type) }
    func decode(_ type: Int64.Type) throws -> Int64 { try decodeValue(type) }
    func decode(_ type: UInt.Type) throws -> UInt { try decodeValue(type) }
    func decode(_ type: UInt8.Type) throws -> UInt8 { try decodeValue(type) }
    func decode(_ type: UInt16.Type) throws -> UInt16 { try decodeValue(type) }
    func decode(_ type: UInt32.Type) throws -> UInt32 { try decodeValue(type) }
    func decode(_ type: UInt64.Type) throws -> UInt64 { try decodeValue(type) }

    func decode(_ type: Date.Type) throws -> Date {
        try context.date(from: value, at: codingPath)
    }

    func decode(_ type: Data.Type) throws -> Data {
        guard case .bin(let d) = value else {
            throw context.typeMismatch("binary data", at: codingPath)
        }
        return d
    }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        if type == Date.self {
            return try context.date(from: value, at: codingPath) as! T
        }
        if type == Data.self {
            guard case .bin(let d) = value else {
                throw context.typeMismatch("binary data", at: codingPath)
            }
            return d as! T
        }
        return try T(from: MessagePackDecoderCore(context: context, value: value, codingPath: codingPath))
    }

    func nestedContainer<NestedKey: CodingKey>(
        keyedBy keyType: NestedKey.Type
    ) throws -> KeyedDecodingContainer<NestedKey> {
        guard case .map(let nested) = value else {
            throw context.typeMismatch("a map", at: codingPath)
        }
        return KeyedDecodingContainer(
            MessagePackKeyedDecodingContainer<NestedKey>(
                context: context, map: nested, codingPath: codingPath
            )
        )
    }

    func nestedUnkeyedContainer() throws -> UnkeyedDecodingContainer {
        guard case .array(let nested) = value else {
            throw context.typeMismatch("an array", at: codingPath)
        }
        return MessagePackUnkeyedDecodingContainer(
            context: context, elements: nested, codingPath: codingPath
        )
    }

    func superDecoder() throws -> Swift.Decoder {
        MessagePackDecoderCore(context: context, value: value, codingPath: codingPath)
    }
}

// MARK: - Primitive decoding

/// Decode a primitive `Value` into the requested type, throwing
/// `DecodingError.typeMismatch` if the value is not the right type.
func decodePrimitive<T>(_ type: T.Type, from value: Value, at path: [CodingKey]) throws -> T {
    func mismatch() -> DecodingError {
        .typeMismatch(
            T.self,
            .init(codingPath: path, debugDescription: "expected \(String(describing: T.self))")
        )
    }
    switch type {
    case is Bool.Type:
        guard let b = value.asBool else { throw mismatch() }
        return b as! T
    case is String.Type:
        guard let s = value.asString else { throw mismatch() }
        return s as! T
    case is Double.Type:
        switch value {
        case .float64(let d): return d as! T
        case .float32(let f): return Double(f) as! T
        case .int(let i): return Double(i) as! T
        case .uint(let u): return Double(u) as! T
        default: throw mismatch()
        }
    case is Float.Type:
        switch value {
        case .float32(let f): return f as! T
        case .float64(let d): return Float(d) as! T
        case .int(let i): return Float(i) as! T
        case .uint(let u): return Float(u) as! T
        default: throw mismatch()
        }
    case is Int.Type:
        switch value {
        case .int(let i): return Int(i) as! T
        case .uint(let u):
            guard let v = Int(exactly: u) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    case is Int8.Type:
        switch value {
        case .int(let i):
            guard let v = Int8(exactly: i) else { throw mismatch() }
            return v as! T
        case .uint(let u):
            guard let v = Int8(exactly: u) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    case is Int16.Type:
        switch value {
        case .int(let i):
            guard let v = Int16(exactly: i) else { throw mismatch() }
            return v as! T
        case .uint(let u):
            guard let v = Int16(exactly: u) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    case is Int32.Type:
        switch value {
        case .int(let i):
            guard let v = Int32(exactly: i) else { throw mismatch() }
            return v as! T
        case .uint(let u):
            guard let v = Int32(exactly: u) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    case is Int64.Type:
        switch value {
        case .int(let i): return i as! T
        case .uint(let u):
            guard let v = Int64(exactly: u) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    case is UInt.Type:
        switch value {
        case .uint(let u): return UInt(u) as! T
        case .int(let i):
            guard i >= 0, let v = UInt(exactly: i) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    case is UInt8.Type:
        switch value {
        case .uint(let u):
            guard let v = UInt8(exactly: u) else { throw mismatch() }
            return v as! T
        case .int(let i):
            guard i >= 0, let v = UInt8(exactly: i) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    case is UInt16.Type:
        switch value {
        case .uint(let u):
            guard let v = UInt16(exactly: u) else { throw mismatch() }
            return v as! T
        case .int(let i):
            guard i >= 0, let v = UInt16(exactly: i) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    case is UInt32.Type:
        switch value {
        case .uint(let u):
            guard let v = UInt32(exactly: u) else { throw mismatch() }
            return v as! T
        case .int(let i):
            guard i >= 0, let v = UInt32(exactly: i) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    case is UInt64.Type:
        switch value {
        case .uint(let u): return u as! T
        case .int(let i):
            guard i >= 0, let v = UInt64(exactly: i) else { throw mismatch() }
            return v as! T
        default: throw mismatch()
        }
    default:
        throw mismatch()
    }
}
