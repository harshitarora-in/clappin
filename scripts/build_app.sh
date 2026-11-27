#!/bin/bash
# Builds Clappin and assembles build/Clappin.app (ad-hoc signed unless CODESIGN_IDENTITY is set).
# Usage: scripts/build_app.sh [debug|release]   then: open build/Clappin.app
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-debug}"
APP="build/Clappin.app"
IDENTITY="${CODESIGN_IDENTITY:--}"   # "-" = ad-hoc

swift build -c "$CONFIG"
BIN="$(swift build -c "$CONFIG" --show-bin-path)/Clappin"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Clappin"
cp -R Resources/Images "$APP/Contents/Resources/Images"
cp -R Resources/Fonts "$APP/Contents/Resources/Fonts"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Support/Info.plist "$APP/Contents/Info.plist"

codesign --force --deep --sign "$IDENTITY" --options runtime \
  --entitlements Support/Clappin.entitlements "$APP"
echo "Built $APP (signed with: $IDENTITY)"
