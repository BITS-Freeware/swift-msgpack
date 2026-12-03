#!/bin/sh
# Run exactly what CI runs: build, then test.
#
# This is the local gate. CI (`.github/workflows/ci.yml`) runs the same
# commands, so a green `scripts/check.sh` here means a green CI.
set -eu

cd "$(dirname "$0")/.."

swift build
swift test
