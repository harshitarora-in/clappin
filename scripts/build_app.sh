#!/bin/bash
# Builds Clappin and assembles build/Clappin.app (ad-hoc signed unless CODESIGN_IDENTITY is set).
# Usage: scripts/build_app.sh [debug|release]   then: open build/Clappin.app
# A release build never contains keys. Share only that one: APP_DIR=build/release/Clappin.app scripts/build_app.sh release
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-debug}"
APP="${APP_DIR:-build/Clappin.app}"   # APP_DIR=build/release/Clappin.app builds somewhere else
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

# UNIVERSAL=1 builds for both Apple Silicon and Intel Macs, which is what you want for a build you hand to others.
ARCHS=()
if [ "${UNIVERSAL:-0}" = "1" ]; then ARCHS=(--arch arm64 --arch x86_64); fi
swift build -c "$CONFIG" ${ARCHS[@]+"${ARCHS[@]}"}
BIN="$(swift build -c "$CONFIG" ${ARCHS[@]+"${ARCHS[@]}"} --show-bin-path)/Clappin"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Clappin"
cp -R Resources/Images "$APP/Contents/Resources/Images"
cp -R Resources/Fonts "$APP/Contents/Resources/Fonts"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/Sounds/clap.wav "$APP/Contents/Resources/clap.wav"
cp Support/Info.plist "$APP/Contents/Info.plist"
# Stamp this build with its time (yyyyMMdd.HHmm). Clappin shows it in the sidebar and Settings.
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(date +%Y%m%d.%H%M)" "$APP/Contents/Info.plist"

# Local keys from .env.local go only into debug builds on this Mac. Release builds never get them.
if [ "$CONFIG" = "debug" ] && [ -f .env.local ]; then
  cp .env.local "$APP/Contents/Resources/dev.env"
fi

codesign --force --deep --sign "$IDENTITY" ${KEYCHAIN_ARGS[@]+"${KEYCHAIN_ARGS[@]}"} --options runtime \
  --entitlements Support/Clappin.entitlements "$APP"
echo "Built $APP (signed with: $IDENTITY)"
