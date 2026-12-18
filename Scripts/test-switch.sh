#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
D=.build/field
mkdir -p "$D"
for target in Hardware VirtualDesktop; do
  echo "module $target { header \"$PWD/Sources/$target/include/$target.h\" export * }" > "$D/$target.modulemap"
done
xcrun clang++ -std=c++17 -O2 -ISources/Hardware/include -c Sources/Hardware/Hardware.cpp -o "$D/Hardware.o"
xcrun clang -O2 -fobjc-arc -ISources/VirtualDesktop/include -c Sources/VirtualDesktop/VirtualDesktop.m -o "$D/Desktop.o"
xcrun swiftc -O -swift-version 5 -Xcc -fmodule-map-file="$D/VirtualDesktop.modulemap" -Xcc -fmodule-map-file="$D/Hardware.modulemap" \
    Sources/FrameBridge/{Arrangement,Mirror,DisplayICC,DisplayColor}.swift Sources/FrameBridge/Localization*.swift Sources/FrameBridge/{DesktopSource,Routing,OutputPresentation,LatencyClock,Controller}.swift Tests/Integration.swift "$D/Hardware.o" "$D/Desktop.o" -lc++ -framework Accelerate -framework ColorSync -framework CoreImage -o "$D/CheckHandoff"
exec "$D/CheckHandoff" "$@"
