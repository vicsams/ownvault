#!/usr/bin/env bash
set -euo pipefail

# Live-rebuild & auto-restart para desarrollo rápido sin Xcode.
# Detecta cambios en Sources/, recompila de forma incremental (~1-2 s) y relanza OwnVault.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/Scripts/env.sh"

APP_PID=""

cleanup() {
  if [[ -n "$APP_PID" ]] && kill -0 "$APP_PID" 2>/dev/null; then
    kill "$APP_PID" 2>/dev/null || true
  fi
  echo ""
  echo "Watcher de OwnVault detenido."
  exit 0
}
trap cleanup INT TERM

build_and_run() {
  echo ""
  echo "[$(date +%H:%M:%S)] Recompilando OwnVault (incremental)..."
  if swift build --package-path "$ROOT_DIR"; then
    BIN_DIR="$(swift build --package-path "$ROOT_DIR" --show-bin-path)"
    if [[ -n "$APP_PID" ]] && kill -0 "$APP_PID" 2>/dev/null; then
      kill "$APP_PID" 2>/dev/null || true
      wait "$APP_PID" 2>/dev/null || true
    fi
    "$BIN_DIR/OwnVault" &
    APP_PID=$!
    echo "[$(date +%H:%M:%S)] OwnVault lanzado (PID $APP_PID). Esperando cambios en Sources/..."
  else
    echo "[$(date +%H:%M:%S)] Error de compilación. Corrige el código y guarda para reintentar."
  fi
}

snapshot_mtime() {
  find "$ROOT_DIR/Sources" -type f \( -name "*.swift" -o -name "*.c" -o -name "*.h" \) -exec stat -f "%m %N" {} + 2>/dev/null | sort | shasum
}

echo "==> OwnVault Dev Watcher (Live-Rebuild)"
echo "    Vigilando: $ROOT_DIR/Sources"
echo "    Pulsa Ctrl+C para salir."

LAST_HASH="$(snapshot_mtime)"
build_and_run

while true; do
  sleep 1
  CURRENT_HASH="$(snapshot_mtime)"
  if [[ "$CURRENT_HASH" != "$LAST_HASH" ]]; then
    LAST_HASH="$CURRENT_HASH"
    build_and_run
  fi
done
