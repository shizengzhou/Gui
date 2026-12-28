# 阶段 0：行为与验证基线

记录日期：2026-12-28
分支：`macos-core`，基线提交：`f3ec454`（Merge rust-core branch into macos-core）
说明：本阶段只记录现状与基线，不修改实现、不提交、不清理工作区已有改动。

## 1. 工作区状态（冻结前快照）

基线运行前后工作区保持一致，未执行 `reset`、`checkout`、`clean` 或提交：

- 已暂存删除 16 个文件（`Gui/Gui.Core.Native/*`、`Gui/Gui.Core/Config/Mac*`、`Gui/Gui.Core/Keys/Mac*`）。
- 未暂存删除 1220 个文件（`Gui/` 下旧路径整体迁往 `src/` 等新路径）。
- 已修改 65 个文件（文档、脚本、测试路径与项目文件等）。
- 未跟踪 7 项：`.qoder/`、`native/include/gui_core_ghostty_types.h`、`native/rust/gui-core-ffi/src/mac_api.rs`、`native/rust/gui-core/src/mac/`、`native/rust/gui-core/tests/frame_highlights.rs`、`scripts/`、`src/`。

结论：`src/` 与新增 Rust/macOS 文件均属于现有未提交工作，本阶段仅新增本文档，未触碰上述文件。

## 2. Swift 接口与应用调用方清单

### 2.1 两层 Swift 包装的定位

- 应用内包装：`src/Gui.macOS/Sources/Gui/Core/GuiCoreSession.swift`、`GuiCoreFrame.swift`。macOS 应用实际通过这一层访问 Rust C ABI。
- Swift 绑定包：`native/apple/Sources/GuiCore/GuiCoreSession.swift`、`GuiCoreFrame.swift`（`GuiCore` SwiftPM 包）。它是应用包装的较小子集，尚未包含剪贴板回调/策略、选择手势、内存查询与搜索 tick 等扩展。

### 2.2 按功能冻结的接口与调用方

| 功能 | 应用 Swift 包装接口（`src/Gui.macOS/Sources/Gui/Core/`） | 对应 C ABI（`native/include/gui_core.h`） | 应用调用方 |
| --- | --- | --- | --- |
| 剪贴板 | `init(... onClipboardRead:onClipboardWrite:)`（`GuiCoreSession.swift:152`）、`paste(_:)`（`:457`）、`copySelection()`（`:979`）、`format(emit:selectionOnly:)`（`:987`）、`formatFull(...)`（`:994`）、`setClipboardPolicies(...)`（`:1113`）、`reportedClipboardWriteLimitBytes()`（`:704`） | `GuiCallbacks` 全量 48 字节、`GuiClipboardReadReq/Reply`、`GuiClipboardWriteReq/Reply`、`gui_session_set_clipboard_policies`、`gui_session_clipboard_write_limit`、`gui_session_paste_text`、`gui_session_copy_selection`、`gui_session_format`/`_full` | `GhosttySession.swift:990`（读回调）、`:1077`（写回调）、`:1476`（构造时接线）、`:2205`、`:3153`（配置镜像）、`:2865`（复制/格式化）；`GhosttyClipboard.swift`（`GuiClipboard*` 模型、`GuiClipboardSupport`、`GhosttyClipboardReadBridge`/`WriteBridge`）；`SelectionClipboard.swift:42`；`TerminalCanvasView.swift:587,625,739,925`；`TerminalPaneModel.swift:283`；`WorkspaceStore.swift:892-922,1412-1425` |
| 选择手势 | `setSelection`/`clearSelection`/`hasSelection`（`:466-484`）、`setSelectionRect`/`setSelectionScreenRect`（`:487-527`）、`selectWord`/`selectWordBetween`/`selectWordsBetween`（`:529-594`）、`selectLine`/`selectAll`/`selectOutput`（`:596-626`）、`adjustSelection`（`:628`）、`selectionViewportRange`/`selectionTopLeftViewportCell`（`:635-651`）、`scrollToSelection`（`:653`）、`selectionGesturePress`/`Drag`/`AutoscrollTick`/`Release`/`DeepPress`（`:856-955`）、`resetSelectionGesture`/`selectionGestureState`（`:967-977`） | `GuiSelectionGestureOutcome`（24 字节）、`gui_session_selection_gesture_press/drag/autoscroll_tick/release/deep_press/reset/state`、`gui_session_set_selection_rect`/`_screen_rect`、`gui_session_select_word`/`_word_between`/`_words_between`/`_line`/`_all`/`_output`、`gui_session_adjust_selection`、`gui_session_selection_viewport_range`、`gui_session_selection_top_left_cell`、`gui_session_scroll_to_selection` | `TerminalCanvasView.swift:1180`（press）、`:1232`（drag）、`:1255`（release）、`:1048`（autoscroll tick）、`:1079`（deep press）、`:1064-1069`（mouse reporting 接管时 reset）、`:268`（帧观察读取 gesture state）、`:947`（QuickLook/IME 定位）、`:592`（viewport range）、`:1206`（双击链接覆盖选择）；`GhosttySession.swift:2511-2960`；`WorkspaceStore.swift:654-664,870-882,1259-1321`；`SelectionClipboard.swift:42` |
| 搜索 | `searchSet(_:)`（`:1054`）、`searchStep(forward:)`（`:1063`）、`searchStats()`（`:1068`）、`searchTick(budgetMs:)`（`:1076`） | `gui_session_search_set`、`gui_session_search_step`、`gui_session_search_stats`、`gui_session_search_tick`；帧中 `search_total`/`search_selected` 与 `GUI_CELL_SEARCH_MATCH`/`GUI_CELL_SEARCH_SELECTED` | `GhosttySession.swift:2985-3030`（`updateSearch`/`searchNext`/`searchPrevious`，`:2990` 调用 `searchTick` 循环直到完成）；`TerminalPaneModel.swift:256-310`；`TerminalPaneView.swift:93-98,364-411`（查找条）；`WorkspaceStore.swift:946-955`；`TerminalRenderer.swift:969-970,1323-1325,1936-1938,1985-1987` |
| 图像（Kitty/PNG） | `setKittyImageOptions(...)`（`:1092`）、`setKittyImageLimit(_:)`（`:1175`）、`kittyImageInfo(_:)`（`:1202`）、`kittyAnimationTick(nowMs:)`（`:1215`）、`kittyImagePixels(_:)`（`:1223`）、`kittyImageOptions()`（`:733`）；帧侧 `GuiCoreFrame.images`/`GuiImagePlacement`（`GuiCoreFrame.swift:29,70`） | `gui_session_set_kitty_image_options`、`gui_session_kitty_image_options`、`gui_session_set_kitty_image_limit`、`gui_session_kitty_image_info`、`gui_session_copy_kitty_image_pixels`、`gui_session_kitty_animation_tick`、`GuiImagePlacement`（88 字节）；`gui_sys_set_png_decoder`/`GuiPngDecoder`（24 字节） | `GhosttySession.swift:3036-3065`（`kittyImage(id:)`）、`:3115-3121`（镜像选项）、`:2193-2227`、`:2171`（临时目录）；`TerminalRenderer.swift:1678-1708`（纹理缓存与像素转换）；`TerminalRenderWorker.swift` 通过帧元数据传递 `imagePlacements`；测试见 `KittyImageTests.swift` |
| 快照 | `snapshotEncode()`（`:1180`）、`static snapshotToVt(_:)`（`:1187`）、`init(snapshot:...)` 恢复入口（`:152`） | `gui_session_snapshot_encode`、`gui_snapshot_to_vt`、`gui_session_create(..., snapshot, ...)` | `GhosttySession.swift:2326`（`encodeSnapshot`，128 MiB 上限）；`WorkspaceStore.swift:1527-1528`（保存）、`:1595-1597`（恢复时转 VT）；`WindowState.swift:102-145`（`writeSnapshot`/`readSnapshot`/`TerminalSnapshot.vtText`）；`GuiCoreSession.swift:193-208`（构造恢复） |
| 内存/回滚查询 | `scrollbackRowCount()`（`:676`）、`totalRowCount()`（`:683`）、`reportedScrollbackMaxBytes()`（`:690`）、`reportedScrollbackMaxLines()`（`:697`）、`reportedClipboardWriteLimitBytes()`（`:704`）、`memoryUsage()`（`:711`）、`compressionActivityToken()`（`:718`）、`compressScrollback(mode:)`（`:725`）、`setScrollbackLimits(maxBytes:maxLines:)`（`:1170`） | `GuiMemoryUsage`（104 字节）、`gui_session_scrollback_rows`、`gui_session_total_rows`、`gui_session_scrollback_max_bytes`、`gui_session_scrollback_max_lines`、`gui_session_memory_usage`、`gui_session_compression_activity_token`、`gui_session_compress_scrollback`、`gui_session_set_scrollback_limits` | `GhosttySession.swift:710-731`（查询转发）、`:1184-1270`（`GhosttyMemoryUsage` 映射与压缩步进）、`:1386-1410`（调度与活动令牌）；`TerminalLifecycleTests.swift:597-870`；`ScrollbarTests.swift:750`；`CursorClickToMoveTests.swift:484,861` |

补充：应用内 `GuiCoreFrame.swift` 还暴露 `rowCount`/`cellCount`/`rowItems`/`cellItems`/`stringBytes`/`cell(x:y:)`/`rowText`/`fullText`/`rawView`/`scrollbar` 等帧读取接口；`GhosttySession.swift:254-315` 从帧单元标志提取搜索高亮，`TerminalRenderer.swift` 消费帧元数据与图像 placement。

### 2.3 `native/apple` 绑定包相对应用包装的缺口

| 功能 | `native/apple/Sources/GuiCore/GuiCoreSession.swift` 现状 |
| --- | --- |
| 剪贴板 | 仅有 `paste`/`copySelection`/`format`；`init` 只接受 `onWake`/`onWriteOutput`，无 `onClipboardRead`/`onClipboardWrite`，无 `setClipboardPolicies`、`reportedClipboardWriteLimitBytes` |
| 选择手势 | 仅有 `setSelection`/`clearSelection`/`hasSelection`/`copySelection`；无矩形/词/行/输出选择，无 `selectionGesture*` 与 `GuiSelectionGestureResult` |
| 搜索 | 有 `searchSet`/`searchStep`/`searchStats`；无 `searchTick` |
| 图像 | 有 `setKittyImageOptions`/`setKittyImageLimit`/`kittyImageInfo`/`kittyImagePixels`/`kittyAnimationTick`；无 `kittyImageOptions()` 查询与 `kittyImage(id:)` 便捷方法 |
| 快照 | 有 `snapshotEncode`/`snapshotToVt` 与 `init(snapshot:)` |
| 内存查询 | 无 `memoryUsage`/`compressionActivityToken`/`compressScrollback`/`scrollbackRowCount`/`totalRowCount`/`reportedScrollbackMax*`；仅 `setScrollbackLimits` |

测试基线：`native/apple/Tests/GuiCoreTests/` 覆盖配置、VT 与直接 libghostty 对照、PNG/Kitty、真实 zsh PTY、并发与回调静默，以及 3 个 C ABI 扩展用例；未覆盖应用层新增的剪贴板回调、选择手势、内存查询接口。

## 3. 验证基线结果

运行环境：macOS arm64（Darwin 27.3.0），`cargo 1.98.1`、Swift 6.4.4、.NET SDK 10.0.405、Apple clang 21.0.0。

| 测试 | 命令 | 结果 | 备注 |
| --- | --- | --- | --- |
| Rust 工作区 | `cargo test --manifest-path native/rust/Cargo.toml --workspace` | 通过：13 个测试目标共 80 个用例，0 失败 | 含 `vt_parity`、`pty_backend`、`keys_wave3`、`text_theme_wave3`、`session_api` 布局测试等 |
| Rust 无默认特性 | `cargo test --manifest-path native/rust/Cargo.toml -p gui-core --no-default-features` | 通过：49 个用例，0 失败 | 无 VT 链接路径 |
| C ABI smoke | `./native/tests/run-c-smoke.sh` | **失败（既有失败）**：编译期 `_Static_assert` 不通过 | `c_smoke.c:16` 期望 `GuiImagePlacement==80`，实际 88；`c_smoke.c:24` 期望 `GuiCallbacks==32`，实际 48 |
| Swift 绑定包 | `swift test --package-path native/apple -c debug` | 通过：8 个用例，0 失败 | 使用 `native/apple/Vendor/GuiCoreFFI-system/libguicore.a`（20:24 构建，晚于当前源码最新修改 18:52；头文件副本与 `native/include` 一致） |
| macOS 应用 | `swift test --package-path src/Gui.macOS -c debug` | 通过：375 个用例，0 失败 | 覆盖 `SelectionClipboardTests`、`KittyImageTests`、`FeatureRegressionTests`、`TerminalLifecycleTests` 等；日志中的 `custom-shader: failed to load ...` 是负向用例的预期错误输出 |
| C# 互操作 smoke | `GUI_CORE_NATIVE="$PWD/native/rust/target/release/libguicore.dylib" dotnet run --project tests/Gui.CoreNativeSmoke/Gui.CoreNativeSmoke.csproj -c Release -p:SkipGuiCoreNative=true` | 通过：`ALL PASS in 6032 ms` | 覆盖布局检查、纯函数/差分语料、配置、无头会话/选择/搜索/快照、M1 会话扩展、非 Windows PTY；C# 当前门面未暴露 `GuiClipboard*`/`GuiSelectionGestureOutcome`/`GuiMemoryUsage` 托管结构 |

### 3.1 既有 C smoke 失败核实

- 独立 oracle：`clang -std=c11 -I native/include -Xclang -fdump-record-layouts-complete -fsyntax-only` 对当前头文件输出 `GuiImagePlacement` 88 字节、`GuiCallbacks` 48 字节。
- 多方交叉一致：Rust `session_api::layout_tests` 断言 `RawGuiCallbacks==48`、`GuiImagePlacement==88`；C# `LayoutChecks.cs` 断言 `GuiImagePlacement==88`（其 `GuiCallbacks` 是 32 字节旧前缀结构，见 4.2）；C smoke 的 80/32 是旧值。
- 行为核验：不修改仓库文件，将 `c_smoke.c` 复制到 `/tmp`，仅把两个尺寸改为 clang 核实值 88/48 后以相同编译参数运行，输出 `C SMOKE PASSED`（含真实 zsh PTY、算术、winsize、退出码）。因此该失败是既有测试期望过期，不是当前实现或 ABI 行为故障。
- 本阶段未修改 `native/tests/c_smoke.c`，以保留既有失败基线；后续若修正，只能按独立布局结果改为 `GuiImagePlacement==88`、`GuiCallbacks==48`，不得反向修改头文件/实现来迁就旧断言。

新失败：无。除上述既有 C smoke 静态断言外，其余测试全部通过。

## 4. ABI 契约（当前头文件 + 独立 clang 布局）

布局 oracle 命令（64 位 LP64；这些结构不含 `long`，与 Windows LLP64 的尺寸/对齐一致）：

```bash
printf '#include "gui_core.h"\nint main(void){return 0;}\n' > /tmp/gui_abi_probe.c
clang -std=c11 -I native/include -Xclang -fdump-record-layouts-complete -fsyntax-only /tmp/gui_abi_probe.c
```

### 4.1 结构体尺寸与关键偏移

| 结构体 | 大小 | 关键偏移/字段 | 交叉断言 |
| --- | --- | --- | --- |
| `GuiTheme` | 1052 | `selection_bg=20`, `selection_fg=24`, `palette=28` | C smoke 1052；C# 1052；Rust 1052 |
| `GuiScrollbar` | 24 | `total=0, offset=8, len=16` | C smoke/C#/Rust 一致 |
| `GuiFrameRow` | 32 | `row_id=16, hash=24` | C smoke/C#/Rust 一致 |
| `GuiFrameCell` | 32 | `style_flags=20, hyperlink_id=28` | C smoke/C#/Rust 一致 |
| `GuiImagePlacement` | **88** | `source_h=80`；字段共 17 个 4 字节尾段 | C#/Rust 88；**C smoke 旧断言 80（既有失败）** |
| `GuiFrameView` | 168 | `row_count=104, cell_count=112, strings_len=120, image_count=128, row_items=136, cell_items=144, strings=152, images=160` | C smoke/C#/Rust 一致 |
| `GuiEvent` | 40 | `a=8, b=16, title_offset=24, body_offset=32` | C smoke/C#/Rust 一致 |
| `GuiEventsView` | 40 | `dropped=8, strings_len=16, events=24, strings=32` | C smoke/C#/Rust 一致 |
| `GuiClipboardString` | 16 | `ptr=0, len=8` | 头文件/clang |
| `GuiClipboardContent` | 32 | `mime=0, data=16` | 头文件/clang |
| `GuiClipboardReadReq` | 56 | `location=0, mimes=8, mimes_len=16, list=24, name=32, granted=48, can_remember=52` | 头文件/clang |
| `GuiClipboardReadReply` | 48 | `result=0, contents=8, contents_len=16, available=24, available_len=32, remember=40` | 头文件/clang |
| `GuiClipboardWriteReq` | 48 | `location=0, contents=8, contents_len=16, name=24, granted=40, can_remember=44` | 头文件/clang |
| `GuiClipboardWriteReply` | 8 | `result=0, remember=4` | 头文件/clang |
| `GuiCallbacks`（完整 C ABI） | **48** | `struct_size=0, version=4, userdata=8, on_wake=16, write_output=24, clipboard_read=32, clipboard_write=40` | Rust `RawGuiCallbacks` 48；Swift 使用 `MemoryLayout<GuiCallbacks>.size`；**C smoke 旧断言 32（既有失败）** |
| `GuiCallbacks`（C# 旧前缀结构） | **32** | `StructSize=0, Version=4, Userdata=8, OnWake=16, WriteOutput=24` | C# `GuiCallbacks`/`LayoutChecks.cs` 32，故意只含前缀 |
| `GuiPngDecoder` | 24 | `struct_size=0, userdata=8, decode=16` | C smoke/C# 一致 |
| `GuiFitRect` | 16 | `x=0, y=4, width=8, height=12` | C smoke/C# 一致 |
| `GuiSelectionGestureOutcome` | 24 | 6 个 `int32`，偏移 0/4/8/12/16/20 | 头文件/clang；Swift 以 C 导入 |
| `GuiMemoryUsage` | 104 | `compression_supported=0, reserved=4`，14 个 `uint64` 从 8 到 96 | 头文件/clang；Swift 以 C 导入 |
| `GuiProgramStatus` | 24 | `struct_size=0, state=4, kind=8, progress=12, active=16, reserved=20` | Rust 测试 24；clang |
| `GuiPromptCell` | 12 | 3 个 `int32` | 头文件/clang |
| `GuiRgb` / `GuiRgba` / `GuiThemeState` | 3 / 4 / 16 | 无填充紧凑布局 | 头文件/clang |
| `GuiKeyRemapEntry` / `GuiKeyModState` | 12 / 10 | 尾部按对齐补足 | 头文件/clang |
| `GuiTextSlice` / `GuiActionRowMeta` / `GuiKeybindOutcome` | 16 / 16 / 32 | 见头文件 `_Static_assert` | 头文件 `_Static_assert` + clang |

### 4.2 `GuiCallbacks` 尺寸兼容契约

- `gui_session_create` 的 Rust 实现（`native/rust/gui-core-ffi/src/session_api.rs:210-216`）：
  - `struct_size == 0` 或 `struct_size >= 48` 时读取全部字段，启用 `clipboard_read`/`clipboard_write`；
  - `struct_size` 为 32（旧前缀）时只使用 `on_wake`/`write_output`，忽略剪贴板回调；
  - 非零且小于 32 返回 `INVALID_ARG`。
- C# `GuiCoreTypes.cs:262-269` 与 `LayoutChecks.cs:120-125` 的 `GuiCallbacks` 是 32 字节前缀结构，因此其 `Size<GuiCallbacks>(32)` 是正确断言，不能改为 48。
- C 头文件、Swift 包装（`MemoryLayout<GuiCallbacks>.size`）与 Rust `RawGuiCallbacks` 是完整 48 字节结构，因此 `c_smoke.c:24` 的 32 是过期断言，不能拿它反过来要求 C# 统一。
- 结论：完整结构与旧 C# 前缀结构尺寸不同是兼容设计；任何断言调整都必须按“断言对象是哪一个结构”分别处理。

## 5. 阶段 0 交付结论

- 已冻结剪贴板、选择手势、搜索、图像、快照、内存查询在 C ABI、应用 Swift 包装、`native/apple` 绑定包及 macOS 应用中的接口与调用方位置。
- 已重跑 Rust（含 `--no-default-features`）、C ABI smoke、Swift 绑定、macOS 应用与 C# 互操作测试；唯一失败是既有 `c_smoke.c` 的两个过期尺寸断言，其余全部通过，无新增失败。
- 已用当前头文件与独立 clang 布局建立 ABI 契约，并单独核实 C smoke 的 80/32 与 C# 前缀 32、完整 C/Swift/Rust 48 的差异来源。
- 未改动任何既有未提交文件；本文档为唯一新增文件。
