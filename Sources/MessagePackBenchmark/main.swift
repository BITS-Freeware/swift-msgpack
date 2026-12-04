import Foundation
import MessagePack

// M6 benchmark: encode and decode a single generated document of a target
// size (10 MB by default), and report throughput. A smaller size can be
// passed as the first argument for a quick run (used by scripts/check.sh).

struct Address: Codable, Equatable {
    var street: String
    var city: String
    var zip: Int
}

struct Record: Codable, Equatable {
    var id: Int64
    var name: String
    var score: Double
    var active: Bool
    var tags: [String]
    var address: Address
    var created: Date
    var payload: Data
}

func makeRecord(_ i: Int) -> Record {
    Record(
        id: Int64(i),
        name: "user-\(i)",
        score: Double(i) * 0.5,
        active: i.isMultiple(of: 2),
        tags: ["alpha", "beta", "gamma", "delta"],
        address: Address(street: "\(i) Main St", city: "Springfield", zip: 62701 + i % 100),
        created: Date(timeIntervalSince1970: 1_700_000_000 + Double(i)),
        payload: Data((0..<64).map { UInt8(($0 + i) % 256) })
    )
}

/// A raw `Value` tree with the same shape, for the non-Codable API.
func makeValue(_ i: Int) -> Value {
    let tags: Value = .array([.str("alpha"), .str("beta"), .str("gamma"), .str("delta")])
    let address: Value = .map(Map(entries: [
        .init(key: .str("street"), value: .str("\(i) Main St")),
        .init(key: .str("city"), value: .str("Springfield")),
        .init(key: .str("zip"), value: .int(Int64(62701 + i % 100))),
    ]))
    let created: Value = .ext(0, Data([UInt8](repeating: 0, count: 8)))
    let payload: Value = .bin(Data((0..<64).map { UInt8(($0 + i) % 256) }))
    return .map(Map(entries: [
        .init(key: .str("id"), value: .int(Int64(i))),
        .init(key: .str("name"), value: .str("user-\(i)")),
        .init(key: .str("score"), value: .float64(Double(i) * 0.5)),
        .init(key: .str("active"), value: .bool(i.isMultiple(of: 2))),
        .init(key: .str("tags"), value: tags),
        .init(key: .str("address"), value: address),
        .init(key: .str("created"), value: created),
        .init(key: .str("payload"), value: payload),
    ]))
}

func now() -> Double { Date().timeIntervalSinceReferenceDate }

func run(_ body: () throws -> Void) rethrows -> Double {
    let start = now()
    try body()
    return now() - start
}

func mb(_ bytes: Int) -> Double { Double(bytes) / 1_000_000.0 }
func mbPerSec(_ bytes: Int, _ seconds: Double) -> Double { mb(bytes) / seconds }

// MARK: - Document size

let defaultTarget = 10 * 1_000_000 // 10 MB
var targetBytes = defaultTarget
if CommandLine.arguments.count > 1, let n = Int(CommandLine.arguments[1]) {
    targetBytes = max(1_000, n)
}

// Build records until the encoded document reaches the target size, keeping
// each record's bytes so the decode workload reuses them.
var records: [Record] = []
var preEncoded: [Data] = []
var i = 0
var docBytes = 0
while docBytes < targetBytes {
    let batch = (0..<1000).map { makeRecord(i + $0) }
    records.append(contentsOf: batch)
    i += 1000
    let enc = MessagePackEncoder()
    let batchData = try batch.map { try enc.encode($0) }
    preEncoded.append(contentsOf: batchData)
    docBytes += batchData.reduce(0) { $0 + $1.count }
}
let count = records.count

// MARK: - Workloads

// 1. Codable encode: encode every record into one document.
let encSecs = try run {
    let enc = MessagePackEncoder()
    var out = Data()
    for r in records {
        out.append(try enc.encode(r))
    }
    _ = out
}

// 2. Codable decode: decode each record from the pre-encoded document.
let decSecs = try run {
    let dec = MessagePackDecoder()
    for data in preEncoded {
        _ = try dec.decode(Record.self, from: data)
    }
}

// 3. Raw Value encode: encode every value into one document.
let values = (0..<count).map(makeValue)
let valEncSecs = try run {
    var enc = Encoder()
    for v in values { try enc.append(v) }
    _ = enc.output
}

// 4. Raw Value decode: decode each value from the pre-encoded document.
let valEncoded: [Data] = try {
    var e = Encoder()
    return try values.map { try e.encode($0) }
}()
let valDecSecs = try run {
    for data in valEncoded {
        var d = Decoder(data)
        _ = try d.decode()
    }
}

// 5. Streaming decode: feed the whole document in 1 KB chunks.
let streamBytes = try {
    var e = Encoder()
    for v in values { try e.append(v) }
    return e.output
}()
let streamSecs = try run {
    let decoder = StreamingDecoder()
    let chunk = 1024
    var pos = 0
    while pos < streamBytes.count {
        let end = min(pos + chunk, streamBytes.count)
        try decoder.feed(Array(streamBytes[pos..<end]))
        pos = end
    }
    decoder.endOfStream()
    for _ in 0..<count {
        if try decoder.decodeNext() == nil { break }
    }
}

// MARK: - Report

print("swift-msgpack benchmark (document = \(String(format: "%.1f", mb(docBytes))) MB, \(count) records)")
print(String(format: "codable encode : %8.1f MB/s", mbPerSec(docBytes, encSecs)))
print(String(format: "codable decode : %8.1f MB/s", mbPerSec(docBytes, decSecs)))
print(String(format: "value   encode : %8.1f MB/s", mbPerSec(docBytes, valEncSecs)))
print(String(format: "value   decode : %8.1f MB/s", mbPerSec(docBytes, valDecSecs)))
print(String(format: "stream  decode : %8.1f MB/s", mbPerSec(streamBytes.count, streamSecs)))
