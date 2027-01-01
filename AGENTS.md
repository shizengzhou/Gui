﻿# CODEBUDDY.md

This file provides guidance to CodeBuddy Code when working with code in this repository.

## Repository layout

```
Gui.slnx                          # solution (new XML .slnx format), platforms: ARM64 / x64 / x86
windows/Gui.Core/                 # platform-neutral C# layer (Gui.Core.csproj, net10.0, AnyCPU)
  Config/                         #   config parser/schema, terminal profiles
  Interaction/                    #   selection, palette and pointer rules
  Keys/                           #   TerminalKey, KeyMap, keybinds, action catalog
  Settings/                       #   settings view models (no UI types)
  Terminal/                       #   GhosttyNative, themes, snapshots, VT pure helpers (Tap, WindowSizeQueries)
  Text/                           #   cell widths, box drawing, block elements, font catalog
  Theme/                          #   ThemeTokens design tokens, TerminalTheme, Contrast, Rgba
  Diag.cs, Strings.cs             #   startup/crash logging and localized strings
windows/Gui/                      # WinUI 3 application project (Gui.csproj) — references Gui.Core
  App.xaml(.cs)                   # Application entry point; resolves config/theme, creates MainWindow
  MainWindow.xaml(.cs)            # thin shell: sizes/centers the window, attaches the Workspace
  Features/                      # the WinUI/Windows half of the terminal app (Terminal/Workspace/Settings/Platform, see the table below)
  Assets/app.ico                  # app icon, embedded in Gui.exe and the setup
  app.manifest                    # OS compatibility + PerMonitorV2 DPI
  Properties/PublishProfiles/     # win-x64 / win-x86 / win-arm64 .pubxml
windows/Gui.Windows/              # Windows 平台适配库，不包含 WinUI 控件；AppServices/ 收纳原 Gui.Core 的
                                  #   OS 级服务 (WindowState/IpcServer/IpcProtocol/Updater/NewTabLaunch/
                                  #   RestoredCommand/SnapshotCache)
windows/Gui.Cli/                  # Windows 配套命令行项目
windows/Gui (Package)/            # 旧 MSIX 项目，保留但不加入解决方案
macos/                            # macOS SwiftPM 包：GuiCore 绑定、Gui 应用、GuiCoreTests/GuiTests
src/gui-core/                     # Rust 核心 crate
src/gui-core-ffi/                 # Rust C ABI crate
Cargo.toml / Cargo.lock           # Rust 工作区入口
include/                          # 公共 C ABI 头文件
resources/                        # 共享主题、字体、terminfo 与 shell 集成
vendor/ghostty-vt/                # 官方预编译 libghostty-vt 与 ConPTY（Windows）
build/GuiCore.Native.targets      # MSBuild Rust 原生构建集成
build/macos/                      # macOS 应用与原生库构建工具
build/native/                     # libghostty-vt 依赖下载脚本
packaging/                        # Inno Setup 定义、安装资源与打包脚本
tests/                            # C# 测试项目、C ABI 测试及 Windows UI 回归脚本
site/                             # 文档网站
docs/                             # 功能说明
```
The app is **unpackaged** (`WindowsPackageType=None`) and **self-contained** for the Windows App
SDK (`WindowsAppSDKSelfContained=true`), the same deployment shape as the native project this UI
was ported from. There is no MSIX, no deploy step and no `shell:AppsFolder` activation: building
the project and running the exe is the whole story.

`Gui.Core` holds everything that has no UI or Windows dependency so another front end can reuse
it; the WinUI app supplies the platform half (`WindowsKeyMap`, `WindowsFontCatalog`,
`WindowsSystemTheme`, and `Gui.Windows/Theme.cs`, the `Windows.UI.Color` facade over `ThemeTokens`).
`tests/Gui.LogicTests/CoreBoundaryTests.cs` fails if a WinUI/WinRT/Windows SDK reference leaks
into `Gui.Core`'s assembly references. The app, the CLI and the test projects reference
`Gui.Core` as a project instead of linking its sources.

**Convergence freeze (decided 2027-01-01, see `docs/guicore-convergence-plan.zh-CN.md`):**
`Gui.Core` no longer takes new platform-neutral logic — new logic goes into the Rust
`gui-core` crate and its C ABI, following the M0–M4 milestones below. OS-level services
live in `Gui.Windows/AppServices/`; the `Native/` bindings are the future `Gui.Native`.
PTY: ConPTY gets a built-in Rust backend (`gui-core/src/termio/pty/windows.rs`), not a
host-callback bridge. Settings view models stay in `Gui.Core` until the M4 split resolves
them; the Windows cutover (M1 remainder) waits until the port waves (M2/M3 remainders)
are finished.

## Commands

Always pass an explicit `Platform` (x64 is the practical default); the solution has no AnyCPU
configuration and the app/CLI csproj `Platforms` are `x86;x64;ARM64` (`Gui.Core` builds AnyCPU
and the solution maps each platform onto it). The RuntimeIdentifier follows `Platform`
(`win-x64` / `win-x86` / `win-arm64`), so the output lands in a RID subfolder.
`x86` builds but has no native core, so it is not packageable — see
"Native dependency: libghostty-vt".

```bash
# Build
dotnet build windows/Gui/Gui.csproj -p:Platform=x64

# Run (no packaging, no deploy)
windows/Gui/bin/x64/Debug/net10.0-windows10.0.19041.0/win-x64/Gui.exe

# Theme picker (tsp's layout): All/Light/Dark chips, the highlighted theme's colors and a
# sample on the right, Enter writes the matching half of "theme" into the config. When the
# output is redirected the names are printed instead.
gui +list-themes

# ABI contract test (no WinUI, no NuGet packages)
dotnet run --project tests/Gui.AbiTests -c Release

# Unit tests (no WinUI; includes the repository encoding check)
dotnet test tests/Gui.LogicTests -c Release

# Performance regression, headless pipeline (libghostty-vt parse / per-frame read
# path / scrollback). First run on a machine records the baseline with --save.
dotnet run --project tests/Gui.PerfTests -c Release

# Performance regression, GUI side (start-up, shell hand-off, idle CPU, private bytes);
# builds Release for the host architecture (x64 / ARM64, override with -Platform) unless
# -NoBuild, records the baseline with -Save. The churn phases ask
# the app for a "gc" on its control pipe before each reading; splitRetainedMb is the growth
# between two equal open/close rounds, so a pane that stays alive after closing shows up
# while GC lag and the allocator's high-water mark do not.
./tests/perf-gui.ps1

# Compare Gui with the Windows Terminal and otty installed on this machine: start-up to
# window, idle CPU/private bytes, and a fixed flood through the pane (tests/perf-emitter)
./tests/perf-terminals.ps1 -Mode startup
./tests/perf-terminals.ps1 -Mode emit

# PTY read throughput across 13 vtebench-style escape-sequence scenarios (cursor motion,
# SGR/dense cells, scrolling regions, sync, unicode). Feeds each payload through a real
# Gui pane over ConPTY and reports throughput, CPU, drain and end-to-end; -Dat writes a
# gnuplot-style file. Complements perf-emitter (plain ASCII) and Gui.PerfTests (headless).
./tests/perf-pty.ps1 -MB 64 -Runs 3
./tests/perf-pty.ps1 -Scenario dense,unicode -Dat results.dat

# OSC 7501 program-status badge: feeds reports through a real pane and reads the header
# back with UI Automation (blocked + message, working + progress, cleared)
./tests/osc7501.ps1

# Pane context menu vs. a caption press: opens Copy/Paste with a real right-click, presses
# the native drag band, and reads the menu items back through UI Automation. The drag bars
# are layered child windows, so the flyout's light dismiss never sees that press.
./tests/flyout-dismiss.ps1

# Chrome hover vs. lost pointer exits: deactivating raises no PointerExited, and a click whose
# exit is processed first strands the template in its pressed face (the hover colour). Either
# way a chip used to stay lit. The check hovers New Tab, switches the foreground away, then
# clicks it and jumps onto the native drag band, reading the chip pixel back each time.
./tests/hover-clear.ps1

# The keyboard after a third-party switcher: PowerToys' Alt+` (Window Hopper) raises a window
# with BringWindowToTop + SetForegroundWindow and then SetFocus on the *frame*, which parks
# the keyboard outside the WinUI input site and loses every key until a click. The frame's
# WM_SETFOCUS hands the keyboard to the input site instead, the way Windows Terminal's
# IslandWindow does. The check runs the same sequence at a real window and reads the focus
# back with GetGUIThreadInfo: it must still be an InputSiteWindowClass window.
./tests/activation-focus.ps1

# Split layout: repeated splits in one direction, then closing the pane at the opposite
# end, must leave every survivor laid out across the window. A stale animation clip used to
# blank the far half; the check pins all four chords and verifies each survivor's header.
./tests/split-layout.ps1

# The action catalog's parity, from the outside: the palette must list every catalog row
# with the chord the key map leaves active, the New Tab row must add a tab when clicked, and
# the Ctrl+Shift+T default chord must run the same registry. The rows and the shortcut
# groups come from one table (Gui.Core/Keys/ActionCatalog.cs), so a missing entry fails only here.
./tests/action-catalog.ps1

# Tab rename, from the outside: the tab menu's Rename row opens the same text prompt as the
# window title, prefilled with the title on the chip, and the committed value pins the chip
# (an empty one hands it back to the shell). Reached through a real right-click on the chip
# and read back through UI Automation.
./tests/tab-rename.ps1

# Fullscreen, from the outside: Ctrl+Enter has to take the strip this app draws in place of a
# title bar (tab chips and the three window buttons) off screen and fill the monitor, and the
# same chord has to put the window back on the exact rect it had - maximized or not. Without
# that the window stayed at the screen's bounds and fullscreen looked impossible to leave. The
# probe asks for per-monitor-v2 awareness before it measures, because GetWindowRect virtualizes
# below that and the numbers mix two scales.
./tests/fullscreen.ps1

# The close-confirmation dialog, from the outside: "confirm-close-surface = always" puts a
# ContentDialog on window close, and Enter must activate its default Close button. A window
# root PreviewKeyDown marking Enter handled used to keep the window open. The check drives the
# real dialog through UI Automation and sends Enter with SendInput; it needs the foreground to
# itself, so no other Gui instance may be running.
./tests/close-dialog-enter.ps1

# The config-problems notice, from the outside: a config with one unknown key opens the
# ContentDialog whose default button is "Ignore", and Enter has to dismiss it. The window
# root's PreviewKeyDown used to encode Enter to the shell and mark it handled, so the dialog's
# default button never saw the key. The check waits for the real dialog through UI
# Automation, sends Enter with SendInput and requires the dialog to go while the window stays.
./tests/config-dialog-enter.ps1

# Settings opens in a window of its own, from the outside: Ctrl+, adds a second top-level
# window titled "Settings" while the terminal keeps its tabs, a second Ctrl+, reuses that
# window, and closing it leaves the terminal window and its shells alone. A config reload in
# the terminal window must leave the foreground there (the settings page rebuild used to hand
# focus back to its own owner, and focusing a background window activates it) and keep the
# launch flags: a settings window that reloaded without --language flipped the whole process
# to the system language. Read back through UI Automation, resolved from the XAML content
# child window; like the dialog check it needs no other Gui instance running.
./tests/settings-window.ps1

# The companion CLI, as a process: every +action with redirected output must keep its exit
# code and text — Program's dispatch, +show-config's file selection, +new-tab's parse errors
# before it talks to the app, and the redirected shapes of the two list commands.
./tests/cli.ps1

# Installers: tests, publish and Inno Setup in one step; the version is stamped into the
# exe, the setups and their file names. Native AOT links the .NET 10 runtime into
# Gui.exe, so a version yields one self-contained setup per architecture
# (dist/Gui-<version>-<arch>-setup.exe); -Platform x64,ARM64 builds both (two setups,
# which is what a release publishes). The framework-dependent `-lite` payload is still
# buildable with -Variant lite (or both), but it is no longer a release artifact.
./packaging/build-installer.ps1 1.2.3

# The native core: the official prebuilt libghostty-vt Windows zips, checksummed and copied
# into vendor/ghostty-vt/{x64,ARM64}, where they are checked in. Re-run after changing the
# version, then re-run the ABI contract test before committing.
./build/native/get-ghostty-vt.ps1
```

`tests/Gui.AbiTests` compiles the real `Gui.Core/Terminal/GhosttyNative.cs` (through the
`Gui.Core` project reference) and verifies every struct
layout and option constant against `ghostty_type_json()` from
`vendor/ghostty-vt/x64/ghostty-vt.dll`. It then runs a behavioural smoke check on the same DLL:
a terminal is fed 5,000 lines (CRLF, plus a bare-LF run that must wrap into more rows) and the
scrollback caps are asserted through `ghostty_terminal_set` / `ghostty_terminal_get`. Set `GUI_GHOSTTY_DLL` to test a different
build of the DLL. Exit code 0 = pass, 1 = ABI mismatch.

`tests/Gui.LogicTests` references `Gui.Core` — the config parser and schema,
the key map and its bindings, the theme helpers, the cell-width rules, shell integration and
profile discovery, the OSC 7501 tracker, window state, the IPC protocol — and links the few
Windows-only sources that stay in the app (`WindowsKeyMap`, `WindowsSystemTheme`, `DragBar`,
`GlobalHotkey`, `RegistryPath`) plus the CLI's commands, so a test breaks when the code it
covers breaks. It covers the config surface, keybindings,
theme resolution, cell widths, the pointer's click-repeat and drag rules, the log level
parsing, the UTF-8 BOM + CRLF rule for every source file in the repo and the `Gui.Core`
boundary (`CoreBoundaryTests`: no WinUI/WinRT/Windows SDK references in the core assembly). A
DirectWrite shaping test also proves the OpenType tag packed for `font-feature` is one the
renderer accepts: Arial's `smcp` changes the glyph, while a byte-swapped tag is silently dropped.

`tests/Gui.PerfTests` is the release performance harness: it references `Gui.Core` for the same
`GhosttyNative.cs` / `CellText.cs` the app uses and measures parse throughput for plain, SGR and
Unicode output, the cost of the per-frame render-state walk (rows, cells, style, colours, text)
and scrollback trimming plus the retained private bytes. `--only <prefix>` limits a run,
`--save` writes `tests/Gui.PerfTests/baseline.json` and a plain run fails (exit 1) when a metric
is more than 25% worse than that baseline. `tests/perf-gui.ps1` covers what only a window shows:
process start to window, shell hand-off, idle CPU (caret blink, IME anchor) and private bytes,
with the same save/compare flow against `tests/perf-gui-baseline.json`. Both baselines are
per-machine and git-ignored: record them with `--save` / `-Save` on the machine that gates a
release (or on a dedicated CI runner), otherwise the harness only reports numbers.

`tests/perf-terminals.ps1` puts Gui next to the Windows Terminal (`wt.exe`), WezTerm
(`wezterm.exe`), otty (`otty.exe`), Rex (`Rex.exe`) and Kero (`Kero.exe`) installed on the
machine: process start
to a visible window, idle CPU and private bytes with a prompt on screen, and a fixed 64 MiB
flood written by `tests/perf-emitter` (built on demand and copied to %TEMP% along with its
runtime files). Every pass measures a maximized window - Gui through `maximize = true` in its
launch config, Windows Terminal through `-M`, and any window that does not arrive maximized is
maximized with ShowWindow (otty restores its own window state; a restored fullscreen window
covers the work area too and is accepted) - and the window rect is checked against the
monitor's work area, so a window that stayed windowed is reported instead of quietly measured.
Read the
flood numbers with the buffering difference in mind: Gui's reader thread takes the pipe and
queues the backlog for the UI thread, so its MB/s is pipe acceptance and its peak private
bytes show the queue, while Windows Terminal parses on its UI thread and stays flat - the
end-to-end column (emit + drain) is the comparable one. Windows are measured in the foreground
because a background window is composited, and in a terminal that parses on the UI thread also
processed, at a throttled rate. otty restores its own window set and ignores `--command` while
doing so, so its flood is opt-in (`-OttyPaste`, only with a single otty window) or pasted by
hand from the command the script prints. WezTerm's tabs and splits take their shell from a
launch config's `default_prog`, which the script points at `-Command` through a wrapper that
otherwise runs the user's own config, and its flood is pasted into the maximized shell. Rex
runs every measured window as a fresh session on the shared rex-server (driven through the
`rex` CLI: `window new`, `split`, `send`, `kill`), counts its layout through `rex block ls`
because the shells live under the server rather than the client, and restores the client's
session/recents/window state files afterwards; its CPU column is the client's rendering cost,
since the VT parsing happens in the shared server and is not counted. Kero is the same shape
on its own `kerod` daemon (driven through the `kero` CLI: `new`, `split`, `send`, `close`),
counts its layout through `kero ls`, keeps its sessions in a fixed `gui-perf` project so a run
adds no per-directory sidebar entry, and is likewise measured by its client process only.

`tests/osc7501.ps1` covers the OSC 7501 badge from the outside: the parser is unit-tested in
`tests/Gui.LogicTests`, but only a window shows that a report turns into the pane header's
state. Each scenario starts its own Gui with `TEMP` and `APPDATA` pointed at a scratch
directory, feeds the escape sequence from a pwsh script started in the pane, and reads the
header back through UI Automation instead of comparing pixels. A `state=blocked` report needs
a `kind` to be worth showing — without one the header stays empty, which the script pins down.
The XAML content lives in a child window of the top-level one, so the UIA tree is queried from
that child (`Get-ContentWindow`), and it is resolved on every probe because the child appears a
moment after the window.

`.editorconfig` pins formatting (space indent, CRLF, UTF-8 BOM, four spaces in `.cs`) and a
small set of IDE style suggestions; code-style enforcement is off in the build. IDE0005 is the
one rule that would otherwise only live in the editor, so `.githooks/pre-commit` runs
`dotnet format` over the staged C# files, re-stages what it fixed and stops the commit on
anything it cannot fix; enable it once per clone with `git config core.hooksPath .githooks`.
CI repeats the check with `--verify-no-changes` as the backstop for commits made without the
hook. `.github/workflows/ci.yml` builds the solution and runs both test suites on Windows.

`src/` 下的旧打包项目目录仍含空格和括号，shell 命令中的路径必须加引号
（例如 `cd "windows/Gui (Package)"）。

## Bug fixes and regression tests

Every bug that a test can cover gets a regression test together with the fix: the test has to
fail without the change and pass with it, so the same bug cannot come back unnoticed. Pure
logic (config parsing, keybinds, selection and cell rules, state machines, geometry, protocol
parsing) belongs in `tests/Gui.LogicTests`, the native surface in `tests/Gui.AbiTests`, and
behavior that only a window shows in the PowerShell harnesses (`tests/perf-gui.ps1`,
`tests/osc7501.ps1`, ...). Name the test after the symptom it pins down. When a failure truly
cannot be tested in this repo, say so in the change description and record the manual check
that was used instead.

Expectations must come from an external oracle — the protocol or format specification, the
vendor header (`dwrite.h` pins `DWRITE_MAKE_OPENTYPE_TAG('c','c','m','p')` to `0x706D6363`), or
the real consumer's behavior — never from whatever the implementation under test happens to
produce. A test that asserts a constant the implementation itself defines is tautological: it
stays green when the implementation and its "expected" value are changed wrong together, which
is exactly how `font-feature` was silently broken when terminal text moved to DirectWrite.
Byte order, ABI layout and wire formats also need a behavioral assertion against the real API
(Arial's `smcp` reshapes a glyph through DirectWrite only when the tag is packed correctly). A
migration commit that edits both the implementation and the existing expectations is a red
flag: verify the new expectations against the source of truth instead of making the old test
compile.

## Diagnostics

`Gui.Core/Diag.cs` writes one record per line to `%TEMP%\gui-startup.log`:

```
2026-11-05 22:05:08.319 INFO  [tap] in 30 | 1B 5B 3F 32 35 6C ... |.[?25l...|
--- session pid=20568 started=2026-11-05T22:08:35 level=Info ---
```

- Verbosity comes from `GUI_LOG`: `debug`, `info` (default), `warn`, `error`, `off`. An
  unknown value keeps the default so a typo cannot silence the log.
- The file is rotated to `gui-startup.log.1` once it passes 2 MB, and each run starts with
  a session header so several sessions can share the file.
- `Diag.Guard` wraps the callbacks XAML invokes; an exception there is a fail-fast
  (0xC000027B) with no managed stack, so it is logged instead of crashing the app.

Two optional debug switches, both also in the command palette:

- **Debug tap** (`debug-tap = true` in the config, `GUI_TAP=1`, or the palette row)
  records the raw byte stream in both directions as hex, which is what Windows Terminal
  shows in its "debug tap" pane.
- **Crash dumps** (`crash-dumps = true`, or the palette row) registers the app under
  `HKCU\Software\Microsoft\Windows\Windows Error Reporting\LocalDumps` with `DumpType=2`
  (full dump), so a fail-fast leaves a dump in `%TEMP%\gui-dumps`.

## Terminal app pipeline

A shell runs inside a Windows pseudoconsole, the byte stream is parsed by libghostty-vt, and the
resulting cell grid is drawn with Win2D.

| Path | Role |
| --- | --- |
| `Gui.Core/Config/Config.cs` | Ghostty-shaped text config in `%APPDATA%\gui\config` |
| `Gui.Core/Theme/ThemeTokens.cs` (+ `Gui.Windows/Theme.cs`) | Design tokens; two app palettes plus a separately resolved window palette (WinUI colour facade in the app) |
| `Gui.Core/Theme/TerminalTheme.cs` | Loads bundled and user Ghostty themes into a 256-color palette |
| `Gui.Core/Native/GuiCoreTerminalSession.cs` | Rust core session facade + host-owned ConPTY + shell process + reader thread |
| `Gui.Windows/ConPty.cs` | `CreatePseudoConsole` + `CreateProcess`, pipe reader/writer |
| `Gui.Core/Terminal/GhosttyNative.cs` | P/Invoke surface for `ghostty-vt.dll` |
| `Gui.Core/Terminal/ShellIntegration.cs` | PowerShell and bash prompt hooks (OSC 133 + OSC 7) and the OSC 133 mark parser |
| `Gui.Windows/Shell/ShellProfiles.cs` | Git for Windows' own `bash.exe`, found through the registry the way Windows Terminal finds it |
| `Assets/shell/bash.bash` | The bash rc file: login profile, prompt marks, OSC 7 from `PROMPT_COMMAND`, `PS0` command mark |
| `Gui.Core/Keys/KeyMap.cs` (+ `Keys/TerminalKey.cs`) | Platform-neutral key identity → libghostty-vt physical key codes |
| `Gui.Windows/Input/WindowsKeyMap.cs` | `VirtualKey` → `TerminalKey` and the active layout's text/unshifted codepoint |
| `Gui.Core/Keys/ActionCatalog.cs` | One entry per action a `keybind` line can name: id, label, shortcut hint, palette membership, shortcut group, `all:` scope and `performable:` precondition |
| `Features/Platform/ShellIcon.cs` | Extracts the shell's own icon for the pane header / tab chip; used as Windows supplies it — never recolored per theme, and no plate or outline is put behind it |
| `Rendering/TerminalRenderer.cs` | Win2D renderer for a render state |
| `Features/Terminal/TerminalPane.cs` (+ `.Search`, `.Input`, `.Mouse` partials) | One terminal surface: frame, header, session, selection, focus |
| `Gui.Windows/Win32.cs` | The user32/comctl32/dwmapi entry points more than one file needs |
| `Features/Workspace/Workspace.cs` (+ `.Split`, `.Palette`, `.Settings*`, `.Keybinds`, `.Actions`, `.Drag`, `.Window` partials) | Window chrome, tabs, split tree, command palette, settings page, IME host |
| `Features/Settings/SettingsWindow.cs` | The settings window: a plain window hosting a settings-only workspace |

Key invariants (they are easy to break and produce crashes or blank screens):

- Every native terminal call is serialized: PTY bytes are queued by the reader thread and only
  drained on the UI thread, where `ghostty_terminal_vt_write` and `ghostty_render_state_update`
  never overlap.
- Callbacks (write-pty, title, pwd) fire *inside* `ghostty_terminal_vt_write`, so they must not
  re-enter the terminal through anything but the intended read APIs.
- `ghostty_terminal_set` takes the value *as typed by the option*: callback options want the
  function pointer itself, color options want a pointer to an `Rgb`.
- `GhosttyRenderState` is incremental: `updateRenderState()` consumes the dirty state, and
  `CanvasControl` clears its surface before every `Draw`, so the renderer always paints a frame.
- `background-image` is painted by the pane on a `CanvasControl` behind the *whole* frame
  (header band and padding included), so the grid canvas has to stay transparent while that
  layer is up — its own opaque clear would hide the picture again.
- The row iterator must be bound with `GHOSTTY_RENDER_STATE_DATA_ROW_ITERATOR` before the first
  `row_iterator_next`, or the first call faults.
- Sized structs (`GhosttyStyle`, `GhosttyRenderStateCursor`, `GhosttySelection`, `GhosttyGridRef`,
  …) need their `Size` field set before being passed to a get/set call.
- `ConPty.BeginRead()` must be called after subscribing to `OutputReceived`, otherwise the shell
  banner is read and dropped before anyone listens.
- Shell icons are extracted with GDI (any thread) but decoded into a `BitmapImage` on the UI
  thread; creating the image source on a worker thread makes the icon silently fall back to the
  MDL2 glyph.

## Window chrome and panes

The window has no system title bar: `Workspace.Attach` calls
`OverlappedPresenter.SetBorderAndTitleBar(true, false)` and draws the 38 DIP header itself in the
top layout. The side placements have no title bar at all: the island starts at the window's own
6 DIP inset and the header element shrinks to a 32 DIP strip at y=7 that carries only the caption
buttons, so they sit in the pane header's band and share the centre line with the pane's action
buttons. With `pane-header = hidden` that band is gone wherever the island runs under the
buttons — a left-hand rail, and a right-hand one once it is collapsed — so
`Workspace.UpdateCaptionCorner` fills a plate in the terminal's surface colour behind them
(rounded to the island's corner, square in compact mode, with the close button's rounding moved
to the plate). An open right-hand rail keeps the buttons on its own top row instead, and a
collapsed rail drops its expand button entirely — it would have no band to sit in — leaving
`Ctrl+Shift+B` and the palette row as the way back.

The caption is Win32's, and (except for the three window buttons) it is not a region or a XAML
handler either. `Gui.Windows/Window/DragBar.cs` registers a window class and creates a layered child window per
drag strip — the same trick Windows Terminal's `NonClientIslandWindow` uses: the window covers the
empty part of the band, answers WM_NCHITTEST with HTCAPTION itself and forwards the non-client
button messages to the top-level window, so the system's own move loop runs the drag (snapping,
drag-to-restore, double-click maximize, the system menu, and the pointer followed exactly — a
caption region or a press forwarded from XAML is served by WinUI, whose drag steps in DIPs at the
pointer's frame rate and trails the cursor at a high DPI). `Workspace.UpdateDragBar` places two
bars while the chrome moves: the strip right of the chips in the top layout, the rail's header row
right of its buttons, and the settings title band while the page is open. Each bar stops short of
the chips and the buttons, so those keep their own input, and the bars are re-placed from every
layout pass, tab scroll and page switch. Pane headers in the topmost row also get a bar over the
gap between the split grab and the action buttons, but panes below them in a horizontal split do
not: a lower pane's header is where a centred ContentDialog opens, and a native bar above the XAML
island cannot be covered by the dialog or its smoke layer. XAML gets no pointer events while the
cursor is over a bar, so `DragBar.PointerOverChanged` makes the workspace reconcile the pane
hover against the real cursor (`TerminalPane.SyncHover`), and `PointerExited` keeps the hover
when the cursor is still inside the pane. The
three window buttons stay `Close`/`Maximize`/`Minimize` regions: they keep their painted hover and
give the Windows 11 snap-layouts flyout. While the system runs a move loop the bars are hidden
(`WM_ENTERSIZEMOVE`; `WM_EXITSIZEMOVE` puts them back): a layered child window is one more surface for DWM to
composite on every step of the move, which is what makes the desktop window manager spike while a
window is dragged.

A tab owns a binary split tree; each split becomes a nested two-cell `Grid` (6 DIP spacing) so no
empty cells are laid out. Three invariants keep the rebuild safe:

- `Ctrl+Shift+B` hides and shows the tab rail. The top layout has no rail, so the chord does
  nothing there.

- The pane's own border is the rail's splitter: a `ResizeGrip` strip (a `UserControl`, because
  the cursor lives behind `UIElement.ProtectedCursor`) sits in the body grid over the boundary —
  8 DIP in the gap, 2 DIP over the pane — and its drag becomes the rail's width. It clamps to
  its floor, to 480 DIP, and keeps 320 DIP for the panes; the drag end saves the width under
  the current side's key (`sidebar-width-left` / `sidebar-width-right`) so the two sides stay
  independent. The strip paints nothing at all — the border is already drawn and the resize
  cursor is the only cue. Collapsing the rail hides the strip. The floor is 160 DIP for a left
  rail and `2 * tool button + 3 * caption button` for a right one, which shares its top row
  with the caption buttons. Moving the rail to the other side reads that side's own saved
  width and re-clamps it with the new side's floor before the chrome is rebuilt (and saves
  it), so a left rail dragged to 160 does not land on the right at 160.
- XAML keeps a removed subtree alive until it has been laid out, so `AddChild` detaches a pane
  from its live parent *and* from the grids the previous pass built.
- Close animations keep the outgoing pane's element and split grid alive; `Relayout` settles them
  first and refuses to nest (`_relayouting`).
- A pane's visual can outlive its `TerminalPane`, so `Close()` unhooks every canvas handler and
  stops the reader thread before dropping the session.

Splits can be rearranged with the mouse, matching Ghostty 1.4: the pane header itself is the
grab bar once the tab has two or more splits (`drag-handle = auto`; `always` keeps it draggable
on a lone pane too, `never` turns the drag off). Only the shell icon and the cwd text are the
grab area and show the move cursor — the text block is left-aligned so it measures to its
visible glyphs, which makes the area follow the path after a `cd` — while the rest of the band
and the action buttons keep the arrow. `Border` is sealed and `UIElement.ProtectedCursor` can
only be set from a subclass, so the band and the actions host are cursor-only `Grid` subclasses.
With `pane-header = hidden` the band is gone, so three faint dots at the top centre of the
surface stand in as the grab handle (shown only while the pane is draggable, and dragging them
starts the same flow as the header). The handle's hit area is the dots themselves — 3 dots of
3 DIP with 5 DIP between them, a 19x3 DIP strip 3 DIP below the top edge — so the rest of the
surface keeps its own input. It is only painted while the pointer is in the pane's top hover
band (Ghostty's reveal rule: the top 20% of the pane, never less than 12 DIP) or while a press
holds it, and it stays up for the whole drag because hiding it would drop the pointer capture.
Grabbing the header and dragging hands over the whole tile to `Features/Workspace/Workspace.Drag.cs`, which
translates the pointer into the surface host and paints a floating card plus a soft accent
overlay over the half of the target split the pane will take — the side is whichever offset from
the target's centre dominates. Dropping lifts the leaf out of the split tree and re-inserts it
beside the target, so the pane keeps its live session and the shell, scrollback and working
directory travel with it. Esc or a lost capture cancels, hover focus is suppressed while the
drag runs, and a zoomed tab (which paints only one pane) refuses the drag.

## Settings window

Settings is a window of its own, not a layer over a terminal. `Features/Settings/SettingsWindow.cs` owns it:
a plain `Window` (not a `MainWindow`, so it stays out of "window-save-state" and out of the
window `gui +new-tab` targets) holding a `Workspace` built with `settingsOnly: true`. That mode
skips the tab the workspace would otherwise open, builds the settings layer as the whole window
and never asks "confirm-close-surface" — there is no shell to interrupt. The window is a
singleton: a second Ctrl+, restores and activates the open one instead of opening another that
would write the same file.

Two consequences are easy to break:

- A settings window has no panes, so every handler that used to refresh them
  (`RefreshPaneFonts`, `RefreshPaneVisuals`, the direct `_tabs` loops, and the ones that only
  wrote the file) ends with `BroadcastSettingsChange()`. It reloads the terminal windows through
  `App.ReloadOtherWindows`, debounced by 250 ms because the slider and number fields fire on
  every step, and `SettingsWindow` flushes a pending one when the window closes. Without it a
  setting would only live in the file until the next restart.
- The page is built after the font list is ready, so the chrome behind it is collapsed until
  `ActivateSettingsTab` runs, and `OnKey` returns early in a settings-only workspace: nothing may
  open a tab, a window or the palette in a window that has no terminal. A config change from a
  peer window rebuilds the page only while no dialog, flyout or shortcut capture owns it
  (`RefreshSettingsPageIfStale`), so an edit in progress is never thrown away. The build runs one
  turn after `Attach`, queued at `DispatcherQueuePriority.Low`: the page is a few hundred controls
  and the window has not painted yet when `Attach` returns, and building it inline in the Ctrl+,
  handler (window creation, `Workspace`, chrome and page in one turn) is what made the shell draw
  its busy cursor over the pointer.

The settings window is not a terminal, so two window settings deliberately do not reach it:
it always uses the compact frame (`Workspace.CompactDensity` forces it for `_settingsOnly`),
so the page fills the window edge to edge whatever the terminal windows do; and
`ApplyBackgroundOpacity` returns early for it, so the page stays one opaque surface instead of
showing the window backdrop around itself. Its `background-opacity` and `window-backdrop`
choices still reach the terminal windows through the usual broadcast.

## Quick terminal

The quick terminal (the palette's Quick terminal row, or a `global:` keybind the user adds)
is a second, frameless window anchored to a screen edge that is hidden rather than closed, so
its shell and scrollback survive between toggles.
`Features/Terminal/QuickTerminal.cs` owns it, `Gui.Core/Terminal/QuickTerminalGeometry.cs` (no WinRT types, covered by
`tests/Gui.LogicTests`) decides where it lands.

- The chord is a global keybind: `Keybinds.Global()` reports the `global:` lines still in
  effect and `Gui.Core/Keys/GlobalKeys.cs` registers them with `RegisterHotKey` (through
  `Gui.Windows/Input/GlobalHotkey.cs`) on a hidden message window owned by the UI thread. There is no
  default chord: until the user binds one, the command palette row is the only way in. A
  chord another application already owns logs a warning.
- `GlobalKeys` is the process-wide owner of every `global:` chord (not just this one):
  `App` applies it at start-up and a real window re-applies it on config reload; the quick
  terminal's workspace deliberately skips the call because its config is rebuilt without the
  launch overrides. A fired chord runs `Workspace.RunGlobalAction` on `App.ActiveWorkspace`
  (`all:` semantics), and `toggle_quick_terminal` also works when no window is open.
  `RegisterHotKey` takes the chord away from the focused window, so a `global:` binding is
  never also handled by the local key path.
- The window is built lazily on the first toggle, with a `Workspace` in quick mode: the
  header is collapsed (no caption buttons, no tab strip, no tools, no drag band), density is
  forced compact so the surface is flush with the window, and Alt+F4 hides it instead of
  closing the shell. `TabPosition` and `window-show-tab-bar` from the file are ignored.
- `quick-terminal-position` picks the edge, `quick-terminal-size` the extent (`50%`,
  `300px`, or `primary,secondary`; pixel values are DIPs scaled by the monitor DPI), and the
  defaults are Ghostty's 400-pixel primary axis. `quick-terminal-screen` chooses the monitor
  under the pointer (`mouse`, default) or the primary one. The slide honours
  `quick-terminal-animation-duration` (0 disables it), and `quick-terminal-autohide`
  hides the window on deactivation.
- It is not a `MainWindow`: `App` keeps no reference to it, `window-save-state` never sees
  it, and "quit" closes it explicitly after the normal windows (`App.CloseAllWindows`).
  Closing the last real window closes the drop-down too, so the process never lingers with
  no main window; Alt+F4 on the drop-down only hides it.

Split boundaries are resize handles too: every non-leaf split is a three-track `Grid` (first
half, the 6 DIP gap or compact's 1 DIP divider, second half) so the boundary is a real track
instead of a spacing, and an invisible 10 DIP `ResizeGrip` fills that track with negative
margins that reach into both panes (the tab rail's splitter control, now parameterized with its
cursor). Dragging writes the node's `Ratio` — the first child's star weight — and re-applies the
grid's row/column stars live, so the shells reflow as the line moves; the ratio lives in the
node, so a rebuild (new split, close, zoom) keeps the size. Each side is clamped to 40 DIP, and
the drag maths subtracts the gap track so the line stays under the pointer.

The rail's top row shows the sidebar toggle, new tab and search as three buttons while they
fit; only when they do not fit do the latter two become one `MenuFlyout` overflow button
(edge-aligned below it), with the toggle still outside the menu. A right-hand rail shares that
row with the caption buttons, so it switches at ~238 DIP and can be dragged down to 206 DIP
(its 6 DIP leading, the toggle and the folded menu, and the three caption buttons);
a left-hand rail always has room for all three.

`Ctrl+Shift+N` (or the palette's New window row) opens another `MainWindow`. `App` keeps every
open window in a list — WinUI drops a `Window` that nothing references — and removes it again
when it closes; the new window cascades down-right and starts in the focused shell's directory
when `window-inherit-working-directory` is on. `Theme` is process-wide, so the window that
commits a theme change (the palette, or `Ctrl+Shift+,`) copies the theme fields to the other
windows and repaints them through `App.ApplyThemeToOtherWindows`; previewed themes stay on the
window under the pointer until they are committed. Palette rows that persist a process-wide
layout setting (tab rail, compact density) call `App.ReloadOtherWindows`, which re-reads the
file in every other window; the `_applyingConfig` guard keeps a peer reload from bouncing back.

All keyboard input goes through one shared, invisible `ContentControl` (the keyboard anchor):
`PreviewKeyDown` runs the shortcut table and the key encoder. Text and IME do not go through a
TextBox. `Features/Workspace/Workspace.cs` subclasses the window's input-site HWNDs and turns `WM_CHAR` into
shell text, and the IME composes into an **invisible 1x1 `TextBox`** parked on the cursor cell:
WinUI only feeds the text services for a real text control, so a custom-drawn surface has no
other way to receive composition (IMM32 is dead here — XAML calls `ImmDisableLegacyIME`, and
`ITfKeystrokeMgr` never hands a key to a TIP in this process, measured with the command
palette's own search box). The box is `Opacity = 0`, never shows anything, and is emptied the
moment its text is handed over: `TextChanged` flushes plain typing, `TextCompositionChanged`
mirrors the preedit onto the pane, and `TextCompositionEnded` drains the sink one dispatcher
turn later (the IME overwrites the raw pinyin with the picked characters in between). A
cancelled composition sets `_imeDiscard` so its raw intermediate string is dropped instead of
typed. While a composition is open the key handler swallows every key (the IME owns them and
re-injects what it does not use). When a real TextBox (the find bar,
the palette) has focus the host passes every message through to XAML. The anchor is repositioned every 250 ms
onto the focused pane's cursor. It is added *behind* the shell: the sink is there for focus and
text services, not for pointing. A TextBox captures the pointer on a press and its template is at
least 64x32 DIP whatever Width/Height say, so while it sat on top it swallowed every press on its
cell — the canvas under it could not start a selection and, with `pane-header = hidden`, the
three-dot grab handle could not start a pane drag.

## Configuration and theming

`%APPDATA%\gui\config` is ghostty-shaped: one `key = value` per line, `#` starts a comment.
Every Ghostty 1.4 key is recognized — `Gui.Core/Config/ConfigSchema.cs` lists them; some are parsed without
behavior behind them yet. On top of Ghostty's surface the app adds `tab-position`, `pane-header`
(`show` / `hidden`, collapsing every pane's header band), `compact`,
`sidebar-width-left`, `sidebar-width-right` (written by the app when each rail's edge is
dragged, 120..480), `window-backdrop`, `debug-tap` and `crash-dumps`.

- Defaults follow Ghostty 1.4: `font-size = 12` points (about 16 DIPs), `faint-opacity = 0.5`,
  `right-click-action = context-menu` (the pane shows a Copy/Paste `MenuFlyout`),
  `clipboard-trim-trailing-spaces = true`, `window-padding-x/y = 2`.
- `window-background-opacity` (default `1`) drives the window layer — the chrome the tabs sit on
  and the gaps around the panes. Only below 1 is `window-backdrop` (`mica` / `micaalt` / `acrylic`,
  default `acrylic`) attached: the controller's `TintColor` is the window colour
  (`Theme.ContentBg`) and `TintOpacity` is `window-background-opacity`, so 0 keeps the material's
  own appearance and larger values cover it with more window colour. At 1 the root, shell scrim
  and card fill stay opaque and no backdrop is created. `FallbackColor` is the window colour for
  all three, so an inactive or transparency-disabled window falls back to the same neutral
  chrome. Windows 11 keeps the configured material when the system has it and falls back to
  acrylic otherwise; Windows 10 has neither Mica nor unblurred transparency, so the window layer
  is acrylic there. When a backdrop is attached the root, shell and card fill are cleared so the
  tinted material shows through the chrome, the gaps and translucent panes alike.
- `background-opacity` belongs to the terminal area alone: each `TerminalPane` paints the terminal
  background as a solid brush whose alpha is `background-opacity`, over the window backdrop, and
  the renderer clears the default background to transparent whenever it is below 1. WinUI 3's
  `AcrylicBrush` is in-app acrylic only — it blurs XAML content inside the window and cannot
  sample the desktop or the window's system backdrop — so a pane cannot carry its own
  host-backdrop acrylic; with `window-backdrop = acrylic` the see-through material under the
  terminal tint is acrylic, with mica/micaalt it is that material, and with
  `window-background-opacity = 1` no material is attached so the panes blend into the opaque
  frame instead.
- `window-padding-x/y` are in points (default `2`), like Ghostty: one value for both sides
  or `left,right` / `top,bottom`. At layout time they follow Ghostty's
  `floor(points * dpi / 72)` scaling into physical pixels, so the padding tracks screen DPI.
- `mouse-scroll-multiplier` is the number of rows per wheel notch (`discrete`, default 3);
  `precision:` is accepted, but the Windows wheel is a discrete device.
- `copy-on-select` accepts Ghostty 1.4's `none` / `primary` / `clipboard` / `both` (plus
  `true`/`false`); Windows has no selection clipboard, so `primary` does nothing and `both`
  copies to the system clipboard.
- OSC 52 / the kitty clipboard protocol: libghostty-vt's `clipboard_write` / `clipboard_read`
  callbacks are wired in `TerminalSession`, which answers synchronously through the Win32
  clipboard (`Gui.Windows/ClipboardAccess.cs`) because the VT stream waits for the reply. Only text
  MIME types are served; images are `unsupported`. `clipboard-write` (default `allow`) and
  `clipboard-read` (default `ask`) honor allow/deny; `ask` has no blocking prompt in this
  build, so it behaves like `deny`. `clipboard-write-limit-bytes` goes to
  `OPT_CLIPBOARD_WRITE_MAX_BYTES`, so the native layer rejects oversized writes first.
- `mouse-reporting` (default on) drives the libghostty mouse encoder from the terminal's own
  modes; `mouse-shift-capture` (false/true/always/never) decides whether Shift+click still
  goes to the program; `middle-click-action` pastes on Windows for both paste values;
  `mouse-hide-while-typing` hides the pointer through `ShowCursor` until it moves again.
- `scroll-to-bottom` splits into keystroke/output halves (`no-keystroke` / `no-output`).
- `link-url` and `link-osc8` open links on Ctrl+click: OSC 8 hyperlinks resolve first through
  `ghostty_grid_ref_hyperlink_uri`, then a plain URL scan of the cell's text.
  `link-previews` (`true` / `osc8` / `false`) shows a URL badge next to the pointer.
- `window-padding-balance` splits the pixels left after the last whole cell between both
  sides (off by default, like Ghostty). Column math uses the font's exact advance rather
  than the rounded-up cell width, so the leftover on the right is under one cell;
  `window-title-font-family` applies to the tab titles. `window-width`/`window-height`
  grow the window by whole cells from the current grid, and `window-position-x`/`-y` place
  the initial window in screen pixels.
- `click-repeat-interval` drives double- and triple-click selection (0 means Ghostty's 500 ms
  non-macOS default); `clipboard-paste-protection` asks before pasting multi-line or control
  text, and `clipboard-paste-bracketed-safe` treats bracketed pastes as safe.
- `keybind` triggers may be chained into a sequence with `>` (`ctrl+a>n=new_tab`).
  `Keybinds.Step` advances one key at a time: a prefix waits with no timeout, overrides a
  plain binding of the same chord (and hides it from the palette and `+list-keybinds`), and
  a key that does not continue the sequence makes the workspace replay the held chords into
  the shell (`TerminalPane.SendBufferedKey`). A direct binding of a prefix drops the
  sequences under it; `global:` / `all:` sequences are rejected; `/` key tables and
  `performable:` are still unsupported. A trigger that is exactly one character outside
  the key-name table is a Unicode codepoint binding (`ctrl+π` → `ctrl+u+03c0`): lookup
  probes the active layout with `WindowsKeyMap.UnshiftedCodepoint` and folds case, with physical
  names taking priority. That probe only runs while `_hasCodepoints` is set.
- Key tables (`keybind = foo/ctrl+a=new_window`, Ghostty 1.3+) are a `BindingSet` per table
  next to the default set in `Keybinds`; a lookup walks the focused surface's stack
  (`TerminalPane`, innermost last, at most 8) and then the default set, so a table binding —
  and an unbind in a table — shadows the sets below it. `activate_key_table:<name>`,
  `activate_key_table_once:<name>`, `deactivate_key_table` and `deactivate_all_key_tables`
  are handled at the top of `RunKeybindAction` in `Workspace.Keybinds.cs`; a "once" table
  pops after the binding it provided ran. Names may not contain `/ = + >`, a line inside a
  table cannot be `global:`, and `foo/` alone clears the table. The palette keeps
  advertising the default set (`Label`/`Chords`), while `+list-keybinds` lists table lines
  with their `table/` prefix.
- `performable:` is implemented: `Keybinds` stores the flag per chord and `Resolve`/`Step`
  take an optional `canPerform` predicate, so an action that cannot run declines the key and
  the lookup keeps going (another table, another spelling, the default set). The predicate
  table is `Workspace.Keybinds.CanPerform` (selection, open find bar, tab count, split count,
  scroll position, `goto_tab`); a performable sequence resets as a miss. Such chords are kept
  out of `Label` and printed with the prefix by `+list-keybinds`.
- `all:` runs a surface action once per pane in the window, across tabs, while window- and
  app-level actions (`new_tab`, `quit`, split and tab motions) run once. The fan-out sets
  `_surfaceTarget`, which `ActivePane()` answers while set, so the shared action table needs
  no pane-targeted copy; `IsSurfaceAction` in `Workspace.Keybinds.cs` is the classification
  and `close_surface` is pane-targeted (`ClosePane(tab, pane)`) because the old close path
  read `tab.Focused`. `global:` implies `all:` (Ghostty's rule) and is registered system-wide
  by `Gui.Core/Keys/GlobalKeys.cs`, which dispatches the action through the same table. `physical:` forces a key-code spelling: a character
  outside the key-name table is rejected instead of becoming a codepoint trigger, and the
  prefix round-trips through `+list-keybinds`. `unconsumed:` sends the keys after the action
  runs — the prefix a sequence was holding through `SendBufferedKey`, then the completing key
  through `TerminalPane.KeyDown` so text keys still reach the IME; `all:`/`global:` lines
  never carry it (Ghostty: they are not tied to one surface). `Resolve`/`Step` report the
  matched line's table, performable, all and unconsumed flags in a `KeybindMatchInfo`.
- `ignore` is the no-op action: the key is consumed and nothing is encoded
  (`unconsumed:ctrl+a=ignore` is the documented way to forward it instead). `unbind` is the
  spelled-out empty action, so it lands in the set's `Unbound` at parse time; an unbound
  chord is now encoded to the pane like any other unhandled key (`keyPane.KeyDown`), which is
  what makes both `ctrl+a=` and `ctrl+a=unbind` hand the key to the shell.
- `text:` sends its value to the shell decoded with the Zig string-literal escapes Ghostty
  reuses from its config parser (`Gui.Core/Keys/ActionText.cs`: `\n \r \t \\ \' \" \xNN
  \u{...}`). `csi:` decodes the same escapes and prepends `ESC [`; only `esc:` keeps its
  value literal (upstream behaviour). All three go through `TerminalPane.SendRaw`, which
  writes one `WriteInput` so the
  shell cannot read a sequence as separate literals, and follows `scroll-to-bottom` like a
  keystroke. A bad escape drops the action with a warning and still consumes the key.
- `cursor_key:<normal>,<application>` sends one of two escape-decoded sequences depending on
  DECCKM (`TerminalSession.CursorKeysApplication`, DEC private mode 1), so a custom chord can
  act like an arrow key inside vim/less. Upstream declares the action but its parser rejects
  it from a config file, so the two-part spelling is this build's; both halves decode like
  `text:` and the action is surface-scoped for `all:`.
- `bell-features` (system / audio / attention / title / border) is wired to libghostty's
  `OPT_BELL`; `bell-audio-path` and `bell-audio-volume` drive a `MediaPlayer`.
- `config-file` includes load after the including file, relative to the file that names them;
  `?path` is optional and cycles are ignored with a warning.
- Search (`Ctrl+Shift+F` or the palette's Find row) is a per-pane find bar backed
  by libghostty's search API: it covers scrollback, scans incrementally on a 25 ms timer, shows
  all candidate matches in `search-background` and the selected one in
  `search-selected-background`, and navigates with Enter / Shift+Enter. Esc or clicking the
  terminal closes it.
- The pane header mirrors the shell's directory: cmd.exe is polled through its process
  environment block, and with `shell-integration = detect` a bare PowerShell shell is started
  with a prompt wrapper
  (`-NoExit -EncodedCommand`) that reports the location over OSC 7 — the only cwd sequence
  libghostty-vt feeds into its pwd data, since it treats ConEmu's OSC 9;9 as a notification and
  PowerShell's `Set-Location` does not touch the process working directory. `ExecutableToken`
  keeps the full unquoted path (the auto-detected `pwsh.exe` lives under `C:\Program Files`),
  which the hook's "bare shell only" test needs.
- `Gui.Windows/Shell/ShellProfiles.cs` finds Git for Windows' own `bash.exe` from
  `HKLM\SOFTWARE\GitForWindows` `InstallPath` (falling back to `%ProgramFiles%\Git`).
  Shell resolution points a bare `bash` command at it, because Windows otherwise resolves
  the name to the WSL launcher in System32. WSL distributions are not discovered or offered
  yet.
- `shell-integration` (default `detect`) gates that wrapper; `detect` wraps a recognized bare
  shell, `none` leaves the shell alone and lets a bare PowerShell print its own startup banner,
  and `zsh` / `fish` / `elvish` / `nushell` are recognized with a Notice. PowerShell is wrapped
  inline (`-EncodedCommand`) and only as a bare command. bash reads a generated
  `%TEMP%\gui\bash-integration-<hash>.bash` through `--rcfile`, placed in front of `-i`
  because bash only accepts long options before short ones, and gains `-i` because a pane does
  not look interactive to it. `Assets/shell/bash.bash` runs the login profile chain first
  (`/etc/profile`, else `~/.bashrc`) so a non-login bash still looks like git-bash, reports
  OSC 7 with the MSYS path converted back to `C:/`, and puts the command-start mark in `PS0`.
  A login shell ignores `--rcfile`, so `bash -i -l` (the command Git's Windows Terminal
  profile runs) is rewritten to `--rcfile … -i`: the login flag is dropped and the rc file
  runs `/etc/profile` itself. A WSL launcher cannot open a Windows rc path and is left
  alone. The wrapper also emits OSC 133 A/B/C/D: `Gui.Core/Terminal/ShellIntegration.cs`'s
  mark parser turns C/D into `TerminalSession.CommandRunning` and an `OnCommandFinished`
  callback. `shell-integration-features` drives the `cursor` (bar cursor at the prompt, with
  `cursor:steady`) and `title` (cwd as the title) parts; `sudo`, `ssh-*` and `path` are parsed
  but have no Windows behavior. Command finish feeds `notify-on-command-finish` (bell via
  `bell-features`, notify via the Windows app notification, with a taskbar-flash fallback) and
  the running state feeds `confirm-close-surface` at window close. `TerminalSession.CommandRunning`
  trusts the marks once the parser has seen any OSC 133 mark (`ShellMarkParser.Engaged`), because
  a shell at an idle prompt can keep background children (the bash wrapper's real shell, a
  background app) alive under it. Only without integration, e.g. `shell-integration = none`,
  does it fall back to a live child process of the shell (`ConPty.HasChildProcesses`, a
  Toolhelp32 parent scan, as Windows Terminal and otty decide theirs). The scan only counts
  a candidate created no earlier than the shell itself, because Windows keeps an orphan's
  parent id and a recycled shell pid otherwise matches a long-lived background process.
- 1.4 additions such as `link` (upstream is itself a TODO),
  `scrollback-compression`, `clipboard-write-limit-bytes`,
  and the new `gtk-*` keys are parsed without warnings, but this build has
  no behavior behind them yet.
- The quick terminal reads `quick-terminal-position` (top/bottom/left/right/center),
  `quick-terminal-size`, `quick-terminal-screen` (`mouse`/main), `quick-terminal-autohide` and
  `quick-terminal-animation-duration`; see "Quick terminal" above.
- `compact` is `true` (default: panes run edge to edge in a square content area, split only
  by 1 DIP dividers; the tab chips square off at the bottom and the rail's tool row lifts to
  the window edge) or `false` (panes float as rounded islands with a 6 DIP gap). The command
  palette row toggles it live and persists the choice.
- `theme` is a comma-separated list whose entries may carry a `light:` or `dark:` prefix
  (`light:Gui Light,dark:Gui Dark` is the default); an unprefixed name applies to both
  appearances. The side selected by `window-theme` is painted and the theme list only offers
  themes of that brightness; a bundled Ghostty theme also drives the chrome through tonal
  steps off its background. In the command palette a light theme edits only the `light:` half
  and a dark theme only the `dark:` half. Themes are the bundled files and the ones in the
  `themes` folder beside the config (`%APPDATA%\gui\themes`), the folder Ghostty reads as
  `$XDG_CONFIG_HOME/ghostty/themes`: a file there shadows the bundled theme of the same name,
  and its light/dark side comes from the background's perceived luminance.
- `window-theme` is `system` (default), `light`, or `dark` and chooses which half of `theme`
  is active; it no longer forces a theme whose brightness matches.
- `gui +list-themes` browses the bundled assets and the user's own themes:
  `Gui.Cli/ThemeCatalog.cs` reads `Assets/Themes/{light,dark}` and the flat
  `%APPDATA%\gui\themes` (classified by the theme's background, the user's file winning a
  name clash; no WinRT, no libghostty), `ThemeBrowser.cs` draws tsp's layout (chips, list with
  brightness, the 16 ANSI colors, a panel painted in the theme with a shell and a C# sample
  that shows its selection and cursor colors) and `ThemeCatalog.Apply` writes only the
  `light:` or `dark:` half that matches the chosen theme. Redirected output prints
  `name  (light|dark)` instead, like `+list-fonts`.
  `ConsoleRaw.cs` holds the raw-mode/VT setup the two browsers share.
- `--config-file=PATH` and `--config-default-files=false` pick the files a launch reads,
  the way Ghostty's pair of the same name does: the named files load after the default one, the
  switch drops the default file, and every later load in the process (Ctrl+Shift+, a drop-down
  terminal) reads the same set.
- The command palette (`Ctrl+Shift+P`) switches both live and persists the choice with
  `Config.SaveValue`.
- `Ctrl+Shift+,` re-reads the file and applies it live: theme, window theme, font, split
  dimming, the scroll settings and the tab rail (`tab-position` = `top` / `left` / `right`) all
  take effect without a restart. Split panes hold their own config copy (their session command
  and working directory are per pane), so the reload pushes the new values into every pane
  through `TerminalPane.SyncConfig` before anything re-reads them. `command` and
  `working-directory` only affect new panes and tabs. Each window also tracks its own
  `_appliedLanguage`, because `Strings.Current` is process-wide and the window that reloads
  switches it before the others run, which would otherwise look like "no change".
- `scrollback-limit-bytes` (formerly `scrollback-limit`) is the terminal's scrollback budget in bytes: a bare integer (ghostty
  parses base 0, so `0x…` works), `unlimited`, or `0` to disable scrollback; the default is
  ghostty 1.4's 50 MB. `scrollback-limit-lines` is the row cap with the same grammar, default
  `unlimited`; both caps apply and whichever is reached first trims the history. `scrollbar`
  is `system` (default: visible only while the scrollback does not fit) or `never`.
- Bundled fonts are registered for the process with `AddFontResourceEx(FR_PRIVATE)` so DirectWrite
  resolves the bundled `Symbols Nerd Font` icon face even when it is not installed. The default
  `font-family` is `Consolas`, a face Windows ships.

### Surface colours

The chrome and the settings page are built from one surface ramp in `Gui.Core/Theme/ThemeTokens.cs`: every
layer is the layer under it with a translucent wash on top (`Wash`), never a surface picked
from a different base. Dark themes lift with white and light themes sink with black, so a
nested surface keeps moving away from the base in the same direction on both palettes, and a
custom Ghostty theme derives the same stack from its own background.

- Settings rail: the window surface (`ContentBg`), so it reads as part of the window chrome.
- Content column: the terminal surface (`TermSurfaceBg`), so the page reads as terminal content.
- Settings card: `TermSurfaceBg` plus 5% white (dark) / 3% black (light).
- Field on a card: the card plus 6% white (dark) / 4% black (light), one more step on hover.
- A field in the rail (the settings search box) derives from the rail instead: 8% white (dark)
  / 5% black (light), one more step on hover.
- `PanelStroke` is the 1px outline of every elevated panel and field: a translucent foreground
  tint (10% white in dark, 9% black in light) that composites on the surface it encloses;
  a custom theme tints it with the terminal foreground.

Do not hard-code a surface hex, and do not alternate between the terminal surface and the
window surface for nesting (a card on `TermSurfaceBg` with its fields back on `ContentBg`): derive
each step with `Wash`, keep hover one step further in the same direction, and point the
settings layer's Fluent resource overrides (`TextControlBackground*`, `ComboBoxBackground*`,
`CardStrokeColorDefaultBrush`) at those tokens so stock inputs follow them.

### Corner radii

Windows 11 rounds a normal window at 8 DIP and WinUI's controls default to 4 DIP, so the custom
chrome follows that pair instead of being rounder than the window. `Theme` keeps the scale:

- `RadiusSurface` (8): window-like surfaces — content island, pane frame, settings page, command
  palette, floating drag cards and the update pill.
- `RadiusCard` (6): cards and grouped rows inside a surface — settings cards, the About group and
  the tab chips.
- `RadiusControl` (4): custom-drawn buttons, palette rows and tool buttons, matching WinUI's
  `ControlCornerRadius`.
- `RadiusChip` (4): keycaps and small badges, `RadiusPill` (2): accent bars and indicators.

Stock WinUI controls (text boxes, combo boxes, number boxes, buttons) carry no explicit
`CornerRadius`; they use the toolkit default, so a Fluent change reaches them without an edit.

### Type scale

Chrome text uses four sizes from `Theme`; the terminal grid and the settings page's Fluent text
styles are separate.

- `FontCaption` (10): key chords, palette hints and the smallest annotations.
- `FontSmall` (11): status badges, find-bar labels, palette breadcrumbs and tooltip chord lines.
- `FontBody` (12): default chrome text — tab titles, palette rows, notices and button labels.
- `FontTitle` (13): the command palette's search text and its About header.

Use a token instead of a literal when adding chrome text; the settings page keeps WinUI's
`BodyTextBlockStyle` / `CaptionTextBlockStyle` so its content follows the platform type ramp.

## Rust core (staged replacement for `Gui.Core`)

A shared Rust core is being built under `src/gui-core/` and `src/gui-core-ffi/` so both Windows C# (P/Invoke, Native AOT)
and macOS Swift (C module map) run the same terminal session and pure-logic implementations over
official `libghostty-vt` 1.0.2. `libghostty-vt` itself is never rewritten; Rust owns the PTY,
session lifecycle, libghostty calls, input encoding, selection/search, snapshots and immutable
frame snapshots.

Layout:

| Path | Role |
| --- | --- |
| `Cargo.toml` | Cargo workspace (`gui-core`, `gui-core-ffi`), `Cargo.lock` committed |
| `src/gui-core/` | Core `rlib`: pure modules (`color`, `theme`, `pending_output`, `clipboard`, `kitty_image_fit`, `key_remap`, `config_syntax` (203 schema keys' raw syntax), `shell_plan` (Unix bash/zsh/fish), plus wave 2: `modifier_keys`, `font_feature_tag`, `link_path`, `palette_search` (UTF-16 ranges), `launch_arguments`, `color_report`, `restore_text`) plus `pty/` (`openpty` + fork/setsid/execve Unix PTY) and `vt/` (`bindings.rs` full 209-function bindings, `session.rs`, `frame.rs`, `bridge.rs`, `raw.rs` re-exports) |
| `src/gui-core-ffi/` | `guicore` crate (`cdylib` + `staticlib`): handle registries, panic containment, all exported `gui_*` C functions |
| `include/gui_core.h` (+ `gui_core_*_wave3.h` fragments) | Canonical C11 ABI header (main header `#include`s the wave-3 fragments; `build-xcframework.sh` copies all `include/*.h` into staging). Struct sizes/offsets are checked by clang `_Static_assert`, `Marshal.SizeOf/OffsetOf` in C# smoke, and Rust `size_of`/`offset_of` tests |
| `macos/` | Single SwiftPM package: `GuiCore` (`GuiCoreSession`, `GuiCoreFrame`, `GuiCoreConfig`, `GuiCoreErrors`), `Gui` executable, `GuiCoreTests` (binding + direct libghostty-vt parity) and `GuiTests`; `build/macos/build-core-native.sh` stages headers/module map/staticlib into git-ignored `macos/Vendor/GuiCoreFFI-system` |
| `build/macos/` | macOS build tools (`build-core-native.sh`, `build-app.sh`, `build-xcframework.sh`); no Swift sources or separate package entry |
| `windows/Gui.Core/Native/` | C# `LibraryImport` + `[UnmanagedCallersOnly]` facades (`GuiCoreSession`, `GuiCoreFrame`, `GuiCoreConfig`, `GuiCorePure`, `GuiCoreTheme`) — still plain `net10.0`, UI-free, runs on both macOS and Windows |
| `tests/Gui.CoreNativeSmoke/` | Standalone console smoke + random differential tests against legacy C# `Contrast`/`KittyImageFit`/`KeyRemapTable`/`ClipboardText` and real PTYs; runs JIT and Native AOT |

Current milestone status (**M0 — runnable slice, WinUI not cut over yet**):

- M0 (this branch): Rust session/PTY/frames/snapshot/selection/search, the pure modules above,
  C ABI + C harness, Swift package, and C# facades all run end-to-end and pass tests. Windows MSBuild
  (`build/GuiCore.Native.targets`, imported by `Gui.csproj` and the smoke project) builds and
  copies `guicore.dll` alongside `ghostty-vt.dll` on x64/ARM64; non-Windows and x86 skip automatically
  unless forced. CI runs the C# smoke on real Windows ConPTY (`AttachPtyProcess`) and Native AOT.
- M1 session extensions already implemented in Rust (tested on macOS, C# and Swift ABI): OSC 7501
  program status (`gui_session_program_status` + text getters + `GUI_EVENT_PROGRAM_STATUS`, cleared
  working/blocked on prompt start), OSC 9/777 desktop notifications (`kind 10`), CSI 8 t resize
  requests (`kind 12`, `a = columns`, `b = rows`), ENQ `OPT_ENQUIRY` reply buffer, `osc-color-report-format`
  rewrite/suppression of VT replies, Kitty animation tick (`gui_session_kitty_animation_tick`),
  `set_owner_attached` 10 s ownerless grace (`set_owner_attached_with_grace` in Rust for tests), and
  `restore_text::without_dividers` on snapshot restore. Remaining for M1 (needs Windows runtime):
  bridge `TerminalRenderer` to `GuiFrameView` (row `hash` cache, Kitty texture cache keyed by
  `(image_id, generation)`, host selection colors using `GUI_CELL_SELECTED`), cut `TerminalPane` over
  behind a config flag, pass all PowerShell UI harnesses, make default and delete legacy
  `GhosttyNative.cs` (the legacy C# `TerminalSession.cs` and its Kitty graphics helper are gone;
  palette constants and generation now come from the Rust core).
- M2: wave-2/3 already ported `LaunchArguments`, `ModifierKeys`/`KeyRemap`, `TerminalKey`/`KeyMap`
  (109 keys checked against `GHOSTTY_KEY_*`), full `Keybinds` (lines, sequences, named tables,
  prefixes, Resolve/Step, Effective/Global, Format/Display — differentially tested against legacy
  C# over tens of thousands of random probes), `KeybindEdit`, and `ActionCatalog` (all 89 rows and
  7 groups). Still remaining in M2: full typed `Config` value resolution + codegen'd C# property
  facade (`INotifyPropertyChanged` preserved), `ActionText`/`GlobalKeys`, and Settings domain logic.
  XAML `Setting<T>`/`ICommand` shims stay thin in C#.
- M3: waves 2–3 already ported `FontFeatureTag`, `Surrogates`, `EmojiPresentation`, `WideText`,
  `FontFamilyChoice`/`FontStyleNames`/`FontLocale`, `ThemeNames`/`BackdropChoice`, `LinkPath` and
  `PaletteSearch`. Still remaining in M3: remaining `Text` glyph tables (`BoxDrawing`/`BlockElements`/
  `BuiltinGlyphs`), most of `Interaction`, `Strings`, `ThemeTokens`, window-state policy, IPC codec,
  and `Gui.Cli` switching to the Rust config/key/theme engines.
- M4: move surviving thin C# interop/property shims into `Gui.Native` (`net10.0`), delete
  `windows/Gui.Core` from `Gui.slnx` and disk, retarget `CoreBoundaryTests` to `Gui.Native`, and replace
  `Gui.AbiTests` reflection checks with the Rust manifest + C ABI layout tests.

C ABI and threading invariants (break these and you get use-after-free or deadlocks):

- Handles are non-zero `uint64_t` IDs in per-type tables with explicit `refs` counts; registry
  mutex is released before touching or dropping an `Arc`. `release` on an already released handle
  returns `GUI_STATUS_INVALID_HANDLE` (never double-free).
- `retain`/`release` map to session lifetime without killing shells on cross-window handoff;
  PTY callbacks hold only `Weak<SessionCore>`, and `SessionCore::drop` stops PTY threads *before*
  freeing terminal handles and drops the callback bridge *after* `ghostty_terminal_free`.
- libghostty callbacks (`write_pty`, title, pwd, bell, size, semantic prompt, clipboard read/write)
  never lock `vt` and never re-enter `vt_write` (libghostty forbids reentrancy). They only stage
  bytes/events into `CallbackBridge` small mutexes and read/write geometry/prompt atomics. Staged
  VT replies are flushed *after* `vt_write` returns and `vt` unlocks. `gui_session_clear_callbacks`
  waits for in-flight host callbacks to finish so C# can free its `GCHandle` and Swift its box.
- Frame lock split per `render.h`: lock `render` then `vt` -> `begin_update` + scrollbar/terminal
  reads -> unlock `vt` -> `end_update` -> copy dense cells/strings/placements -> `clean` -> unlock
  `render`. Lock order is always `render` before `vt`, never `vt` then `render` and never acquire
  `render` inside `pump_lock` code paths while reversing order. Host callbacks (`on_wake`,
  `write_output`) are invoked outside `vt`.
- Size queries (`dst == NULL`) return `GUI_STATUS_OK` with `*out_len` set. For
  `gui_session_drain_output_bytes` the query moves `local_output` into a per-session staging map and
  only a successful non-null copy consumes it (so two-phase callers never drain twice on themselves). `config_get` uses
  `SIZE_MAX` for last value (`gui-core-ffi` `config_api.rs`); `gui_session_search_step` takes
  `forward != 0` for next and `0` for previous (scan itself runs to completion first).
- Never strip XTWINOPS `CSI 14/16/18/19 t` in a host-side byte filter on Rust sessions: native
  `OPT_SIZE` (7) answers them once with the session's pixel geometry. Native `OPT_SEMANTIC_PROMPT`
  (43) drives `command_running` when `shell_integration_engaged` is true, falling back to PTY
  foreground process group.
- Kitty APC control data and payload are separated by `;`, and the terminal must have non-zero
  cell pixel dimensions (set in `SessionCore::create` and `resize`) or placements are skipped.
- POSIX PTY uses fork + `setsid` + `open(slave)` (not `posix_spawn` `POSIX_SPAWN_SETSID`, which on
  macOS runs `setsid` after file actions and leaves no controlling terminal). Child only runs
  async-signal-safe calls before `execve`. Shutdown joins reader via poll timeout before master
  close to avoid fd reuse races, and reaps via `waitpid` once.

Commands:

```bash
# macOS native library fetch (SHA256SUMS verified; installs into git-ignored macos/Vendor)
./build/native/fetch-ghostty-vt-macos.sh 1.0.2

# Rust tests (with and without VT linkage); workspace fmt
cargo test --manifest-path Cargo.toml --workspace
cargo test --manifest-path Cargo.toml -p gui-core --no-default-features
cargo fmt --all --manifest-path Cargo.toml

# Windows Rust MSVC cross type-check (add aarch64 target with rustup target add first)
cargo check --manifest-path Cargo.toml -p gui-core-ffi --target x86_64-pc-windows-msvc
cargo check --manifest-path Cargo.toml -p gui-core-ffi --target aarch64-pc-windows-msvc

# Pure C ABI harness (clang -std=c11 -Wall -Wextra -Werror -pedantic)
./tests/abi/run-c-smoke.sh

# Swift package build + tests (one package: GuiCoreTests + GuiTests)
./build/macos/build-core-native.sh
swift test --package-path macos -c debug

# C# facade smoke on macOS or Linux (JIT), pointing at release libguicore
cargo build --manifest-path Cargo.toml -p gui-core-ffi --release
GUI_CORE_NATIVE="$PWD/target/release/libguicore.dylib"   dotnet run --project tests/Gui.CoreNativeSmoke/Gui.CoreNativeSmoke.csproj -c Release -p:SkipGuiCoreNative=true

# C# Native AOT publish on Windows (CI then executes Gui.CoreNativeSmoke.exe from the publish dir)
dotnet publish tests/Gui.CoreNativeSmoke/Gui.CoreNativeSmoke.csproj -c Release -p:Platform=x64   -r win-x64 --self-contained -p:PublishAot=true -p:PublishTrimmed=true   -p:GuiCoreRequireNative=true -o target/aot-smoke-win-x64

# Force or skip Rust DLL build in normal MSBuild: -p:GuiCoreRequireNative=true / -p:SkipGuiCoreNative=true
```

On macOS, .NET Native AOT linking needs Homebrew `libssl`/`libcrypto` and `libbrotli` search paths;
the smoke csproj adds `-L/opt/homebrew/opt/openssl@3/lib` and `-L/opt/homebrew/lib` automatically
when present. Full WinUI `Gui.csproj` XAML compilation still requires Windows (`XamlCompiler.exe`
is a Windows PE binary); verify that part on Windows CI or a Windows machine. Rust, C, C header,
Swift, TOML, shell and modulemap files use UTF-8 **without BOM** and LF; `.cs/.csproj/.slnx/.md`
keep UTF-8 **with BOM** and CRLF (`EncodingTests` skips `target`, `Vendor`, `.build`).

## Native dependency: libghostty-vt

`vendor/ghostty-vt/<platform>/ghostty-vt.dll` is the official prebuilt Windows binary of
libghostty-vt — a library released separately from Ghostty, with its own `vt-<version>` tags —
and `Gui.csproj` copies it next to `Gui.exe`. Both checked-in architectures come from one release:

```bash
# x64 and ARM64, at the version pinned as the script's own default
./build/native/get-ghostty-vt.ps1

# a different release; re-run the ABI contract test afterwards
./build/native/get-ghostty-vt.ps1 1.0.2
```

The script downloads `ghostty-vt-<version>-{x86_64,aarch64}-windows-gnu.zip` from
`https://release.files.ghostty.org/libghostty-vt/<version>/`, checks each against that release's
`SHA256SUMS`, and installs `bin/ghostty-vt.dll` plus `lib/ghostty-vt.lib` (the COFF import
library linked by the Rust `guicore.dll` into `guicore.dll` importing `ghostty-vt.dll`). The
DLL needs no redistributable (it imports only `ntdll`, `kernel32` and the Universal C Runtime),
and the payload rule in `packaging/gui.iss` excludes `*.pdb`, so the pdb stays with the static
libraries and the headers.

- There is no 32-bit zip, so x86 has no native core: it still builds, but
  `packaging/build-installer.ps1` offers only x64 and ARM64.
- Upstream tests the x86_64 zip at release and has never run the aarch64 one, and an x64 test
  process cannot load that either, so the ARM64 core is only checked for its PE machine type.
  `tests/Gui.AbiTests` is what proves `Gui.Core/Terminal/GhosttyNative.cs`, against the x64 DLL.
- A new libghostty-vt release may move the ABI, which is exactly what the contract test
  catches: run it after changing the version and expect `GhosttyNative.cs` to need the same
  change.

## Build configuration notes

- Target: `net10.0-windows10.0.19041.0`, min OS `10.0.17763.0`, `Nullable` enabled, `OutputType` WinExe.
- The Windows App SDK is referenced as **component packages** (`WindowsAppSDK.WinUI`,
  `.DWrite`, `.Runtime`, which pull `.Base` / `.Foundation` / `.InteractiveExperiences`) at the
  versions the 1.8.260921001 umbrella pinned, not as the umbrella: the umbrella also pulls
  `.AI` and `.ML`, and self-contained mode extracts the whole framework MSIX, so a build that
  never calls a Windows AI API still shipped `onnxruntime.dll` (20.7 MB) and `DirectML.dll`
  (17.8 MB). `DropWindowsAppSdkAiPayload` in `Gui.csproj` removes them from the payload (the
  SDK only exposes that file list as `None` items, so the target filters them right after
  `AddMicrosoftWindowsAppSDKPayloadFilesFromMsix`). `Microsoft.Windows.SDK.BuildTools` is
  pinned to **10.0.28000.2957**, matching the native project's `packages.config`; keep them in
  sync. Win2D is `Microsoft.Graphics.Win2D` 1.4.0.
- Do **not** drop `WindowsAppSDKSelfContained`: without it the DeploymentManager initializer tries to
  install the runtime package and fails with `0x80070005` (ACCESS_DENIED) before `App`'s constructor
  runs, and the process exits with no UI.
- Publish profiles are `SelfContained=true`, `PublishSingleFile=False`; `PublishReadyToRun` and
  `PublishTrimmed` are enabled for every configuration except `Debug`.
- `Assets\**\*` is copied to the output directory; the app loads fonts and themes from
  `AppContext.BaseDirectory\Assets`, not from the project directory.

## Packaging and diagnostics

- The optional `-lite` setup (`-Variant lite`, no longer a release artifact) resolves the
  .NET 10 dependency itself: `InitializeSetup` in `gui.iss`
  (under `#ifdef Lite`) looks for a `10.*` folder in `%ProgramFiles%\dotnet` (and in
  `DOTNET_ROOT_<arch>` / `DOTNET_ROOT` when set), which is what the app's default Minor
  roll-forward accepts — an installed 8.x or 11.x does not. A per-user `dotnet-install` folder
  is deliberately not counted: since .NET 7 an apphost searches one location only, so that
  install is invisible to Gui unless DOTNET_ROOT points at it. On a miss, `PrepareToInstall`
  downloads Microsoft's channel installer
  (`https://aka.ms/dotnet/10.0/dotnet-runtime-win-<arch>.exe`) with Setup's own
  `TDownloadWizardPage` — `CreateDownloadPage` + `Add` + `Download`, `ShowBaseNameInsteadOfUrl`
  on — so the wizard shows a live progress bar and a *Stop download* button instead of hanging,
  and `Download`'s byte count is gated before anything is executed because an unknown aka.ms
  link answers 200 with an HTML page. The file then runs `/install /quiet /norestart` through
  `ShellExec`, which is the only way to get that installer's elevation prompt: the runtime is a
  per-machine install (Program Files + HKLM), which is why that one step needs admin while Gui
  itself does not. The folder check afterwards is the contract, not the exit code. A silent run
  does the same without asking, and a declined dialog aborts before Setup writes anything.
  Packaging therefore needs Inno Setup 6.2 or newer, which `gui.iss` asserts with `#if VER`.
- `windows/Gui (Package)/Package.appxmanifest` is not consumed by the build (the app is unpackaged);
  it is kept only for the `systemai:Capability Name="systemAIModels"` declaration.
  `windows/Gui/app.manifest` is the classic Win32 manifest.
- A window that never appears with no log lines means the failure happened before `App`'s constructor —
  check that the Windows App SDK runtime (self-contained copy) sits next to the exe.
- `.gitignore` excludes `bin/`, `obj/`, `.vs/`, MSIX/NuGet artifacts and the local `_ref/` scratch tree
  (upstream source drop, Zig toolchain, ConPTY probes); the prebuilt
  `vendor/ghostty-vt/*/ghostty-vt.dll` is re-included and must stay tracked.
