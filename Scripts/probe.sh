#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build/field
xcrun clang++ -O2 -std=c++17 -ISources/Hardware/include Sources/Hardware/Hardware.cpp Sources/Probe/main.cpp -framework CoreFoundation -framework Accelerate -framework CoreVideo -o .build/field/Probe
exec .build/field/Probe "$@"
