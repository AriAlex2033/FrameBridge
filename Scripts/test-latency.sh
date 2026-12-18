#!/bin/bash
# Usage: Scripts/test-latency.sh [30|24|50|5994|60]
#        Scripts/test-latency.sh --marker [24|30|50|5994|60] [seconds] [low|normal]
set -euo pipefail
measurement=Latency
if [[ "${1:-}" == "--marker" ]]; then
  measurement=MarkerLatency
  shift
fi
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
D=.build/field/latency
mkdir -p "$D"
for target in Hardware VirtualDesktop; do
  echo "module $target { header \"$PWD/Sources/$target/include/$target.h\" export * }" > "$D/$target.modulemap"
done
xcrun clang++ -std=c++17 -O2 -ISources/Hardware/include -c Sources/Hardware/Hardware.cpp -o "$D/Hardware.o"
xcrun clang -O2 -fobjc-arc -ISources/VirtualDesktop/include -c Sources/VirtualDesktop/VirtualDesktop.m -o "$D/Desktop.o"
sources=()
for source in Sources/FrameBridge/*.swift; do
  case "${source##*/}" in
    App.swift|Controller.swift|Panel.swift|MenuBarOptions.swift|ModeSelector.swift|ColorOptions.swift|OutputPresentation.swift|Routing.swift) continue ;;
  esac
  sources+=("$source")
done
xcrun swiftc -O -swift-version 5 -Xcc -fmodule-map-file="$D/VirtualDesktop.modulemap" \
    -Xcc -fmodule-map-file="$D/Hardware.modulemap" "${sources[@]}" "Tests/$measurement.swift" \
    "$D/Hardware.o" "$D/Desktop.o" -lc++ -framework Accelerate -framework ColorSync \
    -framework CoreImage -framework CoreMedia -framework CoreVideo -o "$D/CheckLatency"
exec "$D/CheckLatency" "$@"
