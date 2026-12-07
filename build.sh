#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="DeepSeek Pulse"
APP="$ROOT/dist/$APP_NAME.app"
STAGE_DIR="$ROOT/build/stage"
STAGE_APP="$STAGE_DIR/$APP_NAME.app"
ZIP="$ROOT/dist/$APP_NAME.zip"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")"
ZIP_VERSIONED="$ROOT/dist/$APP_NAME-$VERSION-universal.zip"
DMG="$ROOT/dist/$APP_NAME-$VERSION-universal.dmg"
BUILD="$ROOT/build"
DMG_STAGE="$BUILD/dmg-stage"
MODULE_CACHE="$BUILD/ModuleCache"
CLANG_CACHE="$BUILD/ClangCache"
BIN="$BUILD/DeepSeekPulse"
BIN_ARM="$BUILD/DeepSeekPulse-arm64"
BIN_X86="$BUILD/DeepSeekPulse-x86_64"
MODULE_CACHE_X86="$BUILD/ModuleCache-x86"
CLANG_CACHE_X86="$BUILD/ClangCache-x86"

mkdir -p "$BUILD" "$MODULE_CACHE" "$CLANG_CACHE" "$MODULE_CACHE_X86" "$CLANG_CACHE_X86" "$ROOT/dist"
rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR"

echo "Building ${APP_NAME}…"
swiftc -O -disable-sandbox \
  -target arm64-apple-macos14.0 \
  -module-cache-path "$MODULE_CACHE" \
  -Xcc -fmodules-cache-path="$CLANG_CACHE" \
  -framework AppKit -framework SwiftUI -framework Combine \
  "$ROOT"/Sources/*.swift \
  -o "$BIN_ARM"

swiftc -O -disable-sandbox \
  -target x86_64-apple-macos14.0 \
  -module-cache-path "$MODULE_CACHE_X86" \
  -Xcc -fmodules-cache-path="$CLANG_CACHE_X86" \
  -framework AppKit -framework SwiftUI -framework Combine \
  "$ROOT"/Sources/*.swift \
  -o "$BIN_X86"

lipo -create "$BIN_ARM" "$BIN_X86" -output "$BIN"

mkdir -p "$STAGE_APP/Contents/MacOS" "$STAGE_APP/Contents/Resources"
cp "$BIN" "$STAGE_APP/Contents/MacOS/DeepSeekPulse"
cp "$ROOT/Resources/Info.plist" "$STAGE_APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$STAGE_APP/Contents/Resources/AppIcon.icns"
for locale in en zh-Hans zh-Hant; do
  mkdir -p "$STAGE_APP/Contents/Resources/$locale.lproj"
  cp "$ROOT/Resources/$locale.lproj/Localizable.strings" "$STAGE_APP/Contents/Resources/$locale.lproj/Localizable.strings"
done
printf 'APPL????' > "$STAGE_APP/Contents/PkgInfo"

BUILD_ID="$(date -u +%Y%m%dT%H%M%SZ)-$(uuidgen | cut -c1-8)"
printf 'version=%s\nbuild=%s\n' "$VERSION" "$BUILD_ID" > "$STAGE_APP/Contents/Resources/build-info.txt"

signed=0
for _attempt in 1 2 3; do
  # iCloud/FileProvider can reattach FinderInfo between these commands.
  dot_clean -m "$STAGE_APP" 2>/dev/null || true
  xattr -cr "$STAGE_APP" 2>/dev/null || true
  if codesign --force --deep --sign - "$STAGE_APP"; then
    signed=1
    break
  fi
  sleep 0.3
done
if [ "$signed" -ne 1 ]; then
  echo "codesign failed" >&2
  exit 1
fi

# Replace the distributed app atomically, so a running copy can hot-reload.
if [ -e "$APP" ]; then
  rm -rf "$APP.old"
  mv "$APP" "$APP.old"
fi
mv "$STAGE_APP" "$APP"
rm -rf "$APP.old"

rm -f "$ZIP" "$ZIP_VERSIONED"
ditto -c -k --norsrc --keepParent "$APP" "$ZIP"
cp "$ZIP" "$ZIP_VERSIONED"

rm -rf "$DMG_STAGE"
mkdir -p "$DMG_STAGE"
ditto "$APP" "$DMG_STAGE/$APP_NAME.app"
ln -s /Applications "$DMG_STAGE/Applications"
cp "$ROOT/Resources/安装说明.txt" "$DMG_STAGE/安装说明.txt"

rm -f "$DMG"
# `hdiutil create -srcfolder` needs raw disk access, which sandboxed sessions
# do not have. Fall back to a user-space hybrid image + UDZO conversion.
if ! hdiutil create \
      -volname "$APP_NAME $VERSION" \
      -srcfolder "$DMG_STAGE" \
      -ov -format UDZO \
      "$DMG" >/dev/null 2>&1; then
  rm -f "$DMG"
  HYBRID="$BUILD/$APP_NAME-$VERSION-hybrid.dmg"
  rm -f "$HYBRID"
  hdiutil makehybrid \
    -o "$HYBRID" \
    -hfs \
    -hfs-volume-name "$APP_NAME $VERSION" \
    "$DMG_STAGE" >/dev/null
  hdiutil convert "$HYBRID" -format UDZO -o "$DMG" >/dev/null
  rm -f "$HYBRID"
fi
hdiutil verify "$DMG" >/dev/null

echo "App: $APP"
echo "Zip: $ZIP"
echo "Zip: $ZIP_VERSIONED"
echo "DMG: $DMG"
