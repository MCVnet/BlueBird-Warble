#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
base="${1:-Runtime}"
suite=Suite
mkdir -p .build/cache dist
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
for module in SuiteCore SuiteDesign; do
    swiftc -O -I .build -emit-module -emit-library -static -module-name "$module" -emit-module-path ".build/$module.swiftmodule" "$suite/$module/"*.swift -o ".build/lib$module.a"
done
swiftc -O -swift-version 5 -parse-as-library -I .build -L .build -lSuiteDesign -lSuiteCore src/*.swift -o .build/BlueBirdWarble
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
codesign --force --deep --sign "${BLUEBIRD_SIGN_IDENTITY:-${identity:--}}" "$app"
codesign --verify --deep --strict "$app"
