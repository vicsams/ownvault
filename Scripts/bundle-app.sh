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

echo "==> Compilando $APP_NAME en modo Release..."
swift build --package-path "$ROOT_DIR" -c release "${EXTRA_BUILD_ARGS[@]}"

BIN_DIR="$(swift build --package-path "$ROOT_DIR" -c release "${EXTRA_BUILD_ARGS[@]}" --show-bin-path)"
EXECUTABLE="$BIN_DIR/$APP_NAME"

if [[ ! -f "$EXECUTABLE" ]]; then
  echo "Error: No se encontró el binario en $EXECUTABLE"
  exit 1
fi

echo "==> Ensamblando $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$EXECUTABLE" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Config/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

if [[ "$UNSIGNED" == false ]]; then
  echo "==> Firmando localmente (ad-hoc + App Sandbox sin red)..."
  codesign --force --deep --options runtime \
    --entitlements "$ROOT_DIR/Config/App.entitlements" \
    --sign - "$APP_BUNDLE"
fi

BIN_SIZE="$(du -sh "$APP_BUNDLE" | awk '{print $1}')"
SHA="$(shasum -a 256 "$APP_BUNDLE/Contents/MacOS/$APP_NAME" | awk '{print $1}')"

echo ""
echo "✓ Empaquetado listo: $APP_BUNDLE ($BIN_SIZE)"
echo "  SHA-256 binario:   $SHA"
echo "  Para abrirlo:      open \"$APP_BUNDLE\""
