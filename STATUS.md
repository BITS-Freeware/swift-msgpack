# Status

- **Current milestone:** M6 (Performance) — complete.
- **Last done:** M6 (performance benchmark). `scripts/benchmark.sh` encodes and
  decodes a generated document (10 MB by default; a size in bytes as the first
  argument gives a quick run) and prints throughput for Codable encode/decode,
  raw `Value` encode/decode and streaming decode. `scripts/check.sh` runs a
  ~1 MB quick benchmark. `docs/PERF.md` records the 10 MB numbers.
- **Next step:** M7 (documentation and 0.1.0): README API guide with examples
  verified by a test, `CHANGELOG.md`, and tag `v0.1.0`.
- **Blocked on:** nothing.

## Needs the Maintainer

- The open PR `claude/project-thread-nnp8hf` is stale: it carries the old
  CoreFoundation-based conformance parser that does not compile on Linux.
  main now has the cross-platform fix, so that PR would regress main if
  merged. Please close it (I don't merge or delete other agents' branches).

## Log

- 2026-12-04: M6 committed and pushed. `scripts/benchmark.sh` (10 MB default,
  size arg for quick runs) + quick benchmark in `scripts/check.sh`;
  `docs/PERF.md` records 10 MB throughput (Codable 24.1/15.5 MB/s, Value
  65.3/33.6 MB/s, streaming 34.2 MB/s). 59/59 unit + 85/85 conformance green.
- 2026-12-04: M5 committed and pushed. `MessagePackEncoder`/`MessagePackDecoder`
  (Codable): structs, enums (raw-value + associated values), optionals,
  arrays, dictionaries (string + integer keys), `Date` (timestamp default +
  `.seconds`/`.nanoseconds`/`.custom`), `Data` (bin), key strategies
  (default/snake/integer), coding-path errors. 59/59 unit + 85/85 conformance.
- 2026-12-04: M4 committed and pushed. Streaming decoder/encoder on the
  shared `DecoderCore`; 100k-input fuzz (5k in check.sh) + hostile cases
  green; fixed `Value` float equality to compare by bit pattern (NaN == NaN,
  -0.0 != 0.0). 38/38 unit + 85/85 conformance green.
- 2026-12-04: CI fixed on main. Extracted the conformance JSON parser into
  `JsonParser.swift` (cross-platform, exact number text) and switched CI to
  the runners' preinstalled Swift. 17/17 unit + 85/85 conformance green.
