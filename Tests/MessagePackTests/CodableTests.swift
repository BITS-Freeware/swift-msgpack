import Foundation
import Testing
import MessagePack

// MARK: - Fixtures

/// A flat struct covering the primitive families.
private struct Flat: Codable, Equatable {
    var id: Int
    var name: String
    var active: Bool
    var score: Double
    var tags: [String]
    var meta: [String: Int]
}

/// A nested struct with an optional.
private struct Nested: Codable, Equatable {
    var outer: Flat
    var maybe: Int?
}

/// A struct with a `Date` and `Data` field.
private struct Blob: Codable, Equatable {
    var at: Date
    var payload: Data
}

/// A struct whose keys exercise the key strategies.
private struct Camel: Codable, Equatable {
    var firstName: String
    var lastUsedAt: Date
}

/// A struct with integer-valued keys.
private struct IntKeyed: Codable, Equatable {
    enum CodingKeys: Int, CodingKey {
        case item0 = 0
        case item1 = 1
    }
    var item0: Int
    var item1: Int
}

/// A raw-value string enum.
private enum Color: String, Codable, Equatable {
    case red, green, blue
}

/// A raw-value integer enum.
private enum Level: Int, Codable, Equatable {
    case low = 0, medium = 1, high = 2
}

/// An enum with associated values.
private enum Shape: Codable, Equatable {
    case circle(radius: Double)
    case rect(width: Double, height: Double)
}

@Suite("Codable support")
struct CodableTests {
    private func roundTrip<T: Codable & Equatable>(
        _ value: T,
        encoder: MessagePackEncoder = MessagePackEncoder(),
        decoder: MessagePackDecoder = MessagePackDecoder()
    ) throws -> T {
        let bytes = try encoder.encode(value)
        return try decoder.decode(T.self, from: bytes)
    }

    private func tree(from data: Data) throws -> Value {
        var d = Decoder(data)
        return try d.decode()
    }

    // MARK: Primitives and containers

    @Test("a flat struct round-trips through bytes")
    func flatRoundTrip() throws {
        let v = Flat(
            id: 42, name: "alice", active: true, score: 3.5,
            tags: ["a", "b"], meta: ["x": 1, "y": 2]
        )
        #expect(try roundTrip(v) == v)
    }

    @Test("a nested struct with an optional round-trips")
    func nestedRoundTrip() throws {
        let v = Nested(
            outer: Flat(id: 1, name: "n", active: false, score: 0, tags: [], meta: [:]),
            maybe: 7
        )
        #expect(try roundTrip(v) == v)
        let none = Nested(
            outer: v.outer, maybe: nil
        )
        #expect(try roundTrip(none) == none)
    }

    @Test("an array of structs round-trips")
    func arrayRoundTrip() throws {
        let v = [
            Flat(id: 0, name: "a", active: true, score: 1, tags: [], meta: [:]),
            Flat(id: 1, name: "b", active: false, score: 2, tags: ["t"], meta: ["k": 9]),
        ]
        #expect(try roundTrip(v) == v)
    }

    @Test("a dictionary with integer keys round-trips")
    func intKeyedDictRoundTrip() throws {
        let v: [Int: String] = [1: "one", 2: "two", 10: "ten"]
        #expect(try roundTrip(v) == v)
    }

    @Test("a dictionary with string keys round-trips")
    func strKeyedDictRoundTrip() throws {
        let v: [String: [Int]] = ["a": [1, 2], "b": [3]]
        #expect(try roundTrip(v) == v)
    }

    // MARK: Enums

    @Test("a raw-value string enum round-trips")
    func stringEnumRoundTrip() throws {
        #expect(try roundTrip(Color.green) == .green)
        #expect(try roundTrip(Color.blue) == .blue)
    }

    @Test("a raw-value integer enum round-trips")
    func intEnumRoundTrip() throws {
        #expect(try roundTrip(Level.low) == .low)
        #expect(try roundTrip(Level.high) == .high)
    }

    @Test("an enum with associated values round-trips")
    func associatedValueEnumRoundTrip() throws {
        #expect(try roundTrip(Shape.circle(radius: 2.5)) == .circle(radius: 2.5))
        #expect(
            try roundTrip(Shape.rect(width: 1, height: 2)) == .rect(width: 1, height: 2)
        )
    }

    @Test("an optional enum round-trips")
    func optionalEnumRoundTrip() throws {
        struct Wrap: Codable, Equatable {
            var color: Color?
        }
        #expect(try roundTrip(Wrap(color: .red)) == Wrap(color: .red))
        #expect(try roundTrip(Wrap(color: nil)) == Wrap(color: nil))
    }

    // MARK: Date

    @Test("a Date defaults to a timestamp extension")
    func dateDefaultsToTimestamp() throws {
        let date = Date(timeIntervalSince1970: 1_514_862_245)
        let bytes = try MessagePackEncoder().encode(Blob(at: date, payload: Data([1, 2])))
        let tree = try tree(from: bytes)
        // The map has two keys; the date is stored as an ext(-1) timestamp.
        guard case .map(let map) = tree else {
            Issue.record("expected a map")
            return
        }
        let dateValue = map[.str("at")]
        guard case .ext(let type, _)? = dateValue else {
            Issue.record("expected the date to be an extension type")
            return
        }
        #expect(type == -1)
    }

    @Test("a Date round-trips with the default timestamp strategy")
    func dateTimestampRoundTrip() throws {
        let date = Date(timeIntervalSince1970: 1_514_862_245)
        let v = Blob(at: date, payload: Data([9, 8, 7]))
        let back = try roundTrip(v)
        #expect(back.at == date)
        #expect(back.payload == v.payload)
    }

    @Test("a Date round-trips with the seconds strategy")
    func dateSecondsRoundTrip() throws {
        let date = Date(timeIntervalSince1970: 1_514_862_245)
        let enc = MessagePackEncoder(options: .init(dateEncodingStrategy: .seconds))
        let dec = MessagePackDecoder(options: .init(dateDecodingStrategy: .seconds))
        let v = Blob(at: date, payload: Data())
        let back = try roundTrip(v, encoder: enc, decoder: dec)
        #expect(back.at == date)
    }

    @Test("a Date round-trips with the double seconds strategy")
    func dateDoubleRoundTrip() throws {
        let date = Date(timeIntervalSince1970: 1_514_862_245.5)
        let enc = MessagePackEncoder(options: .init(dateEncodingStrategy: .doubleSeconds))
        let dec = MessagePackDecoder(options: .init(dateDecodingStrategy: .doubleSeconds))
        let v = Blob(at: date, payload: Data())
        let back = try roundTrip(v, encoder: enc, decoder: dec)
        #expect(abs(back.at.timeIntervalSince1970 - date.timeIntervalSince1970) < 1e-9)
    }

    // MARK: Data

    @Test("a Data field is stored as a bin value")
    func dataIsBin() throws {
        let v = Blob(at: Date(timeIntervalSince1970: 0), payload: Data([0xDE, 0xAD]))
        let bytes = try MessagePackEncoder().encode(v)
        let tree = try tree(from: bytes)
        guard case .map(let map) = tree else {
            Issue.record("expected a map")
            return
        }
        guard case .bin(let d)? = map[.str("payload")] else {
            Issue.record("expected the payload to be a bin value")
            return
        }
        #expect(d == Data([0xDE, 0xAD]))
    }

    @Test("a Data field round-trips")
    func dataRoundTrip() throws {
        let v = Blob(at: Date(timeIntervalSince1970: 0), payload: Data([1, 2, 3, 4, 5]))
        #expect(try roundTrip(v) == v)
    }

    // MARK: Key strategies

    @Test("snake case keys round-trip")
    func snakeCaseKeys() throws {
        let v = Camel(firstName: "Alice", lastUsedAt: Date(timeIntervalSince1970: 100))
        let enc = MessagePackEncoder(options: .init(keyEncodingStrategy: .convertToSnakeCase))
        let dec = MessagePackDecoder(options: .init(keyDecodingStrategy: .convertToSnakeCase))
        #expect(try roundTrip(v, encoder: enc, decoder: dec) == v)
    }

    @Test("snake case keys are written in snake case")
    func snakeCaseKeyBytes() throws {
        let v = Camel(firstName: "Alice", lastUsedAt: Date(timeIntervalSince1970: 100))
        let bytes = try MessagePackEncoder(
            options: .init(keyEncodingStrategy: .convertToSnakeCase)
        ).encode(v)
        let tree = try tree(from: bytes)
        guard case .map(let map) = tree else {
            Issue.record("expected a map")
            return
        }
        #expect(map[.str("first_name")] != nil)
        #expect(map[.str("last_used_at")] != nil)
        #expect(map[.str("firstName")] == nil)
    }

    @Test("integer keys round-trip")
    func integerKeys() throws {
        let v = IntKeyed(item0: 10, item1: 20)
        let enc = MessagePackEncoder(options: .init(keyEncodingStrategy: .integerKeys))
        let dec = MessagePackDecoder(options: .init(keyDecodingStrategy: .integerKeys))
        #expect(try roundTrip(v, encoder: enc, decoder: dec) == v)
    }

    @Test("integer keys are written as integer map keys")
    func integerKeyBytes() throws {
        let v = IntKeyed(item0: 10, item1: 20)
        let bytes = try MessagePackEncoder(
            options: .init(keyEncodingStrategy: .integerKeys)
        ).encode(v)
        let tree = try tree(from: bytes)
        guard case .map(let map) = tree else {
            Issue.record("expected a map")
            return
        }
        #expect(map[.int(0)] == .int(10))
        #expect(map[.int(1)] == .int(20))
    }

    // MARK: Errors

    @Test("a type mismatch reports the coding path")
    func typeMismatchPath() throws {
        // Encode a Flat, then try to read it as a struct expecting a String id.
        let bytes = try MessagePackEncoder().encode(
            Flat(id: 42, name: "n", active: true, score: 0, tags: [], meta: [:])
        )
        struct Wrong: Decodable {
            var id: String
            var name: String
            var active: Bool
            var score: Double
            var tags: [String]
            var meta: [String: Int]
        }
        do {
            _ = try MessagePackDecoder().decode(Wrong.self, from: bytes)
            Issue.record("expected a type mismatch to be thrown")
        } catch let error as DecodingError {
            guard case .typeMismatch(_, let context) = error else {
                Issue.record("expected typeMismatch, got \(error)")
                return
            }
            // The coding path must name the failing key.
            let path = context.codingPath.map { $0.stringValue }
            #expect(path.contains("id"))
        }
    }

    @Test("a missing key reports the coding path")
    func missingKeyPath() throws {
        // A map missing the "name" key.
        let bytes = try MessagePackEncoder().encode(["id": 1])
        struct NeedsName: Decodable {
            var id: Int
            var name: String
        }
        do {
            _ = try MessagePackDecoder().decode(NeedsName.self, from: bytes)
            Issue.record("expected a keyNotFound to be thrown")
        } catch let error as DecodingError {
            guard case .keyNotFound(let key, _) = error else {
                Issue.record("expected keyNotFound, got \(error)")
                return
            }
            #expect(key.stringValue == "name")
        }
    }
}
