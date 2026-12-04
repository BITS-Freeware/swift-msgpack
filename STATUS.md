# Status

- **Current milestone:** M5 (Codable support) — starting.
- **Last done:** M4 (streaming and safety) complete. Streaming decoder and
  encoder built on the shared `DecoderCore` (same safe limits and error
  kinds as the buffered path). Seeded fuzz test (100,000 random inputs;
  5,000 in the CI gate) confirms no crash/hang and buffered/streaming
  agreement; hostile inputs (huge lengths, deep nesting, invalid UTF-8,
  reserved bytes, long fixint runs) rejected without allocating. The 100k
  run surfaced a real bug: `Value` used synthesized equality, so NaN ≠ NaN
  — fixed by comparing floats by exact bit pattern (also makes `-0.0` ≠
  `0.0`, matching the exact-format promise). `check.sh` pins
  `MP_FUZZ_COUNT=5000`. 38/38 unit + 85/85 conformance green.
- **Next step:** M5 — `Codable` support (encode/decode `Codable` types to
  and from MessagePack, with the timestamp extension mapping `Date`).
- **Blocked on:** nothing.

## Needs the Maintainer

- The open PR `claude/project-thread-nnp8hf` is stale: it carries the old
  CoreFoundation-based conformance parser that does not compile on Linux.
  main now has the cross-platform fix, so that PR would regress main if
  merged. Please close it (I don't merge or delete other agents' branches).

## Log

- 2026-12-04: M4 committed and pushed. Streaming decoder/encoder on the
  shared `DecoderCore`; 100k-input fuzz (5k in check.sh) + hostile cases
  green; fixed `Value` float equality to compare by bit pattern (NaN == NaN,
  -0.0 != 0.0). 38/38 unit + 85/85 conformance green.
- 2026-12-04: CI fixed on main. Extracted the conformance JSON parser into
  `JsonParser.swift` (cross-platform, exact number text) and switched CI to
  the runners' preinstalled Swift. 17/17 unit + 85/85 conformance green.
- 2026-12-03: M3 committed and pushed (Timestamp type, Date mapping,
  ExtensionRegistry, decoder/encoder extension support, conformance harness
  uses real timestamp path). Conformance 85/85, unit tests 17/17.
- 2026-12-03: M0–M2 committed and pushed (package, Value, decoder/encoder,
  vendored suite + harness, check.sh + CI). Conformance 85/85.
