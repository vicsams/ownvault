#!/usr/bin/env bash
set -euo pipefail

# Builds a drag-to-Applications macOS .dmg installer for OwnVault.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="OwnVault"
VERSION="0.1.0"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"
STAGING_DIR="$(mktemp -d /tmp/ownvault-dmg.XXXXXX)"

cleanup() {
  rm -rf "$STAGING_DIR"
}
trap cleanup EXIT

"$ROOT_DIR/Scripts/bundle-app.sh" "$@"

echo "==> Preparing DMG staging directory..."
cp -R "$APP_BUNDLE" "$STAGING_DIR/$APP_NAME.app"
ln -s /Applications "$STAGING_DIR/Applications"

# Include custom volume icon inside the DMG root
if [[ -f "$ROOT_DIR/Config/AppIcon.icns" ]]; then
  cp "$ROOT_DIR/Config/AppIcon.icns" "$STAGING_DIR/.VolumeIcon.icns"
fi

cat > "$STAGING_DIR/Install Instructions.txt" <<'EOF'
OwnVault — Local-First Password Manager for macOS
=================================================

How to install:
1. Drag "OwnVault.app" onto the "Applications" folder shortcut.
2. Open OwnVault from Spotlight (Cmd + Space -> OwnVault) or Applications.
3. Optional: Right-click the OwnVault icon in your Dock -> Options -> Keep in Dock.

Note (Open-Source unsigned notarization):
If macOS Gatekeeper asks on first launch, right-click OwnVault.app -> Open.
EOF

rm -f "$DMG_PATH"
echo "==> Creating compressed macOS installer $DMG_PATH..."
hdiutil create \
  -volname "$APP_NAME Installer" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDZO \
  -imagekey zlib-level=9 \
  "$DMG_PATH" >/dev/null

DMG_SIZE="$(du -sh "$DMG_PATH" | awk '{print $1}')"
DMG_SHA="$(shasum -a 256 "$DMG_PATH" | awk '{print $1}')"

echo ""
echo "✓ Installer DMG ready: $DMG_PATH ($DMG_SIZE)"
echo "  DMG SHA-256:         $DMG_SHA"
echo "  Open installer:      open \"$DMG_PATH\""
