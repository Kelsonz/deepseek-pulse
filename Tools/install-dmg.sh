#!/bin/bash
# Install / replace DeepSeek Pulse from a mounted DMG.
#
# Usage:
#   bash install-dmg.sh "/path/to/DeepSeek Pulse-1.8.4-universal.dmg"
#
# Optional environment overrides:
#   PULSE_INSTALL_DIR=/Applications   destination directory
#   PULSE_NO_LAUNCH=1                 do not launch after installing (tests)
set -euo pipefail

APP_NAME="DeepSeek Pulse"
DMG="${1:-}"

if [ -z "$DMG" ] || [ ! -f "$DMG" ]; then
    echo "usage: $0 <DeepSeek Pulse-*-universal.dmg>" >&2
    exit 2
fi

MOUNT="$(mktemp -d "${TMPDIR:-/tmp}/pulse-dmg.XXXXXX")"
cleanup() {
    hdiutil detach "$MOUNT" >/dev/null 2>&1 || true
    rmdir "$MOUNT" 2>/dev/null || true
}
trap cleanup EXIT

echo "==> mounting: $DMG"
hdiutil attach "$DMG" -readonly -nobrowse -mountpoint "$MOUNT" >/dev/null
SRC="$MOUNT/$APP_NAME.app"
if [ ! -d "$SRC" ]; then
    echo "error: $APP_NAME.app not found inside the image" >&2
    exit 1
fi

DEST_DIR="${PULSE_INSTALL_DIR:-/Applications}"
if [ ! -w "$DEST_DIR" ]; then
    if [ "$DEST_DIR" = "/Applications" ]; then
        DEST_DIR="$HOME/Applications"
        mkdir -p "$DEST_DIR"
    else
        echo "error: $DEST_DIR is not writable" >&2
        exit 1
    fi
fi
DEST="$DEST_DIR/$APP_NAME.app"

echo "==> quitting running copy"
pkill -f "$APP_NAME.app/Contents/MacOS/DeepSeekPulse" 2>/dev/null || true
for _ in $(seq 1 20); do
    if ! pgrep -f "$APP_NAME.app/Contents/MacOS/DeepSeekPulse" >/dev/null 2>&1; then
        break
    fi
    sleep 0.2
done

NEW="$DEST.new.$$"
rm -rf "$NEW"
echo "==> copying to: $DEST"
ditto "$SRC" "$NEW"
xattr -dr com.apple.quarantine "$NEW" 2>/dev/null || true
if ! codesign --verify --deep "$NEW" >/dev/null 2>&1; then
    echo "warning: codesign verification failed (ad-hoc build?)" >&2
fi

rm -rf "$DEST"
mv "$NEW" "$DEST"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
    "$DEST/Contents/Info.plist" 2>/dev/null || echo unknown)"
echo "==> installed DeepSeek Pulse $VERSION at $DEST"

if [ "${PULSE_NO_LAUNCH:-0}" != "1" ]; then
    open "$DEST"
fi
echo "done"
