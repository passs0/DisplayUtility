#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Display Utility"
BIN_NAME="DisplayUtility"
APP_BUNDLE="$ROOT_DIR/dist/${APP_NAME}.app"

cd "$ROOT_DIR"

swift build -c release \
    -Xswiftc -Osize \
    -Xlinker -dead_strip

BIN_PATH="$(swift build -c release --show-bin-path)/${BIN_NAME}"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/${BIN_NAME}"
strip -rSTx "$APP_BUNDLE/Contents/MacOS/${BIN_NAME}"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
codesign --force --sign - "$APP_BUNDLE"

echo "Built $APP_BUNDLE"
