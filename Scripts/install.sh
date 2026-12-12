#!/usr/bin/env bash
set -euo pipefail

# One-step local installer: builds OwnVault.app and installs it into /Applications
# so it is immediately accessible from Spotlight, Launchpad, and the Dock.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="OwnVault"
TARGET_APP="/Applications/$APP_NAME.app"

"$ROOT_DIR/Scripts/bundle-app.sh" "$@"

echo "==> Installing $APP_NAME.app into /Applications..."
rm -rf "$TARGET_APP"
cp -R "$ROOT_DIR/dist/$APP_NAME.app" "$TARGET_APP"
touch "$TARGET_APP"

# Refresh macOS LaunchServices so Spotlight & Dock immediately show the new icon
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$LSREGISTER" ]]; then
  "$LSREGISTER" -f "$TARGET_APP" >/dev/null 2>&1 || true
fi

echo ""
echo "✓ Installed: $TARGET_APP"
echo "  You can now launch OwnVault from Spotlight (⌘Space -> OwnVault) or pin it to your Dock."
