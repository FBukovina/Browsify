#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="${APP_NAME:-Browsify}"
PROJECT="${PROJECT:-$ROOT_DIR/macos/Browsify.xcodeproj}"
SCHEME="${SCHEME:-Browsify}"
CONFIGURATION="${CONFIGURATION:-Release}"
DERIVED_DATA="${DERIVED_DATA:-$ROOT_DIR/dist/DerivedData}"
OUTPUT_APP="${OUTPUT_APP:-$ROOT_DIR/dist/${APP_NAME}.app}"

mkdir -p "$ROOT_DIR/dist"

xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "generic/platform=macOS" \
  -derivedDataPath "$DERIVED_DATA" \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  ENABLE_HARDENED_RUNTIME=NO \
  build

BUILT_APP="$DERIVED_DATA/Build/Products/${CONFIGURATION}/${APP_NAME}.app"
if [[ ! -d "$BUILT_APP" ]]; then
  echo "Built app not found: $BUILT_APP" >&2
  exit 1
fi

rm -rf "$OUTPUT_APP"
cp -R "$BUILT_APP" "$OUTPUT_APP"

if [[ "$(uname -s)" == "Darwin" ]] && command -v codesign >/dev/null 2>&1; then
  codesign --force --deep --sign - "$OUTPUT_APP" >/dev/null
fi

echo "Created $OUTPUT_APP"
