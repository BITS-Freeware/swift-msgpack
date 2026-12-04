# Status

- **Current milestone:** M7 (Documentation and 0.1.0) — in progress.
- **Last done:** M7 README API guide + `CHANGELOG.md`. README examples are
  verified against the real API by `READMEExamplesTests` (7 tests: raw
  encode/decode, Codable round-trip, streaming, safe limits, extension types,
  and a grep that the README still contains each example's signature line).
- **Next step:** commit + push, confirm CI green on both platforms, then tag
  `v0.1.0` on that commit.
- **Blocked on:** nothing.

## Needs the Maintainer

- The open PR `claude/project-thread-nnp8hf` is stale: it carries the old
  CoreFoundation-based conformance parser that does not compile on Linux.
  main now has the cross-platform fix, so that PR would regress main if
  merged. Please close it (I don't merge or delete other agents' branches).

## Log

- 2026-12-04: M7 README API guide + `CHANGELOG.md` committed. README examples
  verified by `READMEExamplesTests` (7 tests incl. a grep of the README for
  each example's signature line). 66/66 unit + 85/85 conformance green.
- 2026-12-04: M6 committed and pushed. `scripts/benchmark.sh` (10 MB default,
  size arg for quick runs) + quick benchmark in `scripts/check.sh`;
  `docs/PERF.md` records 10 MB throughput (Codable 24.1/15.5 MB/s, Value
  65.3/33.6 MB/s, streaming 34.2 MB/s). 59/59 unit + 85/85 conformance green.
