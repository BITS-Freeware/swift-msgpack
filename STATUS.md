# Status

- **Current milestone:** M3 (Timestamps and extensions)
- **Last done:** M0–M2 complete. Package builds; all 85/85 vendored
  msgpack-test-suite cases pass; `scripts/check.sh` passes locally.
- **Next step:** M3 — timestamp extension (32/64/96-bit) mapped to `Date`
  and a nanosecond-exact value type, plus an application-extension registry.
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-03: M0–M2 committed and pushed (package, Value, decoder/encoder,
  vendored suite + harness, check.sh + CI). Conformance 85/85.
- 2026-12-04: CI fix — the workflow named a setup action that does not exist (`swiftlang/setup-swift`), so every run failed before building. It now uses the Swift preinstalled on both runner images.
