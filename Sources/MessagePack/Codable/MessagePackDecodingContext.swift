import Foundation

/// Options that control how `MessagePackDecoder` reads values.
public struct DecodingOptions: Equatable, Sendable {
    /// How `Date` values are read.
    public var dateDecodingStrategy: DateDecodingStrategy
    /// How map keys are read.
    public var keyDecodingStrategy: KeyDecodingStrategy

    public init(
        dateDecodingStrategy: DateDecodingStrategy = .timestamp,
        keyDecodingStrategy: KeyDecodingStrategy = .useDefaultKeys
    ) {
        self.dateDecodingStrategy = dateDecodingStrategy
        self.keyDecodingStrategy = keyDecodingStrategy
    }
}

/// How a `Date` is read by `MessagePackDecoder`.
public enum DateDecodingStrategy: Equatable, Sendable {
    /// A MessagePack timestamp extension (type `-1`), the format's native
    /// way to carry a date.
    case timestamp
    /// The seconds since the Unix epoch as a 64-bit integer.
    case seconds
    /// The seconds since the Unix epoch as a 64-bit floating point number.
    case doubleSeconds
    /// The seconds since the Unix epoch as a 32-bit floating point number.
    case floatSeconds
}

/// How map keys are read by `MessagePackDecoder`.
public enum KeyDecodingStrategy: Equatable, Sendable {
    /// Use the key's string value as-is.
    case useDefaultKeys
    /// Convert the key's string value to snake case before looking it up.
    case convertToSnakeCase
    /// Look up a key that has an integer value as an integer key; otherwise
    /// use the key's string value.
    case integerKeys
}

/// The shared decoding state for one `MessagePackDecoder.decode` call.
///
/// The decoder walks a `Value` tree (produced by the raw `Decoder`). The
/// context carries the options and turns a `Value` into a `Date` or a map
/// key under the configured strategy. Each container carries its own coding
/// path; the context's helpers take the path as a parameter so errors report
/// the right location.
final class MessagePackDecodingContext: @unchecked Sendable {
    let options: DecodingOptions

    init(options: DecodingOptions) {
        self.options = options
    }

    /// The `Date` for a `Value` under the configured strategy.
    ///
    /// - Throws: `DecodingError.typeMismatch` if the value is not the type
    ///   the strategy expects.
    func date(from value: Value, at path: [CodingKey]) throws -> Date {
        switch options.dateDecodingStrategy {
        case .timestamp:
            guard let ts = value.asTimestamp else {
                throw typeMismatch("a timestamp extension", at: path)
            }
            return ts.date
        case .seconds:
            guard let i = value.asInt else {
                throw typeMismatch("an integer", at: path)
            }
            return Date(timeIntervalSince1970: TimeInterval(i))
        case .doubleSeconds:
            guard let d = value.asFloat64 else {
                throw typeMismatch("a 64-bit float", at: path)
            }
            return Date(timeIntervalSince1970: d)
        case .floatSeconds:
            guard let f = value.asFloat32 else {
                throw typeMismatch("a 32-bit float", at: path)
            }
            return Date(timeIntervalSince1970: TimeInterval(f))
        }
    }

    /// The `Value` for a map key under the configured strategy.
    func keyValue(for key: CodingKey) -> Value {
        switch options.keyDecodingStrategy {
        case .useDefaultKeys:
            return .str(key.stringValue)
        case .convertToSnakeCase:
            return .str(key.stringValue.snakeCased)
        case .integerKeys:
            if let i = key.intValue {
                return .int(Int64(i))
            }
            return .str(key.stringValue)
        }
    }

    // MARK: - Errors

    /// A `DecodingError.typeMismatch` carrying the given coding path.
    func typeMismatch(_ expected: String, at path: [CodingKey]) -> DecodingError {
        .typeMismatch(
            Any.self,
            .init(codingPath: path, debugDescription: "expected \(expected)")
        )
    }

    /// A `DecodingError.valueNotFound` carrying the given coding path.
    func valueNotFound(_ key: CodingKey, expected: String, at path: [CodingKey]) -> DecodingError {
        .valueNotFound(
            Any.self,
            .init(
                codingPath: path,
                debugDescription: "missing key '\(key.stringValue)' (\(expected))"
            )
        )
    }

    /// A `DecodingError.keyNotFound` carrying the given coding path.
    func keyNotFound(_ key: CodingKey, at path: [CodingKey]) -> DecodingError {
        .keyNotFound(
            key,
            .init(
                codingPath: path,
                debugDescription: "missing key '\(key.stringValue)'"
            )
        )
    }

    /// A `DecodingError.dataCorrupted` carrying the given coding path.
    func dataCorrupted(_ description: String, at path: [CodingKey]) -> DecodingError {
        .dataCorrupted(.init(codingPath: path, debugDescription: description))
    }
}
