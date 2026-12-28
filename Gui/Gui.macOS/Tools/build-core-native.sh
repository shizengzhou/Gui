#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MACOS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
ROOT_DIR="$(cd "$MACOS_DIR/../.." && pwd)"
PROJECT="$ROOT_DIR/Gui/Gui.Core.Native/Gui.Core.Native.csproj"

case "$(uname -m)" in
  arm64) RID="osx-arm64" ;;
  x86_64) RID="osx-x64" ;;
  *) echo "unsupported macOS architecture: $(uname -m)" >&2; exit 1 ;;
esac

echo ">> publishing Gui.Core.Native ($RID)"
dotnet publish "$PROJECT" -c Release -r "$RID" -v q

PUBLISH_DIR="$ROOT_DIR/Gui/Gui.Core.Native/bin/Release/net10.0/$RID/publish"
LIB="$PUBLISH_DIR/GuiCoreNative.a"
if [[ ! -f "$LIB" ]]; then
  echo "missing $LIB" >&2
  exit 1
fi

SYS_DIR="$MACOS_DIR/Vendor/GuiCoreFFI-system"
rm -rf "$SYS_DIR"
mkdir -p "$SYS_DIR"
cp "$ROOT_DIR/Gui/Gui.Core.Native/Include/gui_core.h" "$SYS_DIR/gui_core.h"
cp "$LIB" "$SYS_DIR/libGuiCoreNative.a"

# NativeAOT static libraries leave the runtime's native support libraries to the final link.
DOTNET_BASE="$(dotnet --info | awk -F': ' '/Base Path/{print $2}' | sed 's/^[[:space:]]*//')"
PACKS_DIR="$(cd "$DOTNET_BASE/../../packs" && pwd)"
RUNTIME_PACK="$(ls -d "$PACKS_DIR"/Microsoft.NETCore.App.Runtime.NativeAOT.$RID/*/runtimes/$RID/native 2>/dev/null | tail -1)"
if [[ -z "$RUNTIME_PACK" ]]; then
  echo "missing NativeAOT runtime pack for $RID" >&2
  exit 1
fi
for lib in libSystem.Native.a libRuntime.WorkstationGC.a libaotminipal.a \
           libstdc++compat.a libeventpipe-disabled.a libstandalonegc-disabled.a \
           libSystem.Security.Cryptography.Native.Apple.a \
           libbootstrapperdll.o; do
  if [[ -f "$RUNTIME_PACK/$lib" ]]; then
    cp "$RUNTIME_PACK/$lib" "$SYS_DIR/$lib"
  else
    echo "missing $RUNTIME_PACK/$lib" >&2
    exit 1
  fi
done
cat > "$SYS_DIR/module.modulemap" <<'EOF'
module GuiCoreFFI {
    header "gui_core.h"

    export *
}
EOF

echo ">> staged $SYS_DIR"
