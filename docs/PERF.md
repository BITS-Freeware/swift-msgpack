# Performance

M6 benchmark: encode and decode a single generated document and report
throughput. The document is a stream of `Record` values (a map with integer,
string, float, bool, array, nested map, timestamp-ext and bin fields), sized to
a target (10 MB by default).

Run it:

```sh
scripts/benchmark.sh            # full 10 MB document
scripts/benchmark.sh 1000000    # ~1 MB quick run (used by scripts/check.sh)
```

## Numbers

Recorded 2026-12-04 on Apple silicon (arm64e), macOS 27.2.1, Swift 6.4.2,
debug build. Throughput is document bytes per second; higher is better.

| Workload          | 10 MB document |
|-------------------|---------------:|
| Codable encode    | 24.1 MB/s      |
| Codable decode    | 15.5 MB/s      |
| Value encode      | 65.3 MB/s      |
| Value decode      | 33.6 MB/s      |
| Streaming decode  | 34.2 MB/s      |

The raw `Value` API is faster than the `Codable` API because it skips key
reflection and the coding-key machinery. Streaming decode matches the one-shot
`Value` decode, confirming the incremental path adds no per-byte overhead.

These are single-run, debug-build figures on one machine; treat them as a
relative comparison, not an absolute guarantee.
