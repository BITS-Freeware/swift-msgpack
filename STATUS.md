# Status

- **Current milestone:** M5 (Codable support) — complete.
- **Last done:** M5 (Codable support). `MessagePackEncoder`/`MessagePackDecoder`
  cover structs, enums (raw-value and associated values), optionals, arrays,
  dictionaries (string and integer keys), `Date` (timestamp extension by
  default, plus `.seconds`/`.nanoseconds`/`.custom` strategies) and `Data`
  (as bin). Key strategies: `.useDefaultKeys`, `.convertToSnakeCase`,
  `.integerKeys`. Errors carry the coding path (`typeMismatch`,
  `keyNotFound`, `valueNotFound`, `dataCorrupted`). 59/59 unit + 85/85
  conformance green.
- **Next step:** M6 (performance benchmark).
- **Blocked on:** nothing.

## Needs the Maintainer

- The open PR `claude/project-thread-nnp8hf` is stale: it carries the old
  CoreFoundation-based conformance parser that does not compile on Linux.
  main now has the cross-platform fix, so that PR would regress main if
  merged. Please close it (I don't merge or delete other agents' branches).

## Log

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
- 2026-12-03: M3 committed and pushed (Timestamp type, Date mapping,
  ExtensionRegistry, decoder/encoder extension support, conformance harness
  uses real timestamp path). Conformance 85/85, unit tests 17/17.
- 2026-12-03: M0–M2 committed and pushed (package, Value, decoder/encoder,
  vendored suite + harness, check.sh + CI). Conformance 85/85.
