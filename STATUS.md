# Status

- **Current milestone:** M4 (Streaming and safety)
- **Last done:** M3 complete. Timestamp extension (32/64/96-bit) mapped to
  `Date` and a nanosecond-exact `Timestamp` type; extension registry for
  application types. All 85/85 vendored suite cases pass (incl. 19
  timestamp cases); 17/17 unit tests pass; `scripts/check.sh` green.
- **Next step:** M4 — streaming decoder/encoder over byte chunks, plus the
  seeded fuzz test (100k inputs full, 5k in check.sh) and hostile hand-written
  cases (huge lengths, deep nesting, truncated input).
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-03: M3 committed and pushed (Timestamp type, Date mapping,
  ExtensionRegistry, decoder/encoder extension support, conformance harness
  uses real timestamp path). Conformance 85/85, unit tests 17/17.
- 2026-12-03: M0–M2 committed and pushed (package, Value, decoder/encoder,
  vendored suite + harness, check.sh + CI). Conformance 85/85.
- 2026-12-04: CI fix — `swiftlang/setup-swift` does not exist, and `swift-actions/setup-swift` with Swift 5.10 can't run on the current runner images (no Ubuntu 26.04 build; 5.10 can't read the macOS 26 SDK). CI now uses the Swift preinstalled on both images. Linux then shows a real error: the conformance harness uses CoreFoundation (`CFGetTypeID` and friends), which Linux doesn't have; replace it with portable code.
