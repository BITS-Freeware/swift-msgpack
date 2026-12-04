# Log

Older entries moved out of STATUS.md to keep it short. Newest first.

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
