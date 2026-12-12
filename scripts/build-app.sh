#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIGURATION="${CONFIGURATION:-release}"
APP_NAME="Postbar"
RELEASES="$ROOT/releases"
APP="$RELEASES/$APP_NAME.app"

cd "$ROOT"
echo "Building $APP_NAME ($CONFIGURATION)…"
swift build -c "$CONFIGURATION" --product "$APP_NAME"
BIN_DIR="$(swift build -c "$CONFIGURATION" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
    cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

IDENTITY="${POSTBAR_SIGNING_IDENTITY:-}"
if [ -z "$IDENTITY" ] && security find-identity -v -p codesigning 2>/dev/null | grep -q "Postbar Local Signing"; then
    IDENTITY="Postbar Local Signing"
fi
IDENTITY="${IDENTITY:--}"

codesign --force --sign "$IDENTITY" "$APP" >/dev/null
echo "Built $APP"
