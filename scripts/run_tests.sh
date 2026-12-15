#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/.build/test"
SDK_PATH="$(xcrun --show-sdk-path)"
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx14.0"

mkdir -p "$BUILD_DIR"

VFS_FLAGS=()
DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
CLT_SWIFT_INC="/Library/Developer/CommandLineTools/usr/include/swift"
if [[ "$DEV_DIR" == "/Library/Developer/CommandLineTools"* && -f "$CLT_SWIFT_INC/module.modulemap" && -f "$CLT_SWIFT_INC/bridging.modulemap" ]]; then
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

echo "==> Compiling VimKeyCore test runner..."
swiftc ${VFS_FLAGS[@]+"${VFS_FLAGS[@]}"} \
  -parse-as-library \
  -target "$TARGET" \
  -sdk "$SDK_PATH" \
  "$ROOT_DIR"/Sources/VimKeyCore/*.swift \
  "$ROOT_DIR"/Tests/VimKeyCoreTests/VimGrammarEngineTests.swift \
  -o "$BUILD_DIR/VimKeyCoreTestRunner"

echo "==> Running VimKeyCore tests..."
"$BUILD_DIR/VimKeyCoreTestRunner"
