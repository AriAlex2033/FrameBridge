#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcrun swift build -c release --product FrameBridge
bin="$(xcrun swift build -c release --show-bin-path)"
# Release filenames declare arm64. Fail before touching any existing output.
xcrun lipo "$bin/FrameBridge" -verify_arch arm64
dest="$PWD/Releases"
mkdir -p "$dest"
staging="$(mktemp -d "$PWD/.build/bundle.XXXXXXXX")"
app="$staging/映桥.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
cp "$bin/FrameBridge" "$app/Contents/MacOS/"
cp Design/{AppIcon.icns,MonitorTemplate.pdf,MonitorLiveTemplate.pdf} "$app/Contents/Resources/"
cp -R Resources/*.lproj "$app/Contents/Resources/"
# Strip the debug map containing local source paths before signing the copy.
xcrun strip -S "$app/Contents/MacOS/FrameBridge"
codesign --force --sign "${FRAMEBRIDGE_SIGN_ID:--}" --timestamp=none "$app"
codesign --verify --strict "$app"
ditto -c -k --norsrc --noextattr --noacl --keepParent "$app" "$dest/FrameBridge-arm64.zip"
if [ -d "$dest/映桥.app" ]; then mv "$dest/映桥.app" "$staging/previous.app"; fi
mv "$app" "$dest/映桥.app"
echo "$dest/映桥.app"
