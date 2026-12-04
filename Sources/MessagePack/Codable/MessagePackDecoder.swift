import Foundation

/// Decodes MessagePack bytes into `Decodable` values.
///
/// `MessagePackDecoder` is the `Codable`-level decoder. It reads the bytes
/// into a `Value` tree and walks that tree to produce the requested type.
///
///     let decoder = MessagePackDecoder()
///     let person = try decoder.decode(Person.self, from: bytes)
///
/// The decoder's options control how `Date` and map keys are read. By
/// default, a `Date` is read from a MessagePack timestamp extension and map
/// keys are read as their string values.
public struct MessagePackDecoder: Sendable {
    private let options: DecodingOptions

    /// Create a decoder with the given options.
    public init(options: DecodingOptions = DecodingOptions()) {
        self.options = options
    }

    /// Decode a value from MessagePack bytes.
    ///
    /// - Throws: `MessagePackError` if the bytes are not valid MessagePack
    ///   (truncated, malformed, or beyond the configured limits), or a
    ///   `DecodingError` if the value is not the requested type or a key is
    ///   missing.
    public func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        var reader = Decoder(data)
        let tree = try reader.decode()
        let context = MessagePackDecodingContext(options: options)
        let core = MessagePackDecoderCore(context: context, value: tree, codingPath: [])
        return try T(from: core)
    }
}
