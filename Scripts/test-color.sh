#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
D=.build/field
mkdir -p "$D"
echo "module VirtualDesktop { header \"$PWD/Sources/VirtualDesktop/include/VirtualDesktop.h\" export * }" > "$D/VirtualDesktop.modulemap"
xcrun clang -O2 -fobjc-arc -ISources/VirtualDesktop/include -c Sources/VirtualDesktop/VirtualDesktop.m -o "$D/Desktop.o"
xcrun swiftc -swift-version 5 -Xcc -fmodule-map-file="$D/VirtualDesktop.modulemap" \
    Sources/FrameBridge/{Arrangement,Mirror,DisplayICC,DisplayColor,DesktopSource}.swift Tests/LiveColor.swift "$D/Desktop.o" -framework ColorSync -framework CoreImage -o "$D/LiveColor"
exec "$D/LiveColor"
