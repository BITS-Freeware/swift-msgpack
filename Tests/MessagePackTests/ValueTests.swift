import Foundation
import Testing
import MessagePack

@Suite("Value basics")
struct ValueTests {
    @Test("null round-trips")
    func nullRoundTrip() throws {
        var e = Encoder()
        let data = try e.encode(.null)
        #expect([UInt8](data) == [0xc0])
        var d = Decoder(data)
        #expect(try d.decode() == .null)
    }

    @Test("bool round-trips")
    func boolRoundTrip() throws {
        var e = Encoder()
        #expect(try e.encode(.bool(true)) == Data([0xc3]))
        #expect(try e.encode(.bool(false)) == Data([0xc2]))
        var d1 = Decoder(Data([0xc3]))
        #expect(try d1.decode() == .bool(true))
        var d2 = Decoder(Data([0xc2]))
        #expect(try d2.decode() == .bool(false))
    }

    @Test("fixint round-trips")
    func fixintRoundTrip() throws {
        var e = Encoder()
        #expect(try e.encode(.int(0)) == Data([0x00]))
        #expect(try e.encode(.int(127)) == Data([0x7f]))
        #expect(try e.encode(.int(-32)) == Data([0xe0]))
        var d1 = Decoder(Data([0x05]))
        #expect(try d1.decode() == .int(5))
        var d2 = Decoder(Data([0xe0]))
        #expect(try d2.decode() == .int(-32))
    }

    @Test("floats compare by exact bit pattern")
    func floatEquality() {
        // A NaN is equal to a NaN with the same payload. Synthesized ==
        // would say a NaN is never equal to anything, not even itself.
        let nan = Float32.nan
        #expect(Value.float32(nan) == .float32(nan))
        #expect(Value.float64(Double.nan) == .float64(Double.nan))
        // -0.0 and 0.0 are distinct: they encode to different wire bytes.
        #expect(Value.float32(-0.0) != .float32(0.0))
        #expect(Value.float64(-0.0) != .float64(0.0))
        // But -0.0 == -0.0 and 0.0 == 0.0.
        #expect(Value.float32(-0.0) == .float32(-0.0))
        #expect(Value.float32(0.0) == .float32(0.0))
        // Hashing agrees with equality.
        #expect(Set([Value.float32(nan), .float32(nan)]).count == 1)
        #expect(Set([Value.float32(-0.0), .float32(0.0)]).count == 2)
    }
}
