import Foundation

/// Options that control how `MessagePackEncoder` writes values.
public struct EncodingOptions: Equatable, Sendable {
    /// How `Date` values are encoded.
    public var dateEncodingStrategy: DateEncodingStrategy
    /// How map keys are encoded.
    public var keyEncodingStrategy: KeyEncodingStrategy

    public init(
        dateEncodingStrategy: DateEncodingStrategy = .timestamp,
        keyEncodingStrategy: KeyEncodingStrategy = .useDefaultKeys
    ) {
        self.dateEncodingStrategy = dateEncodingStrategy
        self.keyEncodingStrategy = keyEncodingStrategy
    }
}

/// How a `Date` is written by `MessagePackEncoder`.
public enum DateEncodingStrategy: Equatable, Sendable {
    /// The MessagePack timestamp extension (type `-1`), the format's native
    /// way to carry a date.
    case timestamp
    /// The seconds since the Unix epoch as a 64-bit integer.
    case seconds
    /// The seconds since the Unix epoch as a 64-bit floating point number.
    case doubleSeconds
    /// The seconds since the Unix epoch as a 32-bit floating point number.
    case floatSeconds
}

/// How map keys are written by `MessagePackEncoder`.
public enum KeyEncodingStrategy: Equatable, Sendable {
    /// Use the key's string value as-is.
    case useDefaultKeys
    /// Convert the key's string value to snake case.
    case convertToSnakeCase
    /// Encode a key that has an integer value as an integer key (compact);
    /// otherwise use the key's string value.
    case integerKeys
}

/// The shared encoding state for one `MessagePackEncoder.encode` call.
///
/// The encoder builds a tree of `EncodeNode`s (see
/// `MessagePackEncoderCore`). The context carries the coding path and the
/// options, and turns a `Date` or a `CodingKey` into the `Value` the
/// configured strategy calls for.
final class MessagePackEncodingContext: @unchecked Sendable {
    var codingPath: [CodingKey] = []
    let options: EncodingOptions

    init(options: EncodingOptions) {
        self.options = options
    }

    /// The `Value` for a `Date` under the configured strategy.
    func value(for date: Date) throws -> Value {
        switch options.dateEncodingStrategy {
        case .timestamp:
            return try Value.timestamp(Timestamp(date))
        case .seconds:
            return .int(Int64(date.timeIntervalSince1970.rounded()))
        case .doubleSeconds:
            return .float64(date.timeIntervalSince1970)
        case .floatSeconds:
            return .float32(Float32(date.timeIntervalSince1970))
        }
    }

    /// The `Value` for a map key under the configured strategy.
    func keyValue(for key: CodingKey) -> Value {
        switch options.keyEncodingStrategy {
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
}

// MARK: - Snake case

extension String {
    /// The snake-case form of this string.
    ///
    /// Splits on camelCase boundaries and inserts underscores, then
    /// lowercases. `fooBarBaz` becomes `foo_bar_baz`, and `HTTPResponse`
    /// becomes `http_response`.
    var snakeCased: String {
        let chars = Array(self)
        var result = ""
        for (i, c) in chars.enumerated() {
            if c.isUppercase {
                let prevIsLowerOrDigit = i > 0 && (chars[i - 1].isLowercase || chars[i - 1].isNumber)
                let nextIsLower = i + 1 < chars.count && chars[i + 1].isLowercase
                if (prevIsLowerOrDigit || nextIsLower) && !result.isEmpty {
                    result.append("_")
                }
            }
            result.append(c.lowercased())
        }
        return result
    }
}
