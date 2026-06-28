#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DERIVED_DATA="$ROOT_DIR/build/DerivedData"
APP_SOURCE="$DERIVED_DATA/Build/Products/Release/TouchFrame.app"
DIST_DIR="$ROOT_DIR/dist"
APP_DEST="$DIST_DIR/TouchFrame.app"
DMG_DEST="$DIST_DIR/TouchFrame-unsigned.dmg"

cd "$ROOT_DIR"

DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode-beta.app/Contents/Developer}" \
xcodebuild \
  -project TouchFrame.xcodeproj \
  -scheme TouchFrame \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGNING_ALLOWED=NO \
  build

rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"

ditto "$APP_SOURCE" "$APP_DEST"
codesign --force --deep --sign - "$APP_DEST"

hdiutil create \
  -volname "TouchFrame" \
  -srcfolder "$APP_DEST" \
  -ov \
  -format UDZO \
  "$DMG_DEST"

echo "Created $DMG_DEST"
