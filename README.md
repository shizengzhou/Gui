# Gui

Gui says: "Step by step, step after step after step, I climb to the very top. I want to be Ghostty on Windows."

https://github.com/user-attachments/assets/b5013ff2-d1bd-45a0-a6ec-2fb226c59656

**English** | [简体中文](README.zh-CN.md)

## Configuration

The config is Ghostty's own format, at `%APPDATA%\gui\config`.

## Requirements

- Windows 10 1809 (build 17763) or later, x64 or ARM64
- The installer is self-contained: Native AOT links the .NET 10 runtime into Gui.exe

## Repository layout

```text
windows/      Windows 应用、共享 C# 层、平台库与 CLI
macos/        macOS SwiftPM 包与 Gui 应用
src/          Rust 核心与 C ABI 实现
include/      公共 C ABI 头文件
resources/    共享主题、字体、terminfo 与 shell 集成
vendor/       第三方预编译原生依赖
build/        原生依赖下载与 macOS 构建工具
packaging/    Inno Setup 定义、安装资源与打包脚本
tests/        C# 测试、C ABI 测试与 Windows UI 回归脚本
docs/         功能说明
site/         文档网站
```

## Build

```bash
# App (add -c Release for a release build)
dotnet build windows/Gui/Gui.csproj -p:Platform=x64
windows/Gui/bin/x64/Debug/net10.0-windows10.0.19041.0/win-x64/Gui.exe

# Native core: the official prebuilt libghostty-vt DLLs, checked in under
# vendor/ghostty-vt/{x64,ARM64}; re-install them after changing the version
./build/native/get-ghostty-vt.ps1

# Installers: tests, publish, Inno Setup -> dist/Gui-<version>-<arch>-setup.exe
# (self-contained AOT); -Platform x64,ARM64 packages both. -Variant lite still
# builds the old framework-dependent payload on request
./packaging/build-installer.ps1 0.1.0
```

## Tests

```bash
dotnet test tests/Gui.LogicTests -c Release         # config, key map, themes, cell width, encoding
dotnet run --project tests/Gui.AbiTests -c Release  # struct layouts against ghostty-vt.dll
dotnet run --project tests/Gui.PerfTests -c Release # parse / per-frame / scrollback
./tests/perf-gui.ps1                                # start-up, shell hand-off, idle cost
./tests/perf-terminals.ps1 -Mode startup            # against Windows Terminal and otty
./tests/osc7501.ps1                                 # program-status badge through a real pane
```

## Known issues

- A typed space in Windows PowerShell 5.1 leaves a black block at the end of the input line on
  light themes. The inbox PSReadLine 2.0.0 redraws the line with an explicit `ESC[40m` black
  background; old conhost builds corrected that with a PowerShell-only compatibility shim, which
  Windows Terminal / OpenConsole removed in 2024 ("Remove VT color quirk for PowerShell",
  microsoft/terminal#17666). Gui renders the stream faithfully, so the fix is on the shell side:
  upgrade PSReadLine (`Install-Module PSReadLine -Scope CurrentUser -Force`, after enabling
  TLS 1.2) or use PowerShell 7; a dark theme hides it. See microsoft/terminal#6807.

## Thanks

**[Ghostty](https://github.com/ghostty-org/ghostty)**

Gui is not affiliated with or endorsed by the Ghostty project.

## Third-party components

| Component | Licence |
| --- | --- |
| libghostty-vt (`vendor/ghostty-vt/*/ghostty-vt.dll`) | MIT, official prebuilt Windows build |
| ConPTY (`vendor/ghostty-vt/*/conpty/`) | MIT, see `ConPTY-LICENSE.txt` |
| Symbols Nerd Font | MIT, see `Assets/Fonts/SymbolsNerdFont-LICENSE.txt` |
| Bundled themes | Ghostty's theme collection, MIT, see `Assets/Themes/CREDITS.md` |
| Installer Chinese messages (`packaging/languages/`) | MIT, see the licence file there |
| Windows App SDK, Win2D, Silk.NET, Vortice | their own licences, see `Gui.csproj` |

Gui is released under the MIT licence; see [LICENSE](LICENSE).
