#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="VimKey"
BUILD_DIR="$ROOT_DIR/.build/release"
BUNDLE_DIR="$ROOT_DIR/dist/$APP_NAME.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
SDK_PATH="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx14.0"

mkdir -p "$BUILD_DIR"

# Auto-workaround for macOS CommandLineTools duplicate SwiftBridging modulemap bug
VFS_FLAGS=()
CLT_SWIFT_INC="/Library/Developer/CommandLineTools/usr/include/swift"
if [[ -f "$CLT_SWIFT_INC/module.modulemap" && -f "$CLT_SWIFT_INC/bridging.modulemap" ]]; then
  : > "$BUILD_DIR/empty.modulemap"
  cat > "$BUILD_DIR/clt_fix.yaml" <<EOF
version: 0
roots:
  - name: "$CLT_SWIFT_INC"
    type: directory
    contents:
      - name: "module.modulemap"
        type: file
        external-contents: "$BUILD_DIR/empty.modulemap"
EOF
  VFS_FLAGS=(-vfsoverlay "$BUILD_DIR/clt_fix.yaml")
fi

echo "==> Compiling VimKeyCore static library ($TARGET, release)..."
swiftc "${VFS_FLAGS[@]}" \
  -O \
  -parse-as-library \
  -static \
  -emit-library \
  -emit-module \
  -module-name VimKeyCore \
  -target "$TARGET" \
  -sdk "$SDK_PATH" \
  "$ROOT_DIR"/Sources/VimKeyCore/*.swift \
  -o "$BUILD_DIR/libVimKeyCore.a" \
  -emit-module-path "$BUILD_DIR/VimKeyCore.swiftmodule"

echo "==> Compiling standalone VimKeyApp executable ($TARGET, release)..."
swiftc "${VFS_FLAGS[@]}" \
  -O \
  -parse-as-library \
  -target "$TARGET" \
  -sdk "$SDK_PATH" \
  -I "$BUILD_DIR" \
  "$ROOT_DIR"/Sources/VimKeyApp/*.swift \
  "$ROOT_DIR"/Sources/VimKeyApp/System/*.swift \
  "$ROOT_DIR"/Sources/VimKeyApp/State/*.swift \
  "$ROOT_DIR"/Sources/VimKeyApp/UI/*.swift \
  "$BUILD_DIR/libVimKeyCore.a" \
  -framework AppKit \
  -framework SwiftUI \
  -framework Carbon \
  -framework ApplicationServices \
  -o "$BUILD_DIR/$APP_NAME"

echo "==> Packaging $BUNDLE_DIR..."
rm -rf "$BUNDLE_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BUILD_DIR/$APP_NAME" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

# Generate native macOS AppIcon.icns if generator script exists
if [[ -f "$ROOT_DIR/scripts/generate_icon.swift" ]]; then
  echo "==> Generating macOS AppIcon.icns..."
  ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
  rm -rf "$ICONSET_DIR"
  mkdir -p "$ICONSET_DIR"
  swiftc "${VFS_FLAGS[@]}" -O -target "$TARGET" -sdk "$SDK_PATH" -framework AppKit \
    "$ROOT_DIR/scripts/generate_icon.swift" -o "$BUILD_DIR/generate_icon"
  "$BUILD_DIR/generate_icon" "$ICONSET_DIR"
  if ! iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns" 2>/dev/null; then
    sips -s format icns "$ICONSET_DIR/icon_512x512@2x.png" --out "$RESOURCES_DIR/AppIcon.icns" >/dev/null
  fi
fi

cat > "$CONTENTS_DIR/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>VimKey</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.vimkey.companion</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>VimKey</string>
    <key>CFBundleDisplayName</key>
    <string>VimKey</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

SIGN_ID="${VIMKEY_SIGN_IDENTITY:--}"
echo "==> Signing $BUNDLE_DIR (identity: $SIGN_ID)..."
codesign --force --deep --sign "$SIGN_ID" "$BUNDLE_DIR"

echo "==> Build succeeded! Bundle created at:"
echo "    $BUNDLE_DIR"
