#!/bin/sh
# Run exactly what CI runs: build, then test.
#
# This is the local gate. CI (`.github/workflows/ci.yml`) runs the same
# commands, so a green `scripts/check.sh` here means a green CI.
set -eu

cd "$(dirname "$0")/.."

swift build
# The fuzz test defaults to 100,000 inputs (the full mode). CI and the local
# gate run a 5,000-input subset so the suite stays fast; the full 100,000
# mode is what the M4 "Done when" line verifies.
MP_FUZZ_COUNT=5000 swift test
# Quick benchmark (M6): a ~1 MB document keeps the gate fast. The full 10 MB
# run is what scripts/benchmark.sh and docs/PERF.md use.
scripts/benchmark.sh 1000000
