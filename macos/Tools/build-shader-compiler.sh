#!/usr/bin/env bash
# Build Vendor/ShaderCompiler.xcframework from the exact glslang and
# SPIRV-Cross source tarballs Ghostty pins (pkg/glslang/build.zig.zon and
# pkg/spirv-cross/build.zig.zon), plus the C ABI shim in Tools/shader-compiler.
#
# Network access is only needed here, not for `swift build` or build-app.sh.
# Tarballs are downloaded into a scratch build directory (default
# /tmp/gui-shader-compiler-build), checksummed, compiled for arm64 and
# x86_64 with the same source lists/flags as Ghostty, and lipo'd into a
# universal static library.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
MAC_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SHIM_DIR="$SCRIPT_DIR/shader-compiler"
BUILD_DIR="${GUI_SHADER_BUILD_DIR:-/tmp/gui-shader-compiler-build}"
VENDOR_OUT="$MAC_DIR/Vendor/ShaderCompiler.xcframework"

GLSLANG_URL="https://deps.files.ghostty.org/glslang-12201278a1a05c0ce0b6eb6026c65cd3e9247aa041b1c260324bf29cee559dd23ba1.tar.gz"
GLSLANG_SHA256="14a2edbb509cb3e51a9a53e3f5e435dbf5971604b4b833e63e6076e8c0a997b5"
SPIRV_CROSS_URL="https://deps.files.ghostty.org/spirv_cross-1220fb3b5586e8be67bc3feb34cbe749cf42a60d628d2953632c2f8141302748c8da.tar.gz"
SPIRV_CROSS_SHA256="b52b6fcfc45e7fa69b1f06a1362c155473444e2cc09995556b156c53ba6657e3"
PREFIX_SHA256="8cb58b8bc941a1b3c9951e6102d61faf8f27080806e46572a97efdce4001a254"

mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"

verify() {
  local file="$1" expected="$2"
  local actual
  actual="$(shasum -a 256 "$file" | awk '{print $1}')"
  if [[ "$actual" != "$expected" ]]; then
    echo "checksum mismatch for $file: expected $expected got $actual" >&2
    exit 1
  fi
}

fetch() {
  local url="$1" sha="$2" file="$3"
  if [[ ! -f "$file" ]]; then
    echo ">> downloading $(basename "$file")"
    curl -fL --retry 3 -o "$file.tmp" "$url"
    mv "$file.tmp" "$file"
  fi
  verify "$file" "$sha"
}

fetch "$GLSLANG_URL" "$GLSLANG_SHA256" "$BUILD_DIR/glslang.tar.gz"
fetch "$SPIRV_CROSS_URL" "$SPIRV_CROSS_SHA256" "$BUILD_DIR/spirv_cross.tar.gz"

if [[ ! -d "$BUILD_DIR/glslang-src" ]]; then
  mkdir -p "$BUILD_DIR/glslang-extract"
  tar -xzf "$BUILD_DIR/glslang.tar.gz" -C "$BUILD_DIR/glslang-extract"
  rm -rf "$BUILD_DIR/glslang-src"
  mv "$BUILD_DIR/glslang-extract"/glslang-* "$BUILD_DIR/glslang-src"
  rmdir "$BUILD_DIR/glslang-extract"
fi
if [[ ! -d "$BUILD_DIR/spirv-cross-src" ]]; then
  mkdir -p "$BUILD_DIR/spirv-cross-extract"
  tar -xzf "$BUILD_DIR/spirv_cross.tar.gz" -C "$BUILD_DIR/spirv-cross-extract"
  rm -rf "$BUILD_DIR/spirv-cross-src"
  mv "$BUILD_DIR/spirv-cross-extract"/SPIRV-Cross-* "$BUILD_DIR/spirv-cross-src"
  rmdir "$BUILD_DIR/spirv-cross-extract"
fi

# Guard against the checked-in prefix drifting from Ghostty's copy.
verify "$SHIM_DIR/shadertoy_prefix.glsl" "$PREFIX_SHA256"

echo ">> generating shadertoy_prefix.inc"
xxd -i -n kShadertoyPrefix "$SHIM_DIR/shadertoy_prefix.glsl" > "$BUILD_DIR/shadertoy_prefix.inc"

GLSLANG_SRC="$BUILD_DIR/glslang-src"
SPIRV_CROSS_SRC="$BUILD_DIR/spirv-cross-src"

# Source lists and defines mirror Ghostty's pkg/glslang/build.zig and
# pkg/spirv-cross/build.zig for the Darwin static library.
GLSLANG_SOURCES=(
  "glslang/GenericCodeGen/CodeGen.cpp"
  "glslang/GenericCodeGen/Link.cpp"
  "glslang/MachineIndependent/glslang_tab.cpp"
  "glslang/MachineIndependent/attribute.cpp"
  "glslang/MachineIndependent/Constant.cpp"
  "glslang/MachineIndependent/iomapper.cpp"
  "glslang/MachineIndependent/InfoSink.cpp"
  "glslang/MachineIndependent/Initialize.cpp"
  "glslang/MachineIndependent/IntermTraverse.cpp"
  "glslang/MachineIndependent/Intermediate.cpp"
  "glslang/MachineIndependent/ParseContextBase.cpp"
  "glslang/MachineIndependent/ParseHelper.cpp"
  "glslang/MachineIndependent/PoolAlloc.cpp"
  "glslang/MachineIndependent/RemoveTree.cpp"
  "glslang/MachineIndependent/Scan.cpp"
  "glslang/MachineIndependent/ShaderLang.cpp"
  "glslang/MachineIndependent/SpirvIntrinsics.cpp"
  "glslang/MachineIndependent/SymbolTable.cpp"
  "glslang/MachineIndependent/Versions.cpp"
  "glslang/MachineIndependent/intermOut.cpp"
  "glslang/MachineIndependent/limits.cpp"
  "glslang/MachineIndependent/linkValidate.cpp"
  "glslang/MachineIndependent/parseConst.cpp"
  "glslang/MachineIndependent/reflection.cpp"
  "glslang/MachineIndependent/preprocessor/Pp.cpp"
  "glslang/MachineIndependent/preprocessor/PpAtom.cpp"
  "glslang/MachineIndependent/preprocessor/PpContext.cpp"
  "glslang/MachineIndependent/preprocessor/PpScanner.cpp"
  "glslang/MachineIndependent/preprocessor/PpTokens.cpp"
  "glslang/MachineIndependent/propagateNoContraction.cpp"
  "glslang/CInterface/glslang_c_interface.cpp"
  "glslang/ResourceLimits/ResourceLimits.cpp"
  "glslang/ResourceLimits/resource_limits_c.cpp"
  "SPIRV/GlslangToSpv.cpp"
  "SPIRV/InReadableOrder.cpp"
  "SPIRV/Logger.cpp"
  "SPIRV/SpvBuilder.cpp"
  "SPIRV/SpvPostProcess.cpp"
  "SPIRV/doc.cpp"
  "SPIRV/disassemble.cpp"
  "SPIRV/CInterface/spirv_c_interface.cpp"
  "glslang/OSDependent/Unix/ossource.cpp"
)

SPIRV_CROSS_SOURCES=(
  "spirv_cross.cpp"
  "spirv_parser.cpp"
  "spirv_cross_parsed_ir.cpp"
  "spirv_cfg.cpp"
  "spirv_cross_c.cpp"
  "spirv_glsl.cpp"
  "spirv_msl.cpp"
)

compile_one() {
  local source="$1" object="$2"
  shift 2
  clang++ "$@" -c "$source" -o "$object"
}

compile_arch() {
  local arch="$1"
  local out="$BUILD_DIR/obj-$arch"
  rm -rf "$out"
  mkdir -p "$out"

  local common_flags=(
    -O2 -DNDEBUG -fPIC -std=c++17
    -fno-sanitize=undefined -fno-sanitize-trap=undefined
    -arch "$arch" -mmacosx-version-min=26.0
  )
  local glslang_flags=(
    -I "$GLSLANG_SRC"
    -I "$SHIM_DIR/override"
    -I "$GLSLANG_SRC/SPIRV"
  )
  local spirv_flags=(
    -DSPIRV_CROSS_C_API_GLSL=1
    -DSPIRV_CROSS_C_API_MSL=1
    -I "$SPIRV_CROSS_SRC"
  )
  local shim_flags=(
    -I "$MAC_DIR/Sources/ShaderCompiler/include"
    -I "$BUILD_DIR"
    -I "$GLSLANG_SRC"
    -I "$SHIM_DIR/override"
    -I "$SPIRV_CROSS_SRC"
  )

  local jobs=()
  local i=0
  local src obj
  for src in "${GLSLANG_SOURCES[@]}"; do
    obj="$out/glslang_$i.o"
    i=$((i + 1))
    compile_one "$GLSLANG_SRC/$src" "$obj" "${common_flags[@]}" "${glslang_flags[@]}" &
    jobs+=($!)
    if (( ${#jobs[@]} >= 8 )); then
      for pid in "${jobs[@]}"; do wait "$pid"; done
      jobs=()
    fi
  done
  for src in "${SPIRV_CROSS_SOURCES[@]}"; do
    obj="$out/spirv_cross_$i.o"
    i=$((i + 1))
    compile_one "$SPIRV_CROSS_SRC/$src" "$obj" "${common_flags[@]}" "${spirv_flags[@]}" &
    jobs+=($!)
    if (( ${#jobs[@]} >= 8 )); then
      for pid in "${jobs[@]}"; do wait "$pid"; done
      jobs=()
    fi
  done
  compile_one "$SHIM_DIR/shader_compiler.cpp" "$out/shader_compiler.o" \
    "${common_flags[@]}" "${shim_flags[@]}" &
  jobs+=($!)
  for pid in "${jobs[@]}"; do wait "$pid"; done

  local objects=("$out"/*.o)
  echo ">> archiving $arch (${#objects[@]} objects)"
  libtool -static -o "$BUILD_DIR/libGuiShaderCompiler-$arch.a" "${objects[@]}" >/dev/null
}

compile_arch arm64
compile_arch x86_64

echo ">> lipo universal static library"
lipo -create \
  "$BUILD_DIR/libGuiShaderCompiler-arm64.a" \
  "$BUILD_DIR/libGuiShaderCompiler-x86_64.a" \
  -output "$BUILD_DIR/libGuiShaderCompiler.a"
lipo -info "$BUILD_DIR/libGuiShaderCompiler.a"

rm -rf "$VENDOR_OUT"
mkdir -p "$VENDOR_OUT/macos-arm64_x86_64/Headers"
cp "$BUILD_DIR/libGuiShaderCompiler.a" "$VENDOR_OUT/macos-arm64_x86_64/libGuiShaderCompiler.a"
cp "$MAC_DIR/Sources/ShaderCompiler/include/shader_compiler.h" "$VENDOR_OUT/macos-arm64_x86_64/Headers/shader_compiler.h"
# SwiftPM copies every binary target's Headers/module.modulemap into one shared
# include directory, which collides with ghostty-vt's modulemap. The C target
# in Sources/ShaderCompiler provides the SwiftPM module map; keep the Clang
# module definition here under a distinct name for non-SwiftPM consumers.
cp "$SHIM_DIR/module.modulemap" "$VENDOR_OUT/macos-arm64_x86_64/Headers/shader_compiler.modulemap"

cat > "$VENDOR_OUT/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>AvailableLibraries</key>
	<array>
		<dict>
			<key>BinaryPath</key>
			<string>libGuiShaderCompiler.a</string>
			<key>HeadersPath</key>
			<string>Headers</string>
			<key>LibraryIdentifier</key>
			<string>macos-arm64_x86_64</string>
			<key>LibraryPath</key>
			<string>libGuiShaderCompiler.a</string>
			<key>SupportedArchitectures</key>
			<array>
				<string>arm64</string>
				<string>x86_64</string>
			</array>
			<key>SupportedPlatform</key>
			<string>macos</string>
		</dict>
	</array>
	<key>CFBundlePackageType</key>
	<string>XFWK</string>
	<key>XCFrameworkFormatVersion</key>
	<string>1.0</string>
</dict>
</plist>
EOF

echo ">> built $VENDOR_OUT"
shasum -a 256 "$VENDOR_OUT/macos-arm64_x86_64/libGuiShaderCompiler.a"
