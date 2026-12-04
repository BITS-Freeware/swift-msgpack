import Foundation

/// A handler for one application extension type.
///
/// A handler decodes the payload of an extension value into a Swift value of
/// type `T`, and encodes a Swift value back into a payload.
public struct ExtensionHandler<T: Sendable>: Sendable {
    /// Decode a payload into a value.
    public let decode: @Sendable (Data) throws -> T
    /// Encode a value into a payload.
    public let encode: @Sendable (T) throws -> Data

    /// Create a handler for an extension type.
    public init(
        decode: @escaping @Sendable (Data) throws -> T,
        encode: @escaping @Sendable (T) throws -> Data
    ) {
        self.decode = decode
        self.encode = encode
    }
}

/// A registry that maps application extension types to handlers.
///
/// The registry is consulted when decoding: an extension value whose type has
/// a registered handler is decoded into the handler's value type instead of
/// the raw `.ext` form. It is also used to encode a Swift value as an
/// extension of a registered type.
///
/// The registry is a value type; copy it to share it between decoders.
public struct ExtensionRegistry: Sendable {
    /// The extension type the timestamp extension uses.
    public static let timestampType: Int8 = messagePackTimestampExtType

    private var handlers: [Int8: any Sendable] = [:]

    /// Create an empty registry.
    public init() {}

    /// Register a handler for an extension type.
    ///
    /// Registering a type that is already registered replaces the previous
    /// handler. The built-in timestamp type may be re-registered, but only
    /// with a `Date` handler.
    @discardableResult
    public mutating func register<T: Sendable>(
        _ type: Int8,
        handler: ExtensionHandler<T>
    ) -> Self {
        handlers[type] = handler
        return self
    }

    /// Whether a handler is registered for the given extension type.
    public func contains(_ type: Int8) -> Bool {
        handlers[type] != nil
    }

    /// Decode the payload of an extension value with the handler registered
    /// for `type`, or `nil` if no handler is registered.
    public func decode<T: Sendable>(
        _ type: Int8,
        payload: Data
    ) throws -> T? {
        guard let handler = handlers[type] as? ExtensionHandler<T> else {
            return nil
        }
        return try handler.decode(payload)
    }

    /// Encode a value as an extension of the given type, or `nil` if no
    /// handler of that type is registered.
    public func encode<T: Sendable>(
        _ type: Int8,
        value: T
    ) throws -> Data? {
        guard let handler = handlers[type] as? ExtensionHandler<T> else {
            return nil
        }
        return try handler.encode(value)
    }
}

// MARK: - Timestamps

extension ExtensionRegistry {
    /// A registry with the built-in timestamp handler installed.
    ///
    /// With this registry, decoding an extension of type `-1` yields a
    /// `Date`, and encoding a `Date` as an extension of type `-1` writes the
    /// smallest timestamp form that fits.
    public static var withTimestamps: ExtensionRegistry {
        var r = ExtensionRegistry()
        r.register(Self.timestampType, handler: ExtensionRegistry.timestamp)
        return r
    }

    /// The built-in handler for the timestamp extension.
    public static var timestamp: ExtensionHandler<Date> {
        ExtensionHandler(
            decode: { payload in
                guard let ts = Timestamp(payload: payload) else {
                    throw MessagePackError.cannotRepresent(
                        "timestamp payload out of range")
                }
                return ts.date
            },
            encode: { date in
                try Timestamp(date).encode()
            }
        )
    }
}
