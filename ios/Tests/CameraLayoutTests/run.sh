#!/bin/sh
# Compiles the pure CameraLayout helper with the assertion harness and runs it on the host.
set -e
here=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d)
swiftc -o "$out/cameralayout-tests" "$here/../../Sources/VideoRecorder/CameraLayout.swift" "$here/main.swift"
"$out/cameralayout-tests"
