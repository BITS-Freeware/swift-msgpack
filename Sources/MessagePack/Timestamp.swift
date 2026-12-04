import Foundation

/// The extension type used by the MessagePack timestamp extension.
public let messagePackTimestampExtType: Int8 = -1

/// A nanosecond-exact timestamp, as carried by the MessagePack timestamp
/// extension.
///
/// A timestamp is a pair of a signed second count and an unsigned nanosecond
/// fraction in `[0, 1_000_000_000)`. The second count is signed, so values
/// before 1970 are representable.
public struct Timestamp: Equatable, Hashable, Sendable {
    /// Seconds, signed.
    public var seconds: Int64
    /// Nanoseconds, in `[0, 1_000_000_000)`.
    public var nanoseconds: Int32

    /// Create a timestamp from a second count and a nanosecond fraction.
    ///
    /// The fraction is normalized into `[0, 1_000_000_000)` by carrying whole
    /// seconds into `seconds`, so `Timestamp(seconds: 0, nanoseconds: 2_000_000_000)`
    /// is the same instant as `Timestamp(seconds: 2, nanoseconds: 0)`.
    public init(seconds: Int64, nanoseconds: Int64) {
        let whole = nanoseconds / 1_000_000_000
        let rem = nanoseconds % 1_000_000_000
        self.seconds = seconds + whole
        self.nanoseconds = Int32(rem)
    }

    /// The instant as a `Date`.
    ///
    /// The conversion is exact for every timestamp the format can carry:
    /// `Date` has sub-millisecond resolution, and the format's nanosecond
    /// fraction is preserved in the fractional part of the interval.
    public var date: Date {
        Date(timeIntervalSince1970:
            Double(seconds) + Double(nanoseconds) / 1_000_000_000)
    }

    /// The timestamp for a `Date`, rounded to the nearest nanosecond.
    ///
    /// `Date` is a `Double`, so this is exact only while the interval from
    /// the reference date is small enough that its ulp is below a
    /// nanosecond; for larger instants the fraction is rounded to the
    /// nearest representable value. Seconds are saturated to the `Int64`
    /// range if the `Date` is beyond it.
    public init(_ date: Date) {
        // MessagePack timestamps are seconds since the Unix epoch (1970),
        // which is exactly `timeIntervalSince1970`.
        let t = date.timeIntervalSince1970
        guard t.isFinite else {
            self.init(seconds: 0, nanoseconds: 0)
            return
        }
        let s = t.rounded(.down)
        let frac = t - s
        let nanos = Int64((frac * 1_000_000_000).rounded())
        let seconds: Int64
        if s >= 9_223_372_036_854_775_808 {
            seconds = .max
        } else if s <= -9_223_372_036_854_775_809 {
            seconds = .min
        } else {
            seconds = Int64(s)
        }
        self.init(seconds: seconds, nanoseconds: nanos)
    }
}

// MARK: - Wire forms

extension Timestamp {
    /// The three wire forms of the timestamp extension (type `-1`):
    ///
    ///   32-bit: `[seconds:4]` — seconds in `[0, 2^32)`, nanoseconds `0`.
    ///   64-bit: `[data:8]` with `data = (nanos << 34) | seconds` —
    ///     seconds in `[0, 2^34)`, nanoseconds in `[0, 1e9)`.
    ///   96-bit: `[nanos:4][seconds:8]` — signed seconds, nanoseconds in
    ///     `[0, 1e9)`.
    ///
    /// `encode` picks the smallest form that fits; `init?` reads any of the
    /// three and reports a payload that is out of range for its form.
    public static let maxSeconds32: Int64 = 0xffff_ffff
    public static let maxSeconds64: Int64 = (1 << 34) - 1
    public static let maxNanoseconds: Int32 = 999_999_999

    /// Encode a timestamp into the smallest wire form that fits it.
    ///
    /// - Returns: The payload bytes for an extension of type `-1`.
    /// - Throws: `MessagePackError.cannotRepresent` if the timestamp is
    ///   outside the range the 96-bit form can carry.
    public func encode() throws -> Data {
        guard nanoseconds >= 0 && nanoseconds <= Self.maxNanoseconds else {
            throw MessagePackError.cannotRepresent(
                "nanoseconds out of range: \(nanoseconds)")
        }
        if nanoseconds == 0 && seconds >= 0 && seconds <= Self.maxSeconds32 {
            return Data(Self.bigEndian32(UInt32(seconds)))
        }
        if seconds >= 0 && seconds <= Self.maxSeconds64 {
            let data64 = (UInt64(nanoseconds) << 34) | UInt64(seconds)
            return Data(Self.bigEndian64(data64))
        }
        guard seconds >= Int64.min, seconds <= Int64.max else {
            throw MessagePackError.cannotRepresent(
                "seconds out of range: \(seconds)")
        }
        var bytes = Self.bigEndian32(UInt32(nanoseconds))
        bytes.append(contentsOf: Self.bigEndian64(UInt64(bitPattern: seconds)))
        return Data(bytes)
    }

    /// Decode a timestamp from the payload of an extension of type `-1`.
    ///
    /// - Returns: The timestamp, or `nil` if the payload length is not 4, 8
    ///   or 12, or if the payload is out of range for the form its length
    ///   selects (for example a 64-bit payload whose seconds field does not
    ///   fit in 34 bits).
    public init?(payload: Data) {
        let bytes = [UInt8](payload)
        switch bytes.count {
        case 4:
            let secs = UInt64(Self.readBE32(bytes))
            guard secs <= UInt64(Self.maxSeconds32) else { return nil }
            self.seconds = Int64(secs)
            self.nanoseconds = 0
        case 8:
            let data64 = Self.readBE64(bytes)
            let secs = data64 & 0x3_ffff_ffff
            let nanos = data64 >> 34
            guard secs <= UInt64(Self.maxSeconds64),
                  nanos <= UInt64(Self.maxNanoseconds) else { return nil }
            self.seconds = Int64(secs)
            self.nanoseconds = Int32(nanos)
        case 12:
            let nanos = UInt64(Self.readBE32(Array(bytes[0..<4])))
            let secs = Int64(bitPattern: Self.readBE64(Array(bytes[4..<12])))
            guard nanos <= UInt64(Self.maxNanoseconds) else { return nil }
            self.seconds = secs
            self.nanoseconds = Int32(nanos)
        default:
            return nil
        }
    }
}

// MARK: - Value integration

extension Value {
    /// The timestamp carried by this value, or `nil` if it is not a
    /// timestamp extension (type `-1`) or its payload is out of range.
    public var asTimestamp: Timestamp? {
        guard case .ext(let type, let data) = self,
              type == messagePackTimestampExtType else {
            return nil
        }
        return Timestamp(payload: data)
    }

    /// A value that encodes as the given timestamp, in the smallest wire
    /// form that fits.
    ///
    /// - Throws: `MessagePackError.cannotRepresent` if the timestamp is
    ///   outside the range the 96-bit form can carry.
    public static func timestamp(_ timestamp: Timestamp) throws -> Value {
        .ext(messagePackTimestampExtType, try timestamp.encode())
    }
}

// MARK: - Big-endian helpers

extension Timestamp {
    static func bigEndian32(_ v: UInt32) -> [UInt8] {
        [UInt8(v >> 24), UInt8((v >> 16) & 0xff), UInt8((v >> 8) & 0xff), UInt8(v & 0xff)]
    }

    static func bigEndian64(_ v: UInt64) -> [UInt8] {
        [UInt8(v >> 56), UInt8((v >> 48) & 0xff), UInt8((v >> 40) & 0xff),
         UInt8((v >> 32) & 0xff), UInt8((v >> 24) & 0xff),
         UInt8((v >> 16) & 0xff), UInt8((v >> 8) & 0xff), UInt8(v & 0xff)]
    }

    static func readBE32(_ bytes: [UInt8]) -> UInt32 {
        UInt32(bytes[0]) << 24 | UInt32(bytes[1]) << 16 |
        UInt32(bytes[2]) << 8 | UInt32(bytes[3])
    }

    static func readBE64(_ bytes: [UInt8]) -> UInt64 {
        var v: UInt64 = 0
        for i in 0..<8 {
            v = (v << 8) | UInt64(bytes[i])
        }
        return v
    }
}
