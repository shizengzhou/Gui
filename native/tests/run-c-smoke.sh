#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
PROFILE="${1:-debug}"
LIB_DIR="$ROOT_DIR/native/rust/target/$PROFILE"

cargo build --manifest-path "$ROOT_DIR/native/rust/Cargo.toml" -p gui-core-ffi
if [[ "$PROFILE" == "release" ]]; then
  cargo build --manifest-path "$ROOT_DIR/native/rust/Cargo.toml" -p gui-core-ffi --release
fi

BIN_DIR="$(mktemp -d)"
trap 'rm -rf "$BIN_DIR"' EXIT

clang -std=c11 -Wall -Wextra -Werror -pedantic \
  -I "$ROOT_DIR/native/include" \
  "$ROOT_DIR/native/tests/c_smoke.c" \
  -L "$LIB_DIR" -lguicore -Wl,-rpath,"$LIB_DIR" \
  -o "$BIN_DIR/c_smoke"

"$BIN_DIR/c_smoke"
