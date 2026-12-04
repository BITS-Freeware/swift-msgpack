# Changelog

All notable changes to this project are documented here.

## 0.1.0 — 2026-12-04

First release.

### Added

- `Value`: a Swift representation of the whole MessagePack format, including
  fixint/int/uint, strings, binaries, arrays, maps, extensions, and the
  timestamp extension.
- `Encoder` / `Decoder`: raw `Value` encode and decode, always writing the
  smallest format that fits.
- `Codable` support via `MessagePackEncoder` / `MessagePackDecoder`, with
  `Date` encoded as the timestamp extension (type `-1`).
- `StreamingDecoder`: decode a stream of values as bytes arrive, without
  buffering the whole document.
- `Limits` (max nesting depth, max collection length, max input size) enforced
  by the buffered and streaming decoders.
- `ExtensionRegistry` / `ExtensionHandler` for custom extension types, with a
  built-in timestamp handler.
- Conformance to the public msgpack-test-suite.
- `scripts/check.sh` local gate (build, unit tests, conformance tests, fuzz
  smoke, quick benchmark) and `scripts/benchmark.sh`.
- `docs/PERF.md` with 10 MB throughput numbers.
