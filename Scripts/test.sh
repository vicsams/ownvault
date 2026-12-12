#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/Scripts/env.sh"

EXTRA_ARGS=()
TESTING_PLUGIN="/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
if [[ "${DEV_DIR:-}" == "/Library/Developer/CommandLineTools" ]] && [[ -f "$TESTING_PLUGIN" ]]; then
  EXTRA_ARGS+=(-Xswiftc -load-plugin-library -Xswiftc "$TESTING_PLUGIN")
fi

swift test --package-path "$ROOT_DIR" ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"} "$@"
