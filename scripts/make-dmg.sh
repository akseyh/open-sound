#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${1:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)}"

./scripts/build-app.sh

DMG="$ROOT/dist/OpenSound-$VERSION.dmg"
rm -f "$DMG"
hdiutil create -volname "OpenSound" -srcfolder "$ROOT/dist/OpenSound.app" -ov -format UDZO "$DMG"

echo "DMG: $DMG"
shasum -a 256 "$DMG"
