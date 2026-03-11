#!/bin/zsh

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/apps/KeySpriteMac"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/麻豆Hub按键精灵.app"
SHOWCASE_APP_BUNDLE="$ROOT_DIR/麻豆Hub按键精灵.app"
LEGACY_APP_BUNDLE="$DIST_DIR/KeySpriteMac.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$DIST_DIR/AppIcon.iconset"
ICON_FILE="$APP_DIR/Support/AppIcon.icns"

pick_signing_identity() {
    if [[ -n "${KEYSPRITE_SIGNING_IDENTITY:-}" ]]; then
        printf '%s\n' "$KEYSPRITE_SIGNING_IDENTITY"
        return
    fi

    security find-identity -v -p codesigning 2>/dev/null |
        sed -n 's/.*"\(Apple Development:.*\)"/\1/p' |
        head -n 1
}

mkdir -p "$DIST_DIR"
rm -rf "$LEGACY_APP_BUNDLE"
rm -rf "$APP_BUNDLE"
rm -rf "$SHOWCASE_APP_BUNDLE"
rm -rf "$ICONSET_DIR"

pushd "$APP_DIR" > /dev/null
swift build -c release
popd > /dev/null

swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$ICON_FILE"

mkdir -p "$MACOS_DIR"
mkdir -p "$RESOURCES_DIR"
cp "$APP_DIR/.build/release/KeySpriteMac" "$MACOS_DIR/KeySpriteMac"
cp "$APP_DIR/Support/Info.plist" "$CONTENTS_DIR/Info.plist"
cp "$ICON_FILE" "$RESOURCES_DIR/AppIcon.icns"
printf "APPL????" > "$CONTENTS_DIR/PkgInfo"
chmod +x "$MACOS_DIR/KeySpriteMac"

SIGNING_IDENTITY="$(pick_signing_identity)"
if [[ -n "$SIGNING_IDENTITY" ]]; then
    codesign --force --deep --timestamp=none --sign "$SIGNING_IDENTITY" "$APP_BUNDLE"
else
    codesign --force --deep --timestamp=none --sign - "$APP_BUNDLE"
fi

cp -R "$APP_BUNDLE" "$SHOWCASE_APP_BUNDLE"

echo "$APP_BUNDLE"
