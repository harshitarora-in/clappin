#!/bin/bash
# Builds Clappin and assembles build/Clappin.app (ad-hoc signed unless CODESIGN_IDENTITY is set).
# Usage: scripts/build_app.sh [debug|release]   then: open build/Clappin.app
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-debug}"
APP="build/Clappin.app"
IDENTITY="${CODESIGN_IDENTITY:--}"   # "-" = ad-hoc
KEYCHAIN_ARGS=()

# A stable local identity keeps macOS permission grants (Input Monitoring etc.) valid across rebuilds.
# Created once by scripts/setup_signing.sh. Falls back to ad-hoc signing if it's missing.
LOCAL_KC="$HOME/.clappin-signing/clappin.keychain-db"
if [ "$IDENTITY" = "-" ] && [ -f "$LOCAL_KC" ]; then
  security unlock-keychain -p clappin "$LOCAL_KC" 2>/dev/null || true
  HASH="$(security find-identity -p codesigning "$LOCAL_KC" | awk '/Clappin Local Signing/ {print $2; exit}')"
  if [ -n "$HASH" ]; then IDENTITY="$HASH"; KEYCHAIN_ARGS=(--keychain "$LOCAL_KC"); fi
fi

swift build -c "$CONFIG"
BIN="$(swift build -c "$CONFIG" --show-bin-path)/Clappin"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Clappin"
cp -R Resources/Images "$APP/Contents/Resources/Images"
cp -R Resources/Fonts "$APP/Contents/Resources/Fonts"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Support/Info.plist "$APP/Contents/Info.plist"

codesign --force --deep --sign "$IDENTITY" ${KEYCHAIN_ARGS[@]+"${KEYCHAIN_ARGS[@]}"} --options runtime \
  --entitlements Support/Clappin.entitlements "$APP"
echo "Built $APP (signed with: $IDENTITY)"
