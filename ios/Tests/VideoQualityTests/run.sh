#!/bin/sh
# Compiles the pure VideoQualitySupport helper with the assertion harness and runs it on the host.
set -e
here=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d)
swiftc -o "$out/videoquality-tests" "$here/../../Sources/VideoRecorder/VideoQualitySupport.swift" "$here/main.swift"
"$out/videoquality-tests"
