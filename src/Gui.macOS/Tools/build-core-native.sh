#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MACOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT_DIR="$(cd "$MACOS_DIR/../.." && pwd)"
MANIFEST="$ROOT_DIR/native/rust/Cargo.toml"
LIB="$ROOT_DIR/native/rust/target/release/libguicore.a"

echo ">> building Rust Gui core (gui-core-ffi)"
cargo build --manifest-path "$MANIFEST" -p gui-core-ffi --release

if [[ ! -f "$LIB" ]]; then
  echo "missing $LIB" >&2
  exit 1
fi

SYS_DIR="$MACOS_DIR/Vendor/GuiCoreFFI-system"
rm -rf "$SYS_DIR"
mkdir -p "$SYS_DIR"
cp "$ROOT_DIR"/native/include/*.h "$SYS_DIR/"
cp "$LIB" "$SYS_DIR/libguicore.a"
cat > "$SYS_DIR/module.modulemap" <<'MODULEMAP'
module GuiCoreFFI {
    header "gui_core.h"

    export *
}
MODULEMAP

echo ">> staged $SYS_DIR"
