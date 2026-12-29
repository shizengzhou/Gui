#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
BENCH_DIR="$ROOT_DIR/native/rust/target/bench"
mkdir -p "$BENCH_DIR"

# 1. Build macOS shared libghostty-vt for C# P/Invoke from the official xcframework static library.
A="$ROOT_DIR/src/Gui.macOS/Vendor/ghostty-vt.xcframework/macos-arm64_x86_64/libghostty-vt.a"
if [[ ! -f "$A" ]]; then
  "$ROOT_DIR/scripts/native/fetch-ghostty-vt-macos.sh" 1.0.2
fi
if [[ ! -f "$BENCH_DIR/libghostty-vt.dylib" ]]; then
  clang -dynamiclib -arch arm64 -Wl,-force_load,"$A" -o "$BENCH_DIR/libghostty-vt.dylib"
fi

# 2. Build Rust core and native Rust example in release.
cargo build --manifest-path "$ROOT_DIR/native/rust/Cargo.toml" -p gui-core-ffi --release
cargo build --manifest-path "$ROOT_DIR/native/rust/Cargo.toml" -p gui-core --release --example session_bench

# 3. Locate Homebrew or standard dotnet runtime root for direct apphost execution.
if [[ -z "${DOTNET_ROOT:-}" ]]; then
  if [[ -d /opt/homebrew/opt/dotnet@10/libexec ]]; then
    export DOTNET_ROOT=/opt/homebrew/opt/dotnet@10/libexec
  elif ls -d /opt/homebrew/Cellar/dotnet@10/*/libexec >/dev/null 2>&1; then
    export DOTNET_ROOT="$(ls -d /opt/homebrew/Cellar/dotnet@10/*/libexec | head -n 1)"
  elif command -v dotnet >/dev/null; then
    DOTNET="$(command -v dotnet)"
    export DOTNET_ROOT="$(dirname "$(readlink -f "$DOTNET")")"
  fi
fi

export GUI_CORE_NATIVE="$ROOT_DIR/native/rust/target/release/libguicore.dylib"
export GUI_GHOSTTY_DLL="$BENCH_DIR/libghostty-vt.dylib"

# 4. Build and run C# benchmark (JIT, native host architecture).
dotnet build "$ROOT_DIR/tests/Gui.CoreBench/Gui.CoreBench.csproj" -c Release
APP="$ROOT_DIR/tests/Gui.CoreBench/bin/Release/net10.0/Gui.CoreBench"
if [[ ! -x "$APP" ]]; then
  dotnet run --project "$ROOT_DIR/tests/Gui.CoreBench/Gui.CoreBench.csproj" -c Release
else
  "$APP"
fi

# 5. Run native Rust in-process example.
echo "=== native Rust session_bench ==="
"$ROOT_DIR/native/rust/target/release/examples/session_bench"
