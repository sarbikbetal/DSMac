#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="DSMac"
VERSION="${VERSION:-0.1.0}"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
DMG_PATH="$ROOT_DIR/build/${DMG_NAME}"
STAGING_DIR="$ROOT_DIR/build/dmg-staging"
BUNDLE_DIR="$ROOT_DIR/build/${APP_NAME}.app"

# 1. Build universal DSMac.app bundle
VERSION="$VERSION" "$ROOT_DIR/scripts/bundle-app.sh"

# 2. Stage DSMac.app + /Applications drag-and-drop symlink
echo "Staging DMG contents..."
rm -rf "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$STAGING_DIR"
cp -R "$BUNDLE_DIR" "$STAGING_DIR/${APP_NAME}.app"
ln -s /Applications "$STAGING_DIR/Applications"

# 3. Create compressed read-only UDZO disk image
echo "Creating ${DMG_PATH}..."
hdiutil create \
    -volname "${APP_NAME}" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "$DMG_PATH"

rm -rf "$STAGING_DIR"

echo ""
echo "Successfully built DMG:"
echo "  $DMG_PATH"
shasum -a 256 "$DMG_PATH"
