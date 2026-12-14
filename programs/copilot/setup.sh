#!/usr/bin/env bash

PACKAGE_NAME="copilot"
# renovate: datasource=npm depName=@github/copilot
VERSION="1.0.124"

_install() {
  case $CSYS_OS in
  "$LIN_OS"*)
    local arch
    case "$(uname -m)" in
    x86_64) arch="x64" ;;
    aarch64) arch="arm64" ;;
    *)
      loggit warn "$PACKAGE_NAME: no prebuilt binary for $(uname -m), skipping"
      return 0
      ;;
    esac
    # A plain `npm install -g @github/copilot` can skip the platform package (an optional dependency),
    # leaving a CLI that doesn't start. Install both explicitly, and bypass npm's cached metadata.
    npm install -g --prefer-online \
      "@github/copilot@$VERSION" "@github/copilot-linux-$arch@$VERSION"
    ;;
  *)
    echo "Unsupported OS: $CSYS_OS, pgk: $PACKAGE_NAME"
    exit 1
    ;;
  esac
}
_setup() {
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  # shellcheck disable=SC1091
  [ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh"
  if ! command -v npm >/dev/null; then
    loggit warn "$PACKAGE_NAME: npm not found, skipping"
    return 0
  fi

  # Copilot self-updates, so only install when it's missing or older than the pinned version.
  local current
  current="$(copilot --version 2>/dev/null | head -n1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -n1)"
  if [ -z "$current" ] || [ "$(printf '%s\n%s\n' "$VERSION" "$current" | sort -V | head -n1)" != "$VERSION" ]; then
    _install
  fi
}

_setup
