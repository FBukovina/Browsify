#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="${APP_NAME:-Browsify}"
EXECUTABLE_NAME="${EXECUTABLE_NAME:-Browsify}"
BUNDLE_ID="${BUNDLE_ID:-com.filipbukovina.browsify}"
MIN_MACOS_VERSION="${MIN_MACOS_VERSION:-12.0}"
VERSION="${VERSION:-$(awk -F ' = ' '/^version = / { gsub(/"/, "", $2); print $2; exit }' "$ROOT_DIR/Cargo.toml")}"
OUTPUT_APP="${OUTPUT_APP:-$ROOT_DIR/dist/${APP_NAME}.app}"
ICON_PATH="${ICON_PATH:-$ROOT_DIR/packaging/macos/${APP_NAME}.icns}"

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <path-to-compiled-binary>" >&2
  exit 1
fi

BINARY_PATH="$1"

if [[ ! -f "$BINARY_PATH" ]]; then
  echo "Binary not found: $BINARY_PATH" >&2
  exit 1
fi

CONTENTS_DIR="$OUTPUT_APP/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$OUTPUT_APP"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BINARY_PATH" "$MACOS_DIR/$EXECUTABLE_NAME"
chmod 755 "$MACOS_DIR/$EXECUTABLE_NAME"

if [[ -f "$ICON_PATH" ]]; then
  cp "$ICON_PATH" "$RESOURCES_DIR/${APP_NAME}.icns"
  ICON_PLIST_LINE="  <key>CFBundleIconFile</key>
  <string>${APP_NAME}.icns</string>"
else
  ICON_PLIST_LINE=""
fi

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleExecutable</key>
  <string>${EXECUTABLE_NAME}</string>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${VERSION}</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key>
  <string>${MIN_MACOS_VERSION}</string>
  <key>NSHighResolutionCapable</key>
  <true/>
${ICON_PLIST_LINE}
</dict>
</plist>
EOF

touch "$OUTPUT_APP"

if [[ "$(uname -s)" == "Darwin" ]] && command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$OUTPUT_APP" >/dev/null
fi

echo "Created $OUTPUT_APP"
