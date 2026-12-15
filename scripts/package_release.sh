#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${1:-1.0.0}"
APP_NAME="VimKey"
DIST_DIR="$ROOT_DIR/dist"
BUNDLE_DIR="$DIST_DIR/$APP_NAME.app"
BASE_NAME="${APP_NAME}-v${VERSION}-macOS-universal"
ZIP_PATH="$DIST_DIR/${BASE_NAME}.zip"
DMG_PATH="$DIST_DIR/${BASE_NAME}.dmg"
CHECKSUM_PATH="$DIST_DIR/SHA256SUMS.txt"
DMG_STAGE="$ROOT_DIR/.build/dmg_stage"

echo "==> Step 1/5: Running unit tests..."
"$ROOT_DIR/scripts/run_tests.sh"

echo "==> Step 2/5: Building Universal Binary (arm64 + x86_64) v${VERSION}..."
APP_VERSION="$VERSION" "$ROOT_DIR/scripts/build_app.sh" --universal

echo "==> Step 3/5: Verifying app bundle..."
plutil -lint "$BUNDLE_DIR/Contents/Info.plist"
codesign --verify --deep --strict "$BUNDLE_DIR"
lipo -info "$BUNDLE_DIR/Contents/MacOS/$APP_NAME"

echo "==> Step 4/5: Creating ZIP archive ($ZIP_PATH)..."
rm -f "$ZIP_PATH"
ditto -c -k --sequesterRsrc --keepParent "$BUNDLE_DIR" "$ZIP_PATH"

echo "==> Step 5/5: Creating DMG installer ($DMG_PATH)..."
rm -rf "$DMG_STAGE" "$DMG_PATH"
mkdir -p "$DMG_STAGE"
cp -R "$BUNDLE_DIR" "$DMG_STAGE/$APP_NAME.app"
ln -s /Applications "$DMG_STAGE/Applications"

hdiutil create \
  -volname "$APP_NAME $VERSION" \
  -srcfolder "$DMG_STAGE" \
  -ov \
  -format UDZO \
  -imagekey zlib-level=9 \
  "$DMG_PATH"

hdiutil verify "$DMG_PATH"
rm -rf "$DMG_STAGE"

echo "==> Generating SHA-256 checksums..."
(
  cd "$DIST_DIR"
  shasum -a 256 "$(basename "$DMG_PATH")" "$(basename "$ZIP_PATH")" > "$CHECKSUM_PATH"
)

echo ""
echo "==> Release artifacts ready:"
ls -lh "$DMG_PATH" "$ZIP_PATH" "$CHECKSUM_PATH"
echo ""
cat "$CHECKSUM_PATH"
