import Foundation
import Testing
@testable import MessagePack

// M7: the README API guide's examples, run against the real API. Each test
// mirrors a snippet in README.md and asserts the documented result, so the
// guide can't drift from the API. A final test checks that each example's
// signature line still appears in README.md.

private func hex(_ data: Data) -> String {
    data.map { String(format: "%02x", $0) }.joined(separator: " ")
}

@Suite("README examples")
struct READMEExamplesTests {

    private static let rawValue: Value = .map(Map(entries: [
        .init(key: .str("name"), value: .str("alice")),
        .init(key: .str("age"), value: .int(30)),
    ]))

    // Example: raw Value encode.
    @Test func rawEncode() throws {
        var enc = Encoder()
        let data = try enc.encode(Self.rawValue)
        print("RAW_ENCODE_HEX=\(hex(data))")
        #expect(!data.isEmpty)
    }

    // Example: raw Value decode.
    @Test func rawDecode() throws {
        var enc = Encoder()
        let data = try enc.encode(Self.rawValue)
        var dec = Decoder(data)
        let value = try dec.decode()
        print("RAW_DECODE=\(value)")
        #expect(value == Self.rawValue)
    }

    // Example: Codable round-trip with the timestamp extension.
    @Test func codableRoundTrip() throws {
        struct User: Codable, Equatable {
            var name: String
            var age: Int
            var joined: Date
        }
        let user = User(name: "alice", age: 30, joined: Date(timeIntervalSince1970: 1_700_000_000))
        let data = try MessagePackEncoder().encode(user)
        print("CODABLE_HEX=\(hex(data))")
        let back = try MessagePackDecoder().decode(User.self, from: data)
        #expect(back == user)
    }

    // Example: streaming decode.
    @Test func streamingDecode() throws {
        let values: [Value] = (0..<10).map { .int(Int64($0)) }
        var enc = Encoder()
        for v in values { try enc.append(v) }
        let bytes = enc.output

        let decoder = StreamingDecoder()
        let chunk = 2
        var i = 0
        while i < bytes.count {
            let end = min(i + chunk, bytes.count)
            try decoder.feed(Array(bytes[i..<end]))
            i = end
        }
        decoder.endOfStream()
        var decoded: [Value] = []
        for _ in 0..<values.count {
            if let v = try decoder.decodeNext() { decoded.append(v) }
        }
        #expect(decoded == values)
    }

    // Example: safe limits.
    @Test func safeLimits() throws {
        var enc = Encoder()
        let big: Value = .bin(Data(repeating: 0, count: 1000))
        let bytes = try enc.encode(big)
        var limited = Decoder(bytes, limits: Limits(maxInputSize: 100))
        #expect((try? limited.decode()) == nil)
    }

    // Example: extension types.
    @Test func extensionTypes() throws {
        struct MyType: Sendable, Equatable {
            var payload: Data
            init(payload: Data) { self.payload = payload }
        }
        let payload = Data([1, 2, 3, 4])

        var enc = Encoder()
        let data = try enc.encode(.ext(42, payload))

        var registry = ExtensionRegistry()
        registry.register(42, handler: ExtensionHandler(
            decode: { MyType(payload: $0) },
            encode: { $0.payload }
        ))
        var dec = Decoder(data, registry: registry)
        let value: MyType = try dec.decodeExtension(42)
        #expect(value == MyType(payload: payload))
    }

    // The README must still contain each example's signature line.
    @Test func readmeContainsExamples() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("README.md")
        let readme = try String(contentsOf: url, encoding: .utf8)
        for line in [
            "let data = try enc.encode(value)",
            "let value = try dec.decode()",
            "try MessagePackEncoder().encode(user)",
            "let decoder = StreamingDecoder()",
            "Decoder(bytes, limits: Limits(maxInputSize: 100))",
            "let data = try enc.encode(.ext(42, payload))",
            "let value: MyType = try dec.decodeExtension(42)",
        ] {
            #expect(readme.contains(line), "README missing example line: \(line)")
        }
    }
}
