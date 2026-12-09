#!/usr/bin/env bash

PACKAGE_NAME="ghostty"
SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"

_setup() {
  case "$CSYS_OS" in
  "$MAC_OS")
    if ! command -v ghostty >/dev/null && [ ! -d "/Applications/Ghostty.app" ]; then
      brew install --cask ghostty
    fi
    ;;
  *)
    loggit warn "$PACKAGE_NAME install not implemented for OS: $CSYS_OS"
    ;;
  esac

  mkdir -p "$HOME/.config"
  ln -sfn "$SCRIPT_PATH/config/ghostty" "$HOME/.config"
}

_setup
