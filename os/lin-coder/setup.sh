#!/usr/bin/env bash

SCRIPT_PATH="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"

# Tool state that should survive workspace rebuilds lives on the persistent volume under
# /workspace/.home, mirroring the paths under $HOME (~/<path> -> /workspace/.home/<path>).
PERSIST_HOME="/workspace/.home"

_persist() {
  # Link ~/<path> to /workspace/.home/<path>. Links the directory, not single files: tools like fish
  # save by renaming a temp file over the original, which would replace a file symlink.
  local rel="$1"
  local persist="$PERSIST_HOME/$rel"
  local target="$HOME/$rel"
  # In this workspace HOME is already /workspace/.home. Avoid linking each path to itself,
  # and remove self-links left by earlier runs before recreating the directories.
  if [ "$target" = "$persist" ]; then
    if [ -L "$target" ] && [ "$(readlink "$target")" = "$target" ]; then
      rm -f "$target" || return 1
    fi
    mkdir -p "$target" || return 1
    return 0
  fi
  mkdir -p "$persist" "$(dirname "$target")"
  # Retry: something (e.g. a running tool) may recreate $target between rm and ln, and ln would
  # then put the link inside the directory instead of replacing it.
  for _ in 1 2 3; do
    if [ -d "$target" ] && [ ! -L "$target" ]; then
      rm -f "$target/$(basename "$persist")" 2>/dev/null # stray link from an earlier failed run
      # Keep anything written before the link existed; already persisted files win.
      cp -a --update=none "$target/." "$persist/" 2>/dev/null || true
      rm -rf "$target"
    fi
    [ -d "$target" ] && [ ! -L "$target" ] || ln -sfn "$persist" "$target"
    [ -L "$target" ] && return 0
    sleep 1
  done
  echo "_persist: $target is still not a symlink to $persist (recreated concurrently?)" >&2
  return 1
}
_setup_persisted_state() {
  _persist ".config/github-copilot" # Copilot (editor/LSP) auth
  _persist ".copilot"               # Copilot CLI home (config.json, logs/)
  _persist ".local/share/fish"      # fish_history
  # ~/.snowflake/cortex is an NFS mount from the pod (can't be removed or linked), so persist only
  # what matters inside it. permissions.json is reset on restart and saved by renaming over it, so
  # it's restored by copy instead (cortex-perms-sync), plus the read-only grants from
  # programs/cortex/config/permissions-readonly.txt (cortex-allow-readonly). The cortex wrapper
  # runs both around each session too.
  _persist ".snowflake/cortex/conversations"
  if [ -x "$PERSIST_HOME/bin/cortex-perms-sync" ]; then
    "$PERSIST_HOME/bin/cortex-perms-sync" || loggit warn "cortex-perms-sync failed"
    "$PERSIST_HOME/bin/cortex-allow-readonly" -q || loggit warn "cortex-allow-readonly failed"
  fi
  _persist ".local/share/csys"     # `csys release` downloads, so restarts skip GitHub
  _persist ".zed_server"           # remote server Zed installs on connect
  _persist ".local/share/uv/tools" # `uv tool install` venvs (see _link_uv_tools)
  _persist ".cache/zellij"         # serialized zellij sessions, resurrected after restarts
  chmod 700 "$PERSIST_HOME/.local/share/fish"
  # Each Zed version leaves a ~110 MB server behind; keep the two newest.
  find "$PERSIST_HOME/.zed_server" -maxdepth 1 -type f -name 'zed-remote-server-*' -printf '%T@ %p\n' |
    sort -rn | tail -n +3 | cut -d' ' -f2- | xargs -r -d '\n' rm -f
  _link_uv_tools
  _clean_copilot_state
}
_clean_copilot_state() {
  # Nothing from the previous run is alive after a restart, so its lock files are stale.
  rm -f "$PERSIST_HOME"/.copilot/ide/*.lock "$PERSIST_HOME"/.copilot/permissions-config.json.transaction.lock
  # Logs are only for debugging; sessions (session-state/) are never pruned.
  find "$PERSIST_HOME/.copilot/logs" -type f -name 'process-*.log' -mtime +14 -delete 2>/dev/null || true
}
_link_uv_tools() {
  # The persisted tool venvs survive restarts, but their executables in ~/.local/bin don't.
  # Recreate them from each tool's receipt, like `uv tool install` does.
  local tools="$HOME/.local/share/uv/tools" receipt tool name dest
  for receipt in "$tools"/*/uv-receipt.toml; do
    [ -f "$receipt" ] || continue
    tool="$(basename "$(dirname "$receipt")")"
    if [ ! -e "$tools/$tool/bin/python" ]; then
      # Venvs use the image's pyenv Python; a new image version can remove it.
      loggit warn "uv tool $tool: Python is gone, run: uv tool install --reinstall $tool"
    fi
    sed -nE 's/.*name = "([^"]+)", install-path = "([^"]+)".*/\1 \2/p' "$receipt" |
      while read -r name dest; do
        mkdir -p "$(dirname "$dest")"
        ln -sfn "$tools/$tool/bin/$name" "$dest"
      done
  done
}
_setup_buildx_cache() {
  # Keep the buildx "builders" layer cache on /workspace (see /workspace/.home/bin/buildx-persist).
  # Docker (DinD) may still be starting, so wait for it in the background.
  local bin="$PERSIST_HOME/bin/buildx-persist"
  local dir="$PERSIST_HOME/.local/share/buildkit"
  if [ -x "$bin" ]; then
    mkdir -p "$dir"
    nohup "$bin" --wait 300 >"$dir/startup.log" 2>&1 &
  fi
}
_setup_mcp_servers() {
  # Copilot (VS Code and the CLI) reads ~/.copilot/mcp-config.json; the dotfiles own it.
  local src="$SCRIPT_PATH/config/mcp-config.json"
  if [ -f "$src" ]; then
    ln -sfn "$src" "$HOME/.copilot/mcp-config.json"
  else
    loggit warn "MCP config missing: $src"
  fi
}
_setup() {
  export CSYS_LOG_LEVEL=5
  export CSYS_SHALLOW_SETUP="true"

  # Point Copilot CLI straight at the persisted dir (the ~/.copilot link stays as a fallback).
  export COPILOT_HOME="$PERSIST_HOME/.copilot"

  _setup_persisted_state
  _setup_buildx_cache
  _setup_mcp_servers

  export VS_CODE_SETTINGS_LOCATION="$HOME/.vscode-server/data/Machine/"
  csys install vs-code-server-config &

  export VS_CODE_SETTINGS_LOCATION="$HOME/.local/share/code-server/Machine/"
  csys install vs-code-server-config &
  # sudo apt-get update
  # loggit "Installing brew"
  # csys install brew
  loggit "Installing csys-reqs"
  csys reqs-install "$SCRIPT_PATH/reqs"

  # sudo apt-get install -y mariadb-client
  # pip install "uv<1.0.0"
  # uv tool install ruff@latest

  echo 'if [ -f "$HOME/.bashrc" ]; then source "$HOME/.bashrc"; fi' >>"$HOME/.bash_profile"

  cat "$SCRIPT_PATH/config/browser-open" >"/usr/local/bin/browser-override"
  sudo tee -a "/usr/local/bin/xdg-open" <"$SCRIPT_PATH/config/browser-open" >/dev/null

  if ! command -v nc >/dev/null; then
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq netcat-openbsd >/dev/null
  fi
}

_setup
