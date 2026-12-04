import Foundation

/// Encodes MessagePack values one at a time, draining each value's bytes as
/// they are produced.
///
/// Unlike the buffered `Encoder`, which accumulates every value in one
/// growing buffer, a `StreamingEncoder` moves each value's bytes out the
/// moment it is encoded. The internal buffer is therefore bounded by the
/// largest single value, not by the total number of values, so encoding a
/// long stream of values does not grow without bound.
///
/// Each call to `encode(_:)` returns the complete encoding of that one
/// value. A value is self-contained, so its bytes are always returned
/// whole; the bound is on the encoder's working buffer, not on the returned
/// chunks.
public final class StreamingEncoder: @unchecked Sendable {
    private var encoder: Encoder
    private let registry: ExtensionRegistry?

    /// Create a streaming encoder.
    public init() {
        self.encoder = Encoder()
        self.registry = nil
    }

    /// Create a streaming encoder with an extension registry.
    public init(registry: ExtensionRegistry) {
        self.encoder = Encoder()
        self.registry = registry
    }

    /// Encode a value and return its bytes.
    ///
    /// The value's bytes are drained from the encoder's buffer, so the
    /// buffer does not grow across calls.
    public func encode(_ value: Value) throws -> [UInt8] {
        try encoder.append(value)
        return encoder.drain()
    }

    /// Encode a value as an extension of the given type and return its
    /// bytes.
    ///
    /// - Throws: `MessagePackError.unknownExtType` if no handler for
    ///   `type` is registered in this encoder's registry.
    public func encodeExtension<T: Sendable>(
        _ type: Int8,
        value: T
    ) throws -> [UInt8] {
        guard let registry else {
            throw MessagePackError.unknownExtType(type)
        }
        try encoder.encodeExtension(type, value: value, registry: registry)
        return encoder.drain()
    }
}
