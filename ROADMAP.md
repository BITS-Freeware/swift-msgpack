# Roadmap

Goal: `swift-msgpack` 0.1.0, a dependency-free Swift library (5.10+, macOS 13+, iOS 16+, Linux) that encodes and decodes MessagePack exactly as the MessagePack specification (github.com/msgpack/msgpack/blob/master/spec.md) defines it, keeps integers exact, and maps Swift types to and from MessagePack through `Codable`.

Fixed choices: Swift Package Manager only; one library product, `MessagePack`; no dependencies outside the Swift standard library and Foundation; MIT license; `scripts/check.sh` runs exactly what CI runs (`ubuntu-latest` and `macos-latest`, free on public repositories). The encoder always writes the smallest format for a value. The decoder has configurable limits on nesting depth, collection length and total input size, and never allocates from a length it hasn't checked against the bytes that remain.

Oracles:
- msgpack-test-suite (github.com/kawanet/msgpack-test-suite, MIT): every case in its `dist/msgpack-test-suite.json`, vendored under `Tests/Conformance/msgpack-test-suite/` with a `SOURCE.md` naming the upstream commit and license. Each case's value must decode from every listed encoding, and must encode to the first (smallest) one.
- Every format, rule and example in the specification, written into tests with the format family in each test name (for example `test_spec_int32_…`).
- Round trips: for seeded random values, `decode(encode(value)) == value`, and every byte string the fuzzer produces either decodes or fails with an error, never a crash or a hang.

## M0: Skeleton and CI
Package `MessagePack`, `scripts/check.sh` (swift build, swift test), `.github/workflows/ci.yml` on `ubuntu-latest` and `macos-latest`, and the vendored suite with its `SOURCE.md`. A test harness that loads every case and runs it. Cases expected to fail for now are listed in `Tests/Conformance/expected-failures.txt`, one case and reason per line, never skipped silently; the harness fails if a listed case starts passing, so the list only ever shrinks.
Done when: `scripts/check.sh` passes locally and on CI.

## M1: Values
`MessagePack.Value`: nil, bool, int (signed and unsigned 64-bit kept apart, with exact accessors that report overflow), float32 and float64 kept apart, str, bin, array, map (keeps order, keys of any type, reports duplicate keys on request), and ext (type and bytes).
Done when: unit tests cover every kind and accessor, including the 64-bit edges, `-0.0`, NaN payloads and invalid UTF-8 in str.

## M2: Decoder and encoder
Every format family (positive and negative fixint, uint8 to 64, int8 to 64, float 32 and 64, fixstr and str 8 to 32, bin 8 to 32, fixarray and array 16 and 32, fixmap and map 16 and 32, fixext 1 to 16 and ext 8 to 32, nil, true, false), with the reserved byte `0xc1` rejected. Errors carry the byte offset.
Done when: every case in msgpack-test-suite passes and `expected-failures.txt` is empty.

## M3: Timestamps and extensions
The timestamp extension (type -1) in its 32-, 64- and 96-bit forms, mapped to and from `Date` and to a nanosecond-exact value type, plus a registry for application extension types.
Done when: every timestamp case in the specification and the suite passes, including the edges of each form and negative seconds.

## M4: Streaming and safety
A streaming decoder that reads one value at a time from a sequence of byte chunks (a value may span chunks), and a streaming encoder. The limits from Fixed choices, with a seeded fuzz test (at least 100,000 inputs per run in the full mode, 5,000 in `scripts/check.sh`) and hostile cases written by hand (huge lengths, deep nesting, truncated input).
Done when: the fuzz test and the hostile cases pass with no crash, hang or allocation beyond the limits.

## M5: Codable
`MessagePackEncoder` and `MessagePackDecoder`: structs, enums, optionals, arrays, dictionaries (with non-string keys), `Date` (as the timestamp extension by default, with other strategies) and `Data` (as bin), key strategies (including snake case and integer keys for compact encodings), and errors that give the coding path.
Done when: unit tests cover each supported type and each error, and a nested model round-trips.

## M6: Performance
A benchmark (encode and decode a 10 MB generated document; record the times in `docs/PERF.md`) with a quick mode in `scripts/check.sh`.
Done when: the benchmark runs in `scripts/check.sh` and `docs/PERF.md` records the numbers.

## M7: Documentation and 0.1.0
README API guide with examples verified against the real API by a test, `CHANGELOG.md`, and tag `v0.1.0`.
Done when: the tag is pushed on a commit whose CI is green on both platforms. Then list "Move to BITS-Freeware" under Needs the Maintainer.
