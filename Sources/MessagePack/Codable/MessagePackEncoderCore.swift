import Foundation

/// The `Encoder`-protocol implementation for `MessagePackEncoder`.
///
/// The encoder builds a tree of `EncodeNode`s (reference type). A container
/// holds a node and mutates it in place as values are encoded. A nested
/// value is encoded into a fresh child node via a child
/// `MessagePackEncoderCore`. When `encode` returns, the root node is
/// materialized into a `Value` tree, which the `Encoder` then writes to
/// bytes.
///
/// Building a tree (rather than writing bytes as values complete) is what
/// makes `nestedContainer` work: the parent container hands out a child
/// container and returns before the caller has encoded anything into it, so
/// the child's value only exists once the caller's `encode(to:)` finishes.
/// A reference node lets the parent see the child's completed value at
/// materialization time.
final class MessagePackEncoderCore: Swift.Encoder {
    let context: MessagePackEncodingContext
    let node: EncodeNode

    var codingPath: [CodingKey] { context.codingPath }
    var userInfo: [CodingUserInfoKey: Any] { [:] }

    init(context: MessagePackEncodingContext, node: EncodeNode) {
        self.context = context
        self.node = node
    }

    func container<Key: CodingKey>(keyedBy type: Key.Type) -> KeyedEncodingContainer<Key> {
        KeyedEncodingContainer(MessagePackKeyedContainer<Key>(context: context, node: node))
    }

    func unkeyedContainer() -> UnkeyedEncodingContainer {
        MessagePackUnkeyedContainer(context: context, node: node)
    }

    func singleValueContainer() -> SingleValueEncodingContainer {
        MessagePackSingleValueContainer(context: context, node: node)
    }
}

// MARK: - Keyed container

final class MessagePackKeyedContainer<Key: CodingKey>: KeyedEncodingContainerProtocol {
    private let context: MessagePackEncodingContext
    private let node: EncodeNode

    init(context: MessagePackEncodingContext, node: EncodeNode) {
        self.context = context
        self.node = node
        node.kind = .map
    }

    var codingPath: [CodingKey] { context.codingPath }

    /// Encode a nested value into a fresh child node and return it.
    private func encodeChild<T: Encodable>(_ value: T) throws -> EncodeNode {
        context.codingPath.append(CodingKeyIndex(intValue: context.codingPath.count)!)
        defer { context.codingPath.removeLast() }
        let child = EncodeNode()
        let encoder = MessagePackEncoderCore(context: context, node: child)
        try value.encode(to: encoder)
        return child
    }

    private func insert(_ value: EncodeNode, forKey key: Key) {
        node.mapEntries.append((key: context.keyValue(for: key), value: value))
    }

    /// Insert a value under the fixed "super" key, used by `superEncoder()`.
    private func insertSuper(_ value: EncodeNode) {
        node.mapEntries.append((key: .str("super"), value: value))
    }

    func encodeNil(forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.null), forKey: key)
    }

    func encode(_ value: Bool, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.bool(value)), forKey: key)
    }

    func encode(_ value: String, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.str(value)), forKey: key)
    }

    func encode(_ value: Double, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.float64(value)), forKey: key)
    }

    func encode(_ value: Float, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.float32(value)), forKey: key)
    }

    func encode(_ value: Int, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.int(Int64(value))), forKey: key)
    }

    func encode(_ value: Int8, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.int(Int64(value))), forKey: key)
    }

    func encode(_ value: Int16, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.int(Int64(value))), forKey: key)
    }

    func encode(_ value: Int32, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.int(Int64(value))), forKey: key)
    }

    func encode(_ value: Int64, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.int(value)), forKey: key)
    }

    func encode(_ value: UInt, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.uint(UInt64(value))), forKey: key)
    }

    func encode(_ value: UInt8, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.uint(UInt64(value))), forKey: key)
    }

    func encode(_ value: UInt16, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.uint(UInt64(value))), forKey: key)
    }

    func encode(_ value: UInt32, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.uint(UInt64(value))), forKey: key)
    }

    func encode(_ value: UInt64, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.uint(value)), forKey: key)
    }

    func encode<T: Encodable>(_ value: T, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        if let date = value as? Date {
            insert(EncodeNode(.value(try context.value(for: date))), forKey: key)
            return
        }
        if let data = value as? Data {
            insert(EncodeNode(.bin(data)), forKey: key)
            return
        }
        insert(try encodeChild(value), forKey: key)
    }

    func encode(_ value: Date, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.value(try context.value(for: value))), forKey: key)
    }

    func encode(_ value: Data, forKey key: Key) throws {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        insert(EncodeNode(.bin(value)), forKey: key)
    }

    func nestedContainer<NestedKey: CodingKey>(
        keyedBy keyType: NestedKey.Type,
        forKey key: Key
    ) -> KeyedEncodingContainer<NestedKey> {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        let child = EncodeNode()
        insert(child, forKey: key)
        return KeyedEncodingContainer(
            MessagePackKeyedContainer<NestedKey>(context: context, node: child)
        )
    }

    func nestedUnkeyedContainer(forKey key: Key) -> UnkeyedEncodingContainer {
        context.codingPath.append(key)
        defer { context.codingPath.removeLast() }
        let child = EncodeNode()
        insert(child, forKey: key)
        return MessagePackUnkeyedContainer(context: context, node: child)
    }

    func superEncoder() -> Swift.Encoder {
        let child = EncodeNode()
        insertSuper(child)
        return MessagePackEncoderCore(context: context, node: child)
    }

    func superEncoder(forKey key: Key) -> Swift.Encoder {
        let child = EncodeNode()
        insert(child, forKey: key)
        return MessagePackEncoderCore(context: context, node: child)
    }
}

// MARK: - Unkeyed container

final class MessagePackUnkeyedContainer: UnkeyedEncodingContainer {
    private let context: MessagePackEncodingContext
    private let node: EncodeNode

    init(context: MessagePackEncodingContext, node: EncodeNode) {
        self.context = context
        self.node = node
        node.kind = .array
    }

    var codingPath: [CodingKey] { context.codingPath }
    var count: Int { node.arrayEntries.count }

    private func append(_ value: EncodeNode) {
        node.arrayEntries.append(value)
    }

    private func encodeChild<T: Encodable>(_ value: T) throws -> EncodeNode {
        context.codingPath.append(CodingKeyIndex(intValue: node.arrayEntries.count)!)
        defer { context.codingPath.removeLast() }
        let child = EncodeNode()
        let encoder = MessagePackEncoderCore(context: context, node: child)
        try value.encode(to: encoder)
        return child
    }

    func encodeNil() throws { append(EncodeNode(.null)) }
    func encode(_ value: Bool) throws { append(EncodeNode(.bool(value))) }
    func encode(_ value: String) throws { append(EncodeNode(.str(value))) }
    func encode(_ value: Double) throws { append(EncodeNode(.float64(value))) }
    func encode(_ value: Float) throws { append(EncodeNode(.float32(value))) }
    func encode(_ value: Int) throws { append(EncodeNode(.int(Int64(value)))) }
    func encode(_ value: Int8) throws { append(EncodeNode(.int(Int64(value)))) }
    func encode(_ value: Int16) throws { append(EncodeNode(.int(Int64(value)))) }
    func encode(_ value: Int32) throws { append(EncodeNode(.int(Int64(value)))) }
    func encode(_ value: Int64) throws { append(EncodeNode(.int(value))) }
    func encode(_ value: UInt) throws { append(EncodeNode(.uint(UInt64(value)))) }
    func encode(_ value: UInt8) throws { append(EncodeNode(.uint(UInt64(value)))) }
    func encode(_ value: UInt16) throws { append(EncodeNode(.uint(UInt64(value)))) }
    func encode(_ value: UInt32) throws { append(EncodeNode(.uint(UInt64(value)))) }
    func encode(_ value: UInt64) throws { append(EncodeNode(.uint(value))) }
    func encode(_ value: Date) throws { append(EncodeNode(.value(try context.value(for: value)))) }
    func encode(_ value: Data) throws { append(EncodeNode(.bin(value))) }
    func encode<T: Encodable>(_ value: T) throws {
        if let date = value as? Date {
            append(EncodeNode(.value(try context.value(for: date))))
            return
        }
        if let data = value as? Data {
            append(EncodeNode(.bin(data)))
            return
        }
        append(try encodeChild(value))
    }

    func nestedContainer<NestedKey: CodingKey>(
        keyedBy keyType: NestedKey.Type
    ) -> KeyedEncodingContainer<NestedKey> {
        context.codingPath.append(CodingKeyIndex(intValue: node.arrayEntries.count)!)
        defer { context.codingPath.removeLast() }
        let child = EncodeNode()
        append(child)
        return KeyedEncodingContainer(
            MessagePackKeyedContainer<NestedKey>(context: context, node: child)
        )
    }

    func nestedUnkeyedContainer() -> UnkeyedEncodingContainer {
        context.codingPath.append(CodingKeyIndex(intValue: node.arrayEntries.count)!)
        defer { context.codingPath.removeLast() }
        let child = EncodeNode()
        append(child)
        return MessagePackUnkeyedContainer(context: context, node: child)
    }

    func superEncoder() -> Swift.Encoder {
        let child = EncodeNode()
        append(child)
        return MessagePackEncoderCore(context: context, node: child)
    }
}

// MARK: - Single-value container

final class MessagePackSingleValueContainer: SingleValueEncodingContainer {
    private let context: MessagePackEncodingContext
    private let node: EncodeNode

    init(context: MessagePackEncodingContext, node: EncodeNode) {
        self.context = context
        self.node = node
        node.kind = .leaf
    }

    var codingPath: [CodingKey] { context.codingPath }

    private func encodeChild<T: Encodable>(_ value: T) throws -> EncodeNode {
        let child = EncodeNode()
        let encoder = MessagePackEncoderCore(context: context, node: child)
        try value.encode(to: encoder)
        return child
    }

    func encodeNil() { node.value = .null }
    func encode(_ value: Bool) { node.value = .bool(value) }
    func encode(_ value: String) { node.value = .str(value) }
    func encode(_ value: Double) { node.value = .float64(value) }
    func encode(_ value: Float) { node.value = .float32(value) }
    func encode(_ value: Int) { node.value = .int(Int64(value)) }
    func encode(_ value: Int8) { node.value = .int(Int64(value)) }
    func encode(_ value: Int16) { node.value = .int(Int64(value)) }
    func encode(_ value: Int32) { node.value = .int(Int64(value)) }
    func encode(_ value: Int64) { node.value = .int(value) }
    func encode(_ value: UInt) { node.value = .uint(UInt64(value)) }
    func encode(_ value: UInt8) { node.value = .uint(UInt64(value)) }
    func encode(_ value: UInt16) { node.value = .uint(UInt64(value)) }
    func encode(_ value: UInt32) { node.value = .uint(UInt64(value)) }
    func encode(_ value: UInt64) { node.value = .uint(value) }
    func encode(_ value: Date) throws { node.value = .value(try context.value(for: value)) }
    func encode(_ value: Data) { node.value = .bin(value) }
    func encode<T: Encodable>(_ value: T) throws {
        if let date = value as? Date {
            node.value = .value(try context.value(for: date))
            return
        }
        if let data = value as? Data {
            node.value = .bin(data)
            return
        }
        node.value = try encodeChild(value).value
    }

    func encodedContainer<K: CodingKey>(keyedBy type: K.Type) -> KeyedEncodingContainer<K> {
        let child = EncodeNode()
        node.value = child.value
        return KeyedEncodingContainer(
            MessagePackKeyedContainer<K>(context: context, node: child)
        )
    }

    func encodedUnkeyedContainer() -> UnkeyedEncodingContainer {
        let child = EncodeNode()
        node.value = child.value
        return MessagePackUnkeyedContainer(context: context, node: child)
    }

    func superEncoder() -> Swift.Encoder {
        let child = EncodeNode()
        node.value = child.value
        return MessagePackEncoderCore(context: context, node: child)
    }
}
