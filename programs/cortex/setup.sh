#!/usr/bin/env bash

PACKAGE_NAME="cortex"
SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"

_install() {
  case $CSYS_OS in
  "$LIN_OS"*)
    curl -LsS https://ai.snowflake.com/static/cc-scripts/install.sh | sh
    ;;
  *)
    echo "Unsupported OS: $CSYS_OS, pgk: $PACKAGE_NAME"
    exit 1
    ;;
  esac
}
_setup() {
  if ! command -v "$PACKAGE_NAME" >/dev/null; then
    _install
  fi

  mkdir -p "$HOME/.snowflake/cortex"
  ln -sf "$SCRIPT_PATH/config/settings.json" "$HOME/.snowflake/cortex/settings.json"
  # cortex.json is cortex's own state file (hint index, timestamps, trusted projects) and is rewritten
  # every session, so it is not linked. The keys worth keeping are merged in from a seed; the seed wins.
  local live="$HOME/.snowflake/cortex/cortex.json" seed="$SCRIPT_PATH/config/cortex.seed.json"
  if [ -L "$live" ]; then mkdir -p /tmp/.trash && mv "$live" /tmp/.trash/; fi # replace the old symlink
  if [ -f "$live" ]; then
    jq -s '.[0] * .[1]' "$live" "$seed" >"$live.tmp" && mv "$live.tmp" "$live"
  else
    cp "$seed" "$live"
  fi
  # permissions.json is not linked: cortex saves it by renaming a temp file over it, which replaces
  # a symlink. /workspace/.home/bin/cortex-perms-sync merges it with a persisted copy instead (run
  # from os/lin-coder/setup.sh and the cortex wrapper). Global read-only rules are in
  # config/settings.json (`permissions.allow`).
}

_setup
