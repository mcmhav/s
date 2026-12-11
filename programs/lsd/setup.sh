#!/usr/bin/env bash

PACKAGE_NAME="lsd"
PACKAGE_COMMAND="lsd"
# renovate: datasource=github-releases depName=lsd-rs/lsd
VERSION="v1.2.0"

_install() {
  case $CSYS_OS in
  "$LIN_OS"*)
    local target
    case "$(csys release --arch)" in
    x86_64) target="x86_64-unknown-linux-musl" ;;
    aarch64) target="aarch64-unknown-linux-musl" ;;
    armv7 | armv6) target="arm-unknown-linux-gnueabihf" ;;
    i686) target="i686-unknown-linux-musl" ;;
    *)
      loggit warn "$PACKAGE_COMMAND: no prebuilt release for $(uname -m), skipping"
      return 0
      ;;
    esac
    csys release lsd "$VERSION" \
      "https://github.com/lsd-rs/lsd/releases/download/{version}/lsd-{version}-$target.tar.gz" \
      "lsd-{version}-$target/lsd"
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
_setup() {
  if ! command -v "$PACKAGE_COMMAND" >/dev/null; then
    _install
  fi
}

_setup
