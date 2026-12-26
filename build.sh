#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
base="${1:-Runtime}"
suite=Suite
mkdir -p .build/cache dist
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
for module in SuiteCore SuiteDesign; do
    swiftc -target arm64-apple-macosx27.2 -O -I .build -emit-module -emit-library -static -module-name "$module" -emit-module-path ".build/$module.swiftmodule" "$suite/$module/"*.swift -o ".build/lib$module.a"
done
swiftc -target arm64-apple-macosx27.2 -O -swift-version 5 -parse-as-library -I .build -L .build -lSuiteDesign -lSuiteCore src/*.swift -o .build/BlueBirdWarble
app="${OUTPUT_DIR:-dist}/BlueBird Warble.app"
mkdir -p "$app/Contents/MacOS"
ditto "$base/Resources" "$app/Contents/Resources"
install -m 644 Resources/AppIcon.icns "$app/Contents/Resources/WarbleAppIcon.icns"
install -m 644 Resources/MenuIcon.png "$app/Contents/Resources/MenuIcon.png"
for helper in diktat-engine llama-mtmd-cli whisper-cli; do
    cp "$base/MacOS/$helper" "$app/Contents/MacOS/"
done
cp Info.plist "$app/Contents/"
install -m 755 .build/BlueBirdWarble "$app/Contents/MacOS/"
identity=$(security find-identity -p codesigning 2>/dev/null | awk '/"BlueBird Warble Local Signing"/ { print $2; exit }' || true)
identity="${BLUEBIRD_SIGN_IDENTITY:-${identity:--}}"
# Only the main process records audio. Never propagate its entitlements to helpers.
for helper in diktat-engine llama-mtmd-cli whisper-cli; do
    codesign --force --options runtime --sign "$identity" "$app/Contents/MacOS/$helper"
done
codesign --force --options runtime --entitlements Warble.entitlements --sign "$identity" "$app"
./Tools/check-audio.sh "$app"
