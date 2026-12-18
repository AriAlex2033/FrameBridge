#!/bin/bash
# Explicit manual invocation only. Credentials stay in the macOS Keychain.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
profile="${1:?Use Scripts/notarize.sh KEYCHAIN_PROFILE [SUBMISSION_ID]}"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
[[ "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]]
stem="FrameBridge-$version-macOS-arm64"
archive="$stem-signed.zip"
[[ ! -e "Releases/$stem.zip" && ! -e "Releases/$stem.zip.sha256" ]] || { echo "已存在正式发行包。"; exit 1; }
(cd Releases && shasum -a 256 -c "$archive.sha256")
dir="$(mktemp -d "$PWD/.build/notary.XXXXXXXX")"
app="$dir/映桥 $version/映桥.app"
ditto -xk "Releases/$archive" "$dir"
cmp Info.plist "$app/Contents/Info.plist"
codesign --verify --strict --deep -R="anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists" "$app"
if [[ -z "${2:-}" ]]; then
    # Submit only the signed application, never project files or test logs.
    ditto -c -k --norsrc --noextattr --noacl --keepParent "$app" "$dir/app.zip"
    xcrun notarytool submit "$dir/app.zip" --keychain-profile "$profile" --output-format json > "$dir/submission.json"
    id="$(plutil -extract id raw -o - "$dir/submission.json")"
else
    id="$2"
fi
[[ "$id" =~ ^[A-Fa-f0-9-]{36}$ ]]
echo "Apple submission $id"
xcrun notarytool wait "$id" --keychain-profile "$profile" --output-format json > "$dir/result.json"
if [[ "$(plutil -extract status raw -o - "$dir/result.json")" != "Accepted" ]]; then
    echo "公证未通过，详见 $dir/result.json" >&2
    exit 1
fi
xcrun stapler staple "$app"
Scripts/package.sh --stapled "$app"
