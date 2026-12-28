#!/usr/bin/env bash
set -euo pipefail

APPLE_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$APPLE_DIR/../.." && pwd)"
MANIFEST="$ROOT_DIR/native/rust/Cargo.toml"
VENDOR="$APPLE_DIR/Vendor"
STAGE="$VENDOR/staging"

if [[ ! -d "$VENDOR/ghostty-vt.xcframework" ]]; then
  "$ROOT_DIR/scripts/native/fetch-ghostty-vt-macos.sh" 1.0.2
fi

cargo build --manifest-path "$MANIFEST" -p gui-core-ffi --release --target aarch64-apple-darwin
cargo build --manifest-path "$MANIFEST" -p gui-core-ffi --release --target x86_64-apple-darwin

rm -rf "$STAGE" "$VENDOR/GuiCoreFFI.xcframework"
mkdir -p "$STAGE/macos-arm64_x86_64" "$STAGE/headers"
lipo -create \
  "$ROOT_DIR/native/rust/target/aarch64-apple-darwin/release/libguicore.a" \
  "$ROOT_DIR/native/rust/target/x86_64-apple-darwin/release/libguicore.a" \
  -output "$STAGE/macos-arm64_x86_64/libguicore.a"

cp "$ROOT_DIR/native/include/"*.h "$STAGE/headers/"
cat > "$STAGE/headers/module.modulemap" <<'EOF'
module GuiCoreFFI {
    header "gui_core.h"
    export *
}
EOF

xcodebuild -create-xcframework \
  -library "$STAGE/macos-arm64_x86_64/libguicore.a" \
  -headers "$STAGE/headers" \
  -output "$VENDOR/GuiCoreFFI.xcframework" >/dev/null

# SwiftPM's default build system copies every binary xcframework's module.modulemap into a
# single shared include/ directory, which collides when GhosttyVT and GuiCoreFFI are both
# binary targets. Keep the xcframework for Xcode consumers and also stage a plain system
# library layout for SwiftPM's systemLibrary target (same module name GuiCoreFFI).
SYS_DIR="$VENDOR/GuiCoreFFI-system"
rm -rf "$SYS_DIR"
mkdir -p "$SYS_DIR"
cp "$ROOT_DIR/native/include/"*.h "$SYS_DIR/"
cp "$STAGE/macos-arm64_x86_64/libguicore.a" "$SYS_DIR/libguicore.a"
cat > "$SYS_DIR/module.modulemap" <<'EOF'
module GuiCoreFFI {
    header "gui_core.h"

    export *
}
EOF

echo "built $VENDOR/GuiCoreFFI.xcframework and $SYS_DIR"
