#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${1:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)}"

if [ "${SKIP_BUILD:-0}" != "1" ]; then
  ./scripts/build-app.sh
fi

DMG="$ROOT/dist/OpenSound-$VERSION.dmg"
STAGE="$ROOT/.build/dmg-stage"

rm -f "$DMG"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -R "$ROOT/dist/OpenSound.app" "$STAGE/OpenSound.app"
# Finder'ın "Uygulamalar klasörüne sürükle" görünümü için gerekli hedef
ln -s /Applications "$STAGE/Applications"

hdiutil create -volname "OpenSound" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
rm -rf "$STAGE"

echo "DMG: $DMG"
shasum -a 256 "$DMG"
