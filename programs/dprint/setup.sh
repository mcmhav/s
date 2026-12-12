#!/usr/bin/env bash
# dprint (https://dprint.dev) formats Markdown in Zed (programs/zed) and vim/coc (programs/vim).
# config/dprint.jsonc is linked as dprint's global config, which is used wherever the current directory
# has no dprint config of its own; a repo's dprint.json always wins.

SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
PACKAGE_NAME="dprint"
# renovate: datasource=github-releases depName=dprint/dprint
VERSION="0.66.3"

_install() {
  case $CSYS_OS in
  "$LIN_OS"*)
    local target
    case "$(csys release --arch)" in
    x86_64 | aarch64) target="$(csys release --arch)-unknown-linux-musl" ;;
    *)
      loggit warn "$PACKAGE_NAME: no prebuilt release for $(uname -m), skipping"
      return 0
      ;;
    esac
    csys release "$PACKAGE_NAME" "$VERSION" \
      "https://github.com/dprint/dprint/releases/download/{version}/dprint-$target.zip"
    ;;
  "$MAC_OS")
    brew install "$PACKAGE_NAME"
    ;;
  *)
    echo "Unsupported OS: $CSYS_OS, pgk: $PACKAGE_NAME"
    exit 1
    ;;
  esac
}

_config_dir() {
  # Where dprint looks for its global config (https://dprint.dev/global-config/).
  if [ -n "$DPRINT_CONFIG_DIR" ]; then
    echo "$DPRINT_CONFIG_DIR"
  elif [ "$CSYS_OS" == "$MAC_OS" ] && [ -d "$HOME/Library/Application Support/dprint" ]; then
    echo "$HOME/Library/Application Support/dprint"
  else
    echo "${XDG_CONFIG_HOME:-$HOME/.config}/dprint"
  fi
}

_setup() {
  if ! command -v "$PACKAGE_NAME" >/dev/null; then
    _install
  fi

  # Link only the config file: dprint writes settings.json and editor-approvals.json next to it.
  local config_dir
  config_dir="$(_config_dir)"
  mkdir -p "$config_dir"
  ln -sf "$SCRIPT_PATH/config/dprint.jsonc" "$config_dir/dprint.jsonc"

  # Fetch the plugins now, so the first format on save doesn't wait for the download (the cache in
  # ~/.cache/dprint doesn't survive a Coder workspace restart).
  if command -v "$PACKAGE_NAME" >/dev/null; then
    "$PACKAGE_NAME" install --global >/dev/null 2>&1 &
  fi
}

_setup
