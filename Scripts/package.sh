#!/bin/bash
# Keep local, Developer ID and stapled archives separate. Never replace an archive.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
release="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
[[ "$release" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]
name="映桥 $release"
stem="FrameBridge-$release-macOS-arm64"
input="Releases/映桥.app"
mode="${1:---local}"
case "$mode" in
    --local) suffix="-local" ;;
    --developer-id) suffix="-signed" ;;
    --stapled) suffix=""; input="${2:?Missing stapled app}" ;;
    *) echo "Usage: Scripts/package.sh [--local | --developer-id | --stapled path]" >&2; exit 2 ;;
esac
file="$stem$suffix.zip"
dest="$PWD/Releases/$file"
if [[ -e "$dest" || -e "$dest.sha256" ]]; then
    echo "已有同名文件 $file，请核对版本。不会覆盖已有发行文件。" >&2
    exit 1
fi
cmp Info.plist "$input/Contents/Info.plist"
[[ "$(head -1 Docs/安装与使用.txt)" == "${name}　｜　安装与使用" ]]
codesign --verify --deep --strict "$input"
dir="$(mktemp -d "$PWD/.build/package.XXXXXXXX")"
folder="$dir/$name"
mkdir "$folder"
app="$folder/映桥.app"
ditto --norsrc --noextattr --noacl "$input" "$app"
if [[ "$mode" == --developer-id ]]; then
    # Desktop Video is signed by Blackmagic, not by the app's Team ID.
    codesign --force --sign "${FRAMEBRIDGE_DEVELOPER_ID:-Developer ID Application}" \
        --options runtime --timestamp --entitlements Packaging/FrameBridge.entitlements "$app"
fi
cp Docs/安装与使用.txt "$folder/$name 安装与使用.txt"
cp LICENSE NOTICE.md "$folder/"
ditto -c -k --norsrc --noextattr --noacl --keepParent "$folder" "$dir/package.zip"
ditto -xk "$dir/package.zip" "$dir/validate"
app="$dir/validate/$name/映桥.app"
codesign --verify --deep --strict "$app"
if [[ "$mode" != --local ]]; then
    codesign --verify --strict -R="anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists" "$app"
    meta="$(codesign -dvvv "$app" 2>&1)"
    grep -q '^Timestamp=' <<< "$meta"
    grep -q 'flags=.*runtime' <<< "$meta"
fi
if [[ "$mode" == --stapled ]]; then
    xcrun stapler validate "$app"
    spctl --assess --type execute --verbose "$app"
fi
cmp Info.plist "$app/Contents/Info.plist"
xcrun lipo -verify_arch arm64 "$app/Contents/MacOS/FrameBridge"
cmp "$dir/validate/$name/$name 安装与使用.txt" Docs/安装与使用.txt
for f in LICENSE NOTICE.md; do cmp "$dir/validate/$name/$f" "$f"; done
diff -rq -x '*.pdf' -x '*.icns' -x .DS_Store Resources "$app/Contents/Resources"
for f in AppIcon.icns MonitorTemplate.pdf MonitorLiveTemplate.pdf; do cmp "Design/$f" "$app/Contents/Resources/$f"; done
ln "$dir/package.zip" "$dest"
(cd Releases && shasum -a 256 "$file" > "$dir/checksum" && ln "$dir/checksum" "$file.sha256" && shasum -a 256 -c "$file.sha256")
