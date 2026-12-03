import Foundation

/// Errors thrown while decoding or encoding MessagePack.
///
/// Decode errors carry the byte offset where the problem was found, so a
/// caller can locate the fault in a stream.
public enum MessagePackError: Error, Equatable, Sendable, CustomStringConvertible {
    /// The input ended before a complete value was present.
    case truncated(offset: Int)
    /// A byte was the reserved `0xc1`.
    case reservedByte(offset: Int)
    /// A string's bytes are not valid UTF-8.
    case invalidUTF8(offset: Int)
    /// A collection nested deeper than the configured limit.
    case nestingTooDeep(offset: Int)
    /// A collection longer than the configured limit.
    case collectionTooLong(offset: Int)
    /// The input is larger than the configured limit.
    case inputTooLarge(offset: Int)
    /// An extension type was not recognized where one was required.
    case unknownExtType(Int8)
    /// A value could not be represented in the requested form.
    case cannotRepresent(String)

    public var description: String {
        switch self {
        case .truncated(let o): return "truncated input at byte \(o)"
        case .reservedByte(let o): return "reserved byte 0xc1 at byte \(o)"
        case .invalidUTF8(let o): return "invalid UTF-8 at byte \(o)"
        case .nestingTooDeep(let o): return "nesting too deep at byte \(o)"
        case .collectionTooLong(let o): return "collection too long at byte \(o)"
        case .inputTooLarge(let o): return "input too large at byte \(o)"
        case .unknownExtType(let t): return "unknown extension type \(t)"
        case .cannotRepresent(let s): return "cannot represent: \(s)"
        }
    }
}

/// Configurable limits that bound the work a decode may do.
///
/// The decoder never allocates from a length it has not checked against the
/// bytes that remain, and it enforces these limits before recursing or
/// allocating.
public struct Limits: Equatable, Sendable {
    /// Maximum nesting depth of arrays and maps.
    public var maxNestingDepth: Int
    /// Maximum number of elements in any single array or map.
    public var maxCollectionLength: Int
    /// Maximum total number of input bytes.
    public var maxInputSize: Int

    public init(
        maxNestingDepth: Int = 100,
        maxCollectionLength: Int = 1_000_000,
        maxInputSize: Int = 1 << 30
    ) {
        self.maxNestingDepth = maxNestingDepth
        self.maxCollectionLength = maxCollectionLength
        self.maxInputSize = maxInputSize
    }

    /// Sensible defaults: 100 levels deep, one million elements per
    /// collection, one gigabyte of input.
    public static let `default` = Limits()
}
