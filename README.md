# swift-msgpack

MessagePack for Swift: encode and decode the whole MessagePack format, including extension types and the timestamp extension, with exact integers, streaming, safe limits, and `Codable` support. No dependencies. Works on macOS, iOS and Linux.

Status: v0.1.0. See `ROADMAP.md` and `STATUS.md`. License: MIT.

## Requirements

- Swift 5.9+ (Swift Testing used for the test suite)
- macOS, iOS or Linux (Foundation only; no CoreFoundation)

## Usage

Add the package to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/BITS-Freeware/swift-msgpack.git", from: "0.1.0"),
],
targets: [
    .target(name: "MyTarget", dependencies: [
        .product(name: "MessagePack", package: "swift-msgpack"),
    ]),
]
```

## Raw `Value` API

The `Value` type is the library's own representation of a MessagePack value. Encode and decode it directly:

```swift
import MessagePack

let value: Value = .map(Map(entries: [
    .init(key: .str("name"), value: .str("alice")),
    .init(key: .str("age"), value: .int(30)),
]))

var enc = Encoder()
let data = try enc.encode(value)
// 82 a4 6e 61 6d 65 a5 61 6c 69 63 65 a3 61 67 65 1e

var dec = Decoder(data)
let value = try dec.decode()
```

## `Codable` API

Any `Encodable`/`Decodable` type round-trips through the `Codable` encoders and decoders. `Date` values are encoded as the MessagePack timestamp extension (type `-1`):

```swift
import MessagePack

struct User: Codable, Equatable {
    var name: String
    var age: Int
    var joined: Date
}

let user = User(name: "alice", age: 30, joined: Date(timeIntervalSince1970: 1_700_000_000))
let data = try MessagePackEncoder().encode(user)
// 83 a4 6e 61 6d 65 a5 61 6c 69 63 65 a3 61 67 65 1e
// a6 6a 6f 69 6e 65 64 d6 ff 65 53 f1 00
//   ^ fixmap(3) ... "joined" -> fixext4, type -1, 4-byte seconds payload

let back = try MessagePackDecoder().decode(User.self, from: data)
// back == user
```

## Streaming

Decode a stream of values as bytes arrive, without buffering the whole document:

```swift
import MessagePack

let decoder = StreamingDecoder()
try decoder.feed(firstChunk)      // [UInt8]
try decoder.feed(secondChunk)
decoder.endOfStream()

while let value = try decoder.decodeNext() {
    // handle value
}
```

`decodeNext()` throws `MessagePackError.truncated` when the stream is finished and the next value is incomplete.

## Safe limits

Decoding enforces limits to keep memory and stack usage bounded against hostile input. Tighten them with `Limits`:

```swift
import MessagePack

let bytes: [UInt8] = ...
var limited = Decoder(bytes, limits: Limits(maxInputSize: 100))
let value = try? limited.decode()   // nil if the input exceeds the limit
```

`Limits` defaults to 100 levels of nesting, one million elements per collection, and one gigabyte of input.

## Extension types

An extension value is a signed 8-bit type plus a byte payload. Encode one as a raw `.ext` value, and decode it back through a registered handler:

```swift
import MessagePack

// Encode a raw extension value.
var enc = Encoder()
let data = try enc.encode(.ext(42, payload))

// Decode it with a registered handler.
var registry = ExtensionRegistry()
registry.register(42, handler: ExtensionHandler(
    decode: { MyType(payload: $0) },
    encode: { $0.payload }
))
var dec = Decoder(data, registry: registry)
let value: MyType = try dec.decodeExtension(42)
```

The built-in timestamp extension (type `-1`) is registered by default in the `Codable` decoders, which is why `Date` round-trips above.

## Performance

Throughput on a 10 MB generated document (debug build, Apple silicon) is in `docs/PERF.md`. The raw `Value` API is faster than the `Codable` API, as expected.

## Testing

The library is held to the public [msgpack-test-suite](https://github.com/msgpack/msgpack-test-suite). Run the full gate with:

```sh
scripts/check.sh
```

## License

MIT. See `LICENSE`.
