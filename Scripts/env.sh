#!/usr/bin/env bash
# Detecta automáticamente si se compila con Command Line Tools (sin Xcode.app)
# y ajusta SDKROOT / plugin de Testing cuando corresponde.

DEV_DIR="$(xcode-select -p 2>/dev/null || true)"
if [[ "$DEV_DIR" == "/Library/Developer/CommandLineTools" ]]; then
  if [[ -z "${SDKROOT:-}" ]] && [[ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ]]; then
    export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
  fi
fi
