#!/bin/bash
set -euo pipefail
app="${1:-dist/BlueBird Warble.app}"
codesign --verify --deep --strict "$app"
audio_key=com.apple.security.device.audio-input
if ! codesign -d --entitlements - --xml "$app" 2>/dev/null | python3 -c 'import sys, plistlib; sys.exit(plistlib.loads(sys.stdin.buffer.read()).get(sys.argv[1]) is not True)' "$audio_key" 2>/dev/null; then
    echo "Fehlende Mikrofonberechtigung in der Warble-Signatur" >&2
    exit 1
fi
for helper in diktat-engine llama-mtmd-cli whisper-cli; do
    entitlements=$(codesign -d --entitlements - --xml "$app/Contents/MacOS/$helper" 2>/dev/null)
    if [[ "$entitlements" == *"$audio_key"* ]]; then
        echo "Unnötige Mikrofonberechtigung für $helper" >&2
        exit 1
    fi
done
