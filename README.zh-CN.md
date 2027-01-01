# Gui

Gui 说：“我就是要一步一步一步一步一步一步地追到最高，我要做 Windows 上的 Ghostty”。

https://github.com/user-attachments/assets/b5013ff2-d1bd-45a0-a6ec-2fb226c59656

[English](README.md) | **简体中文**

## 配置

配置就是 Ghostty 的格式，位于 `%APPDATA%\gui\config`

## 运行要求

- Windows 10 1809（17763）及以上，x64 或 ARM64
- 安装包是自包含的：Native AOT 已把 .NET 10 运行时链接进 Gui.exe

## 目录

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

## 构建

```bash
# 应用（发布版加 -c Release）
dotnet build windows/Gui/Gui.csproj -p:Platform=x64
windows/Gui/bin/x64/Debug/net10.0-windows10.0.19041.0/win-x64/Gui.exe

# 原生内核：官方预编译的 libghostty-vt DLL，入库在 vendor/ghostty-vt/{x64,ARM64}；
# 换版本时重新安装
./build/native/get-ghostty-vt.ps1

# 安装包：测试 + 发布 + Inno Setup -> dist/Gui-<version>-<arch>-setup.exe（自包含 AOT）；
# -Platform x64,ARM64 两个架构一起打包；-Variant lite 仍可按需产出旧的框架依赖包
./packaging/build-installer.ps1 0.1.0
```

## 测试

```bash
dotnet test tests/Gui.LogicTests -c Release         # 配置、按键映射、主题、字符宽度、编码
dotnet run --project tests/Gui.AbiTests -c Release  # 结构体布局对 ghostty-vt.dll 校验
dotnet run --project tests/Gui.PerfTests -c Release # 解析 / 每帧读路径 / 滚动裁剪
./tests/perf-gui.ps1                                # 启动、shell 交接、空闲开销
./tests/perf-terminals.ps1 -Mode startup            # 与 Windows Terminal、otty 对比
./tests/osc7501.ps1                                 # 用真实窗格验证程序状态徽标
```

## 已知问题

- Windows PowerShell 5.1 在输入行按空格，浅色主题下会在行尾留一个黑块。系统自带的 PSReadLine
  2.0.0 重绘输入行时用 `ESC[40m` 显式写黑底；旧的 conhost 有一个只针对 PowerShell 的兼容 shim
  把它修正回默认背景，而 Windows Terminal / OpenConsole 在 2024 年删掉了这个 shim
  （"Remove VT color quirk for PowerShell"，microsoft/terminal#17666）。Gui 如实渲染字节流，
  所以修复在 shell 一侧：升级 PSReadLine（先启用 TLS 1.2，再
  `Install-Module PSReadLine -Scope CurrentUser -Force`）或改用 PowerShell 7；深色主题下也
  看不出来。参见 microsoft/terminal#6807。

## 致谢

**[Ghostty](https://github.com/ghostty-org/ghostty)**

Gui 与 Ghostty 项目没有隶属关系，也未获其背书。

## 第三方组件

| 组件 | 许可 |
| --- | --- |
| libghostty-vt（`vendor/ghostty-vt/*/ghostty-vt.dll`） | MIT，官方 Windows 预编译包 |
| ConPTY（`vendor/ghostty-vt/*/conpty/`） | MIT，见 `ConPTY-LICENSE.txt` |
| Symbols Nerd Font | MIT，见 `Assets/Fonts/SymbolsNerdFont-LICENSE.txt` |
| 内置主题 | Ghostty 主题集，MIT，见 `Assets/Themes/CREDITS.md` |
| 安装程序简体中文消息（`packaging/languages/`） | MIT，见目录中的许可文件 |
| Windows App SDK、Win2D、Silk.NET、Vortice | 各自的许可，见 `Gui.csproj` |

Gui 以 MIT 许可发布，见 [LICENSE](LICENSE)。
