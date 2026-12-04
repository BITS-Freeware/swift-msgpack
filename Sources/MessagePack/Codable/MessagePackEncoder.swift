import Foundation

/// Encodes `Encodable` values to MessagePack bytes.
///
/// `MessagePackEncoder` is the `Codable`-level encoder. It builds a tree of
/// values and writes it to bytes with the smallest format that can represent
/// each value.
///
///     let encoder = MessagePackEncoder()
///     let bytes = try encoder.encode(person)
///
/// The encoder's options control how `Date` and map keys are written. By
/// default, a `Date` is written as a MessagePack timestamp extension and map
/// keys are written as their string values.
public struct MessagePackEncoder: Sendable {
    private let options: EncodingOptions

    /// Create an encoder with the given options.
    public init(options: EncodingOptions = EncodingOptions()) {
        self.options = options
    }

    /// Encode a value and return the MessagePack bytes.
    ///
    /// - Throws: `MessagePackError.cannotRepresent` if a value cannot be
    ///   represented in the MessagePack format (for example, a `Date`
    ///   outside the range the timestamp extension can carry), or a
    ///   `DecodingError` if the value's `Encodable` conformance fails.
    public func encode<T: Encodable>(_ value: T) throws -> Data {
        let context = MessagePackEncodingContext(options: options)
        let root = EncodeNode()
        let core = MessagePackEncoderCore(context: context, node: root)
        try value.encode(to: core)
        let tree = try root.materialize()
        var writer = Encoder()
        return try writer.encode(tree)
    }
}
