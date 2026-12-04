import Foundation

/// Decodes MessagePack values from a byte buffer.
///
/// The decoder enforces `Limits` and never allocates from a length it has not
/// checked against the bytes that remain. Every error carries the byte offset
/// where the problem was found.
///
/// This is a buffered decoder: it holds the whole input in memory. For input
/// that arrives in chunks, use `StreamingDecoder`.
public struct Decoder: Sendable {
    private let core: DecoderCore

    /// Create a decoder over the given bytes with the given limits.
    public init(_ data: Data, limits: Limits = .default) {
        self.core = DecoderCore([UInt8](data), limits: limits)
    }

    /// Create a decoder over the given bytes with the given limits.
    public init(_ data: [UInt8], limits: Limits = .default) {
        self.core = DecoderCore(data, limits: limits)
    }

    /// Create a decoder over the given bytes with the given limits and an
    /// extension registry.
    ///
    /// With a registry, an extension value whose type has a registered
    /// handler is decoded into the handler's value type: a timestamp
    /// extension becomes a `Date`, and so on. Unregistered types decode to
    /// the raw `.ext` form as usual.
    public init(
        _ data: Data,
        limits: Limits = .default,
        registry: ExtensionRegistry
    ) {
        self.core = DecoderCore([UInt8](data), limits: limits, registry: registry)
    }

    /// Create a decoder over the given bytes with the given limits and an
    /// extension registry.
    public init(
        _ data: [UInt8],
        limits: Limits = .default,
        registry: ExtensionRegistry
    ) {
        self.core = DecoderCore(data, limits: limits, registry: registry)
    }

    /// The number of bytes consumed so far.
    public var consumed: Int { core.consumed }

    /// Whether the decoder has reached the end of the input.
    public var isAtEnd: Bool { core.isAtEnd }

    /// Decode a single value from the start of the input.
    public mutating func decode() throws -> Value {
        try core.decode()
    }

    /// Decode the next value from the current position.
    public mutating func decodeNext() throws -> Value {
        try core.decodeNext()
    }

    /// Decode the next value as an extension of the given type.
    ///
    /// The next value must be an extension whose type is `type` and for
    /// which this decoder's registry has a handler; the handler's decoded
    /// value is returned.
    ///
    /// - Throws: `MessagePackError.unknownExtType` if the value is not an
    ///   extension of `type`, or if no handler for `type` is registered.
    public mutating func decodeExtension<T: Sendable>(_ type: Int8) throws -> T {
        try core.decodeExtension(type)
    }
}
