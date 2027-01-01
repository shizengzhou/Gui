#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
MACOS_DIR="$ROOT_DIR/macos"
CONFIG="${1:-release}"

if [[ ! -d "$MACOS_DIR/Vendor/ghostty-vt.xcframework" ]]; then
  echo ">> ghostty-vt.xcframework missing, installing via build/native/get-ghostty-vt-macos.sh"
  "$ROOT_DIR/build/native/get-ghostty-vt-macos.sh"
fi

"$SCRIPT_DIR/build-core-native.sh"

echo ">> building Gui ($CONFIG)"
(cd "$MACOS_DIR" && swift build -c "$CONFIG")

BIN_PATH="$(cd "$MACOS_DIR" && swift build -c "$CONFIG" --show-bin-path)/Gui"
APP_DIR="$ROOT_DIR/dist/Gui.app"
CONTENTS="$APP_DIR/Contents"

rm -rf "$APP_DIR"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources/Fonts" "$CONTENTS/Resources/terminfo"

cp "$BIN_PATH" "$CONTENTS/MacOS/Gui"
if [[ ! -f "$MACOS_DIR/Resources/AppIcon.icns" ]]; then
  echo ">> generating AppIcon.icns"
  swift "$MACOS_DIR/make-icns.swift" "$MACOS_DIR/Resources/AppIcon.icns"
fi
cp "$MACOS_DIR/Resources/AppIcon.icns" "$CONTENTS/Resources/AppIcon.icns"
if [[ -d "$ROOT_DIR/resources/themes" ]]; then
  cp -R "$ROOT_DIR/resources/themes" "$CONTENTS/Resources/Themes"
fi
if [[ -f "$ROOT_DIR/resources/fonts/SymbolsNerdFont-Regular.ttf" ]]; then
  cp "$ROOT_DIR/resources/fonts/SymbolsNerdFont-Regular.ttf" "$CONTENTS/Resources/Fonts/"
fi
# xterm-ghostty/ghostty terminfo database, used by TERMINFO and `+ssh`.
if [[ -d "$ROOT_DIR/resources/terminfo" ]]; then
  cp -R "$ROOT_DIR/resources/terminfo/." "$CONTENTS/Resources/terminfo/"
fi

cat > "$CONTENTS/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Gui</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.gui.terminal.mac</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Gui</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>26.0</string>
    <key>DTPlatformName</key>
    <string>macosx</string>
    <key>DTSDKName</key>
    <string>macosx27.3</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true
echo ">> built $APP_DIR"
