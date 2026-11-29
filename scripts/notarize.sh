#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${1:-$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)}"
IDENTITY="${SIGN_IDENTITY:?SIGN_IDENTITY ayarla, örn: Developer ID Application: Ad Soyad (TEAMID)}"
PROFILE="${NOTARY_PROFILE:-OpenSound}"

APP="$ROOT/dist/OpenSound.app"
DMG="$ROOT/dist/OpenSound-$VERSION.dmg"
ZIP="$ROOT/dist/OpenSound-$VERSION-for-notarization.zip"

echo "==> 1. Uygulama Developer ID + hardened runtime ile imzalanıyor"
SIGN_IDENTITY="$IDENTITY" ./scripts/build-app.sh
codesign --verify --deep --strict --verbose=2 "$APP"

echo "==> 2. Uygulama notarize ediliyor ve ticket staple ediliyor"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"
rm -f "$ZIP"

echo "==> 3. DMG oluşturuluyor (Applications bağlantısı dahil)"
SKIP_BUILD=1 ./scripts/make-dmg.sh "$VERSION"

echo "==> 4. DMG imzalanıyor, notarize ediliyor ve staple ediliyor"
codesign --force --sign "$IDENTITY" --timestamp "$DMG"
xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$DMG"
xcrun stapler validate "$DMG"

echo "==> 5. Son doğrulama"
spctl -a -vv -t exec "$APP"
spctl -a -vv -t install "$DMG"
shasum -a 256 "$DMG"

echo "Notarize DMG hazır: $DMG"
