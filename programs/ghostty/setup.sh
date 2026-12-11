#!/usr/bin/env bash

PACKAGE_NAME="ghostty"
SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
# renovate: datasource=github-tags depName=ghostty-org/ghostty extractVersion=^v(?<version>\d+\.\d+\.\d+)$
VERSION="1.4.0"
APP_DIR="$HOME/Applications"

# Install the .app into ~/Applications (no admin rights needed, unlike
# `brew install --cask` which moves it into /Applications)
_install_dmg() {
  local tmp mnt
  tmp="$(mktemp -d)"
  mnt="$tmp/mnt"

  loggit "$PACKAGE_NAME: downloading $VERSION"
  if ! curl -fsSL -o "$tmp/Ghostty.dmg" "https://release.files.ghostty.org/$VERSION/Ghostty.dmg"; then
    loggit warn "$PACKAGE_NAME: download failed"
    rm -rf "$tmp"
    return 1
  fi

  mkdir -p "$mnt" "$APP_DIR"
  hdiutil attach -nobrowse -quiet -mountpoint "$mnt" "$tmp/Ghostty.dmg"
  rm -rf "$APP_DIR/Ghostty.app"
  cp -R "$mnt/Ghostty.app" "$APP_DIR/"
  hdiutil detach -quiet "$mnt"
  rm -rf "$tmp"

  loggit "$PACKAGE_NAME: installed to $APP_DIR/Ghostty.app"
}

_installed_version() {
  defaults read "$APP_DIR/Ghostty.app/Contents/Info" CFBundleShortVersionString 2>/dev/null
}

_setup() {
  case "$CSYS_OS" in
  "$MAC_OS")
    if [ "$(_installed_version)" != "$VERSION" ]; then
      _install_dmg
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
