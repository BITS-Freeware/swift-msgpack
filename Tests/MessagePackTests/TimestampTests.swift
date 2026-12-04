import Foundation
import Testing
import MessagePack

@Suite("Timestamp wire forms")
struct TimestampTests {
    /// The 19 timestamp cases from the vendored suite's 50.timestamp.yaml.
    static let suiteCases: [(seconds: Int64, nanos: Int32, hex: String)] = [
        (1514862245, 0, "d6-ff-5a-4a-f6-a5"),
        (1514862245, 678901234, "d7-ff-a1-dc-d7-c8-5a-4a-f6-a5"),
        (2147483647, 999999999, "d7-ff-ee-6b-27-fc-7f-ff-ff-ff"),
        (2147483648, 0, "d6-ff-80-00-00-00"),
        (2147483648, 1, "d7-ff-00-00-00-04-80-00-00-00"),
        (4294967295, 0, "d6-ff-ff-ff-ff-ff"),
        (4294967295, 999999999, "d7-ff-ee-6b-27-fc-ff-ff-ff-ff"),
        (4294967296, 0, "d7-ff-00-00-00-01-00-00-00-00"),
        (17179869183, 999999999, "d7-ff-ee-6b-27-ff-ff-ff-ff-ff"),
        (17179869184, 0, "c7-0c-ff-00-00-00-00-00-00-00-04-00-00-00-00"),
        (-1, 0, "c7-0c-ff-00-00-00-00-ff-ff-ff-ff-ff-ff-ff-ff"),
        (-1, 999999999, "c7-0c-ff-3b-9a-c9-ff-ff-ff-ff-ff-ff-ff-ff-ff"),
        (0, 0, "d6-ff-00-00-00-00"),
        (0, 1, "d7-ff-00-00-00-04-00-00-00-00"),
        (1, 0, "d6-ff-00-00-00-01"),
        (-2208988801, 999999999, "c7-0c-ff-3b-9a-c9-ff-ff-ff-ff-ff-7c-55-81-7f"),
        (-2208988800, 0, "c7-0c-ff-00-00-00-00-ff-ff-ff-ff-7c-55-81-80"),
        (-62167219200, 0, "c7-0c-ff-00-00-00-00-ff-ff-ff-f1-86-8b-84-00"),
        (253402300799, 999999999, "c7-0c-ff-3b-9a-c9-ff-00-00-00-3a-ff-f4-41-7f"),
    ]

    static func hex(_ s: String) -> [UInt8] {
        s.split(separator: "-").map { UInt8($0, radix: 16)! }
    }

    @Test("every suite timestamp encodes to its canonical form")
    func encodeCanonical() throws {
        for c in Self.suiteCases {
            let ts = Timestamp(seconds: c.seconds, nanoseconds: Int64(c.nanos))
            var e = Encoder()
            let encoded = [UInt8](try e.encode(try Value.timestamp(ts)))
            let want = Self.hex(c.hex)
            #expect(encoded == want, "case \(c.seconds), \(c.nanos): got \(encoded.map { String(format: "%02x", $0) }.joined(separator: "-")), want \(c.hex)")
        }
    }

    @Test("every suite timestamp decodes back to the same value")
    func decodeRoundTrip() throws {
        for c in Self.suiteCases {
            let bytes = Self.hex(c.hex)
            var d = Decoder(bytes)
            let v = try d.decode()
            let ts = v.asTimestamp
            #expect(ts != nil, "case \(c.seconds), \(c.nanos) did not decode as a timestamp")
            #expect(ts?.seconds == c.seconds)
            #expect(ts?.nanoseconds == c.nanos)
        }
    }

    @Test("form selection picks the smallest form that fits")
    func formSelection() throws {
        // 32-bit: non-negative seconds, zero nanos, up to 2^32 - 1.
        let a = try Timestamp(seconds: 0, nanoseconds: 0).encode()
        #expect(a.count == 4)
        let b = try Timestamp(seconds: 4294967295, nanoseconds: 0).encode()
        #expect(b.count == 4)
        // 64-bit: non-negative seconds up to 2^34 - 1, any nanos.
        let c = try Timestamp(seconds: 4294967295, nanoseconds: 1).encode()
        #expect(c.count == 8)
        let d = try Timestamp(seconds: 17179869183, nanoseconds: 999999999).encode()
        #expect(d.count == 8)
        // 96-bit: seconds at or above 2^34, or negative.
        let e = try Timestamp(seconds: 17179869184, nanoseconds: 0).encode()
        #expect(e.count == 12)
        let f = try Timestamp(seconds: -1, nanoseconds: 0).encode()
        #expect(f.count == 12)
    }

    @Test("nanosecond fractions normalize into whole seconds")
    func normalization() {
        let t = Timestamp(seconds: 1, nanoseconds: 2_000_000_000)
        #expect(t.seconds == 3)
        #expect(t.nanoseconds == 0)
        let u = Timestamp(seconds: -1, nanoseconds: 1_500_000_000)
        #expect(u.seconds == 0)
        #expect(u.nanoseconds == 500_000_000)
    }

    @Test("out-of-range payloads are rejected")
    func outOfRange() {
        // 64-bit form with nanos >= 1e9.
        let badNanos: [UInt8] = [0xff, 0xee, 0x6b, 0x28, 0x00, 0x00, 0x00, 0x00]
        #expect(Timestamp(payload: Data(badNanos)) == nil)
        // 96-bit form with nanos >= 1e9.
        let bad96: [UInt8] = [0xff, 0x3b, 0x9a, 0xca, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
        #expect(Timestamp(payload: Data(bad96)) == nil)
        // Wrong lengths.
        #expect(Timestamp(payload: Data([0, 0, 0])) == nil)
        #expect(Timestamp(payload: Data([0, 0, 0, 0, 0])) == nil)
    }

    @Test("Date mapping is exact for integer-second instants")
    func dateMappingExact() {
        // Date is a Double: an integer-second instant is exact while the
        // interval from the reference date is below 2^53, which every suite
        // second count satisfies. A nanosecond fraction is exact only while
        // it is a multiple of the ulp at that magnitude, so check the
        // zero-nanosecond instants exactly.
        let whole: [Int64] = [0, 1, 1514862245, -1, -2208988800]
        for s in whole {
            let ts = Timestamp(seconds: s, nanoseconds: 0)
            #expect(Timestamp(ts.date) == ts, "case \(s)")
        }
    }

    @Test("Date mapping is within one ulp for every suite instant")
    func dateMappingWithinUlp() {
        for c in Self.suiteCases {
            let ts = Timestamp(seconds: c.seconds, nanoseconds: Int64(c.nanos))
            let d = ts.date
            let back = Timestamp(d)
            let diff = Int64(back.seconds - ts.seconds) * 1_000_000_000
                + Int64(back.nanoseconds - ts.nanoseconds)
            let ulp = d.timeIntervalSinceReferenceDate.nextUp
                - d.timeIntervalSinceReferenceDate
            #expect(abs(diff) <= Int64((ulp * 1_000_000_000).rounded()) + 1,
                    "case \(c.seconds), \(c.nanos): off by \(diff) ns, ulp \(ulp * 1e9) ns")
        }
    }

    @Test("a Date encodes to the smallest form that fits")
    func dateEncoding() throws {
        // 1970-01-01T00:00:00Z: 0 seconds, 0 nanos -> 32-bit form.
        let epoch = Date(timeIntervalSince1970: 0)
        var e = Encoder()
        let bytes = [UInt8](try e.encode(try Value.timestamp(Timestamp(epoch))))
        #expect(bytes == Self.hex("d6-ff-00-00-00-00"))
        // A negative instant -> 96-bit form.
        let before = Date(timeIntervalSince1970: -1)
        let b2 = [UInt8](try e.encode(try Value.timestamp(Timestamp(before))))
        #expect(b2 == Self.hex("c7-0c-ff-00-00-00-00-ff-ff-ff-ff-ff-ff-ff-ff"))
    }
}

@Suite("Extension registry")
struct ExtensionRegistryTests {
    @Test("a registered handler decodes its type")
    func registeredDecode() throws {
        var registry = ExtensionRegistry()
        registry.register(7, handler: ExtensionHandler(
            decode: { data in data.count },
            encode: { n in Data(repeating: 1, count: n) }
        ))
        var d = Decoder([0xd5, 7, 0xaa, 0xbb], registry: registry)
        let n: Int = try d.decodeExtension(7)
        #expect(n == 2)
    }

    @Test("an unregistered type is not decodable as an extension")
    func unregisteredDecode() {
        let registry = ExtensionRegistry()
        var d = Decoder([0xd5, 7, 0xaa, 0xbb], registry: registry)
        #expect(throws: MessagePackError.unknownExtType(7)) {
            let _: Int = try d.decodeExtension(7)
        }
    }

    @Test("a registered handler encodes its type")
    func registeredEncode() throws {
        var registry = ExtensionRegistry()
        registry.register(7, handler: ExtensionHandler(
            decode: { data in data.count },
            encode: { n in Data(repeating: 1, count: n) }
        ))
        var e = Encoder()
        try e.encodeExtension(7, value: 3, registry: registry)
        #expect([UInt8](e.output) == [0xc7, 0x03, 7, 1, 1, 1])
    }

    @Test("the timestamp registry decodes a Date")
    func timestampDecode() throws {
        let registry = ExtensionRegistry.withTimestamps
        var d = Decoder(Self.hex("d7-ff-a1-dc-d7-c8-5a-4a-f6-a5"), registry: registry)
        let date: Date = try d.decodeExtension(ExtensionRegistry.timestampType)
        // The wire value is 1514862245.678901234. `Date` is a `Double`, so
        // the instant is only exact to within a ulp at that magnitude; check
        // it is within one ulp rather than asserting exact nanoseconds.
        let expected = 1514862245.0 + 678901234.0 / 1_000_000_000
        let ulp = expected.nextUp - expected
        #expect(abs(date.timeIntervalSince1970 - expected) <= ulp)
    }

    @Test("the timestamp registry encodes a Date")
    func timestampEncode() throws {
        let registry = ExtensionRegistry.withTimestamps
        var e = Encoder()
        let date = Date(timeIntervalSince1970: 1514862245)
        try e.encodeExtension(ExtensionRegistry.timestampType, value: date, registry: registry)
        #expect([UInt8](e.output) == Self.hex("d6-ff-5a-4a-f6-a5"))
    }

    @Test("unregistered types still decode to the raw ext form")
    func rawExtStillWorks() throws {
        let registry = ExtensionRegistry.withTimestamps
        var d = Decoder([0xd4, 3, 0x10], registry: registry)
        let v = try d.decode()
        #expect(v == .ext(3, Data([0x10])))
    }

    static func hex(_ s: String) -> [UInt8] {
        s.split(separator: "-").map { UInt8($0, radix: 16)! }
    }
}
