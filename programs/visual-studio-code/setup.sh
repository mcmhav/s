#!/usr/bin/env bash

VS_CODE_SETUP_HOME=""
VS_CODE_HOME_USER=""

PACKAGE_NAME="visual-studio-code"
PACKAGE_COMMAND="code"

VS_CODE_SETUP_HOME="$CSYS_PROGRAMS/$PACKAGE_NAME"

case "$CSYS_OS" in
"$MAC_OS") VS_CODE_HOME_USER="$HOME/Library/Application Support/Code/User" ;;
"$WIN_OS") VS_CODE_HOME_USER="$HOME/AppData/Roaming/Code/User" ;;
*)
  loggit warn "TODO: Not set up for os $CSYS_OS"
  exit 1
  ;;
esac

findCodeCli() {
  local c app
  command -v "$PACKAGE_COMMAND" 2>/dev/null && return
  for c in \
    "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" \
    "$HOME/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" \
    "/opt/homebrew/bin/code" "/usr/local/bin/code"; do
    if [ -x "$c" ]; then
      echo "$c"
      return
    fi
  done
  # Spotlight fallback for non-standard install locations (mac only)
  if command -v mdfind >/dev/null; then
    app=$(mdfind "kMDItemCFBundleIdentifier == 'com.microsoft.VSCode'" 2>/dev/null | head -n1)
    if [ -n "$app" ] && [ -x "$app/Contents/Resources/app/bin/code" ]; then
      echo "$app/Contents/Resources/app/bin/code"
    fi
  fi
}

handleVSUser() {
  mkdir -p "$VS_CODE_HOME_USER"
  ln -sfn "$VS_CODE_SETUP_HOME/User/settings.json" "$VS_CODE_HOME_USER/settings.json"
  ln -sfn "$VS_CODE_SETUP_HOME/User/keybindings.json" "$VS_CODE_HOME_USER/keybindings.json"
  #ln -sf "$VS_CODE_SETUP_HOME/User/snippets" "$VS_CODE_HOME_USER/snippets"
}

storeExtensions() {
  storeLocation="extensions"
  if [ -n "$1" ]; then
    storeLocation="$1"
  fi

  "$CODE_BIN" --list-extensions >"$VS_CODE_SETUP_HOME/$storeLocation"
}

makeDiff() {
  tmp="$PWD"
  cd "$VS_CODE_SETUP_HOME" || exit
  diff --strip-trailing-cr extensions "$1" | grep ">" | sed 's/> //g' >"$2"
  cd "$tmp" || exit
}

uninstallDiff() {
  tmpList="packagesListDel"
  diffList="diff"

  storeExtensions $tmpList

  makeDiff $tmpList $diffList

  loggit dbug "Uninstall list:"
  cat "$VS_CODE_SETUP_HOME/$diffList"

  while IFS= read -r l; do
    "$CODE_BIN" --uninstall-extension "$l"
  done <"$VS_CODE_SETUP_HOME/$diffList"

  rm "$VS_CODE_SETUP_HOME/$tmpList"
  rm "$VS_CODE_SETUP_HOME/$diffList"
}

installExtensions() {
  loggit dbug "Installing vs-code extensions"

  uninstallDiff

  loggit dbug "Installing extensions"
  installed=$("$CODE_BIN" --list-extensions)
  while IFS= read -r l; do
    # Checking and strippig
    # Stripping to handled swithing between os's
    l="${l//[$'\t\r\n ']/}"
    [ -z "$l" ] && continue
    if ! echo "$installed" | grep -qixF "$l"; then
      "$CODE_BIN" --install-extension "$l"
    fi
  done <"$VS_CODE_SETUP_HOME/extensions"

  mkdir -p "$HOME/.vscode/extensions"
  ln -sfn "$VS_CODE_SETUP_HOME/themes/csys.theme" "$HOME/.vscode/extensions/csys.theme"
}

usage() {
  loggit "lol"
}

_setup() {
  CODE_BIN=$(findCodeCli)
  if [ -z "$CODE_BIN" ]; then
    brew install --cask "$PACKAGE_NAME"
    CODE_BIN=$(findCodeCli)
  fi
  if [ -z "$CODE_BIN" ]; then
    loggit warn "VS Code CLI not found"
    exit 1
  fi
  installExtensions
  handleVSUser
}

verbose=""

if [ "$1" == "" ]; then
  _setup
fi

while [ "$1" != "" ]; do
  case $1 in
  -mpl | --makePackagesList)
    CODE_BIN=$(findCodeCli)
    storeExtensions
    exit
    ;;
  -v | --verbose)
    # shellcheck disable=SC2034 # accepted but not used yet
    verbose="true"
    ;;
  -i | --install)
    _setup
    ;;
  -h | --help)
    usage
    exit
    ;;
  *)
    usage
    exit
    ;;
  esac
  shift
done
