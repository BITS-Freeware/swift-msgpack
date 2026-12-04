# Status

- **Current milestone:** M4 (Streaming and safety)
- **Last done:** CI fixed and green locally. Two commits on main:
  (1) extracted the conformance suite's JSON parsing into a small
  cross-platform recursive-descent parser (`JsonParser.swift`) that keeps
  exact number text and records booleans as their own case — the old
  `JSONSerialization` path was lossy on Linux; (2) CI now uses the
  runners' preinstalled Swift instead of `setup-swift` (whose old toolchain
  crashed on the macOS runner's newer Foundation interface and is
  unsupported on the Linux runner's Ubuntu). 17/17 unit tests + 85/85
  conformance pass; `scripts/check.sh` green.
- **Next step:** M4 — streaming decoder/encoder over byte chunks, plus the
  seeded fuzz test (100k inputs full, 5k in check.sh) and hostile hand-written
  cases (huge lengths, deep nesting, truncated input).
- **Blocked on:** nothing.

## Needs the Maintainer

- The open PR `claude/project-thread-nnp8hf` is stale: it carries the old
  CoreFoundation-based conformance parser that does not compile on Linux.
  main now has the cross-platform fix, so that PR would regress main if
  merged. Please close it (I don't merge or delete other agents' branches).

## Log

- 2026-12-04: CI fixed on main. Extracted the conformance JSON parser into
  `JsonParser.swift` (cross-platform, exact number text) and switched CI to
  the runners' preinstalled Swift. 17/17 unit + 85/85 conformance green.
- 2026-12-03: M3 committed and pushed (Timestamp type, Date mapping,
  ExtensionRegistry, decoder/encoder extension support, conformance harness
  uses real timestamp path). Conformance 85/85, unit tests 17/17.
- 2026-12-03: M0–M2 committed and pushed (package, Value, decoder/encoder,
  vendored suite + harness, check.sh + CI). Conformance 85/85.
