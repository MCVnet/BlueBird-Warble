#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
name="BlueBird-Warble-$version-macos-arm64.dmg"
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
mkdir -p dist
OUTPUT_DIR="$stage" BLUEBIRD_SIGN_IDENTITY="${BLUEBIRD_SIGN_IDENTITY:--}" ./build.sh "${1:-Runtime}"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -format UDZO -volname "BlueBird Warble $version" -srcfolder "$stage" "dist/$name"
cd dist
hdiutil verify "$name"
shasum -a 256 "$name" > SHA256SUMS.txt
