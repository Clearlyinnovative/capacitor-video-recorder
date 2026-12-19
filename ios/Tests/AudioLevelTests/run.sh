#!/bin/sh
# Compiles the pure AudioLevel helper with the assertion harness and runs it on the host.
set -e
here=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d)
swiftc -o "$out/audiolevel-tests" "$here/../../Sources/VideoRecorder/AudioLevel.swift" "$here/main.swift"
"$out/audiolevel-tests"
