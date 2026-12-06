#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="DSMac"
VERSION="${VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
UNIVERSAL="${UNIVERSAL:-1}"

BUNDLE_DIR="$ROOT_DIR/build/${APP_NAME}.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$ROOT_DIR/build/AppIcon.iconset"

cd "$ROOT_DIR"

ARCH_FLAGS=()
if [[ "$UNIVERSAL" == "1" ]]; then
    echo "Building ${APP_NAME} ${VERSION} (Universal: arm64 + x86_64, release)..."
    ARCH_FLAGS=(--arch arm64 --arch x86_64)
else
    echo "Building ${APP_NAME} ${VERSION} (host arch, release)..."
fi

swift build -c release --disable-sandbox "${ARCH_FLAGS[@]}" --product "$APP_NAME"
BIN_PATH="$(swift build -c release --disable-sandbox "${ARCH_FLAGS[@]}" --show-bin-path)/${APP_NAME}"

rm -rf "$BUNDLE_DIR" "$ICONSET_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"

echo "Generating macOS app icon (AppIcon.icns)..."
swift "$ROOT_DIR/scripts/generate-icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>DSMac</string>
    <key>CFBundleExecutable</key>
    <string>DSMac</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.sarbik.DSMac</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>DSMac</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
echo "Code signing ${BUNDLE_DIR} (identity: ${SIGN_IDENTITY})..."
codesign --force --deep --sign "$SIGN_IDENTITY" "$BUNDLE_DIR"

echo "Built: $BUNDLE_DIR"
lipo -info "$MACOS_DIR/$APP_NAME"
