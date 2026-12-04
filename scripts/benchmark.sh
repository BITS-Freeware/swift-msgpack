#!/bin/sh
# Build and run the M6 performance benchmark, which encodes and decodes a
# generated document and prints throughput.
#
# By default it uses the full 10 MB document. Pass a target size in bytes as
# the first argument for a smaller, faster run:
#   scripts/benchmark.sh 1000000   # ~1 MB
set -eu

cd "$(dirname "$0")/.."

swift build --target MessagePackBenchmark
swift run --skip-build MessagePackBenchmark "$@"
