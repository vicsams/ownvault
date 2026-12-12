#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/Scripts/env.sh"

APP_NAME="OwnVault"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
UNSIGNED=false
EXTRA_BUILD_ARGS=()

for arg in "$@"; do
  case "$arg" in
    --unsigned) UNSIGNED=true ;;
    *) EXTRA_BUILD_ARGS+=("$arg") ;;
  esac
done

echo "==> Building $APP_NAME (Release)..."
swift build --package-path "$ROOT_DIR" -c release ${EXTRA_BUILD_ARGS[@]+"${EXTRA_BUILD_ARGS[@]}"}

BIN_DIR="$(swift build --package-path "$ROOT_DIR" -c release ${EXTRA_BUILD_ARGS[@]+"${EXTRA_BUILD_ARGS[@]}"} --show-bin-path)"
EXECUTABLE="$BIN_DIR/$APP_NAME"

if [[ ! -f "$EXECUTABLE" ]]; then
  echo "Error: Binary not found at $EXECUTABLE"
  exit 1
fi

echo "==> Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$EXECUTABLE" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Config/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

if [[ -f "$ROOT_DIR/Config/AppIcon.icns" ]]; then
  cp "$ROOT_DIR/Config/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi
if [[ -f "$ROOT_DIR/Config/AppIconPreview.png" ]]; then
  cp "$ROOT_DIR/Config/AppIconPreview.png" "$APP_BUNDLE/Contents/Resources/AppIconPreview.png"
fi
if [[ -d "$ROOT_DIR/Config/ServiceIcons" ]]; then
  mkdir -p "$APP_BUNDLE/Contents/Resources/ServiceIcons"
  cp "$ROOT_DIR/Config/ServiceIcons/"*.png "$APP_BUNDLE/Contents/Resources/ServiceIcons/" 2>/dev/null || true
fi

chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
xattr -cr "$APP_BUNDLE"
touch "$APP_BUNDLE"

if [[ "$UNSIGNED" == false ]]; then
  echo "==> Signing locally (ad-hoc + Zero-Network App Sandbox)..."
  codesign --force --deep --options runtime \
    --entitlements "$ROOT_DIR/Config/App.entitlements" \
    --sign - "$APP_BUNDLE"
fi

BIN_SIZE="$(du -sh "$APP_BUNDLE" | awk '{print $1}')"
SHA="$(shasum -a 256 "$APP_BUNDLE/Contents/MacOS/$APP_NAME" | awk '{print $1}')"

echo ""
echo "✓ App bundle ready: $APP_BUNDLE ($BIN_SIZE)"
echo "  Binary SHA-256:   $SHA"
echo "  Launch with:      open \"$APP_BUNDLE\""
