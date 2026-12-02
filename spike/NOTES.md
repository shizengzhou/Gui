# P0 spike - windows-reactor + windows-canvas / Win2D + libghostty-vt + ConPTY

状态：最小闭环可运行；IME 事件补丁验证通过；Win2D 与 windows-canvas 两条渲染路线已用同一
emitter 对比；现版 C# Gui 的 flood 基线已记录。全部代码只在 `spike/reactor` worktree。

- worktree: `D:\source\repos\Gui-spike`，branch `spike/reactor`（基于 main `b7cca6f`）
- 提交：`891f1c8`（首轮）；本轮改动见本文件末尾
- 工程：`spike/`（bin: `gui-spike`、`ime_probe`、`pty_probe`、`win2d_probe`）
- 主工作树未写入；主树里的 `Gui/Gui/Term/TerminalRenderer.cs` 修改不是本 spike 产生的

## 运行

```bash
cd D:/source/repos/Gui-spike/spike
cargo build --release

# 终端应用（reactor + windows-canvas）
SPIKE_FONT=10 SPIKE_CLIENT=1100x618 target/release/gui-spike.exe

# 96-DPI 的 canvas 测量（进程 DPI-unaware；窗口会被 DWM 放大，交换链按 1x 渲染）
SPIKE_DPI=unaware SPIKE_FONT=10 SPIKE_CLIENT=1100x618 target/release/gui-spike.exe

# 自动 flood（cmd /c perf-emitter 16MB；无需键盘）
SPIKE_EMIT=1 SPIKE_FONT=10 SPIKE_CLIENT=1100x618 target/release/gui-spike.exe

# Win2D 探针（200x50, 96 DPI；SPIKE_EMIT=1 时自动 flood）
target/release/win2d_probe.exe
SPIKE_EMIT=1 target/release/win2d_probe.exe

# IME 事件探针
target/debug/ime_probe.exe
```

- 终端窗口在 900ms 后开始请求焦点，之后每 500ms 重试约 6 秒；窗口激活后可直接输入，不需要点击内容区。
- `build.rs` 会复制 `ghostty-vt.dll`、`Microsoft.Graphics.Canvas.dll` 和仓库自带的
  `conpty.dll`/`OpenConsole.exe` 到输出目录。portable-pty 优先加载 exe 旁的 conpty.dll。
- 输出日志：`err.txt` / `canvas_emit_err.txt` / `win2d_rel_err.txt` / `dpi2_err.txt` / `ime*_err.txt`

## 版本

| 组件 | 版本/来源 |
| --- | --- |
| rustc / cargo | 1.99.1 (x86_64-pc-windows-msvc) |
| windows-reactor | 0.101.0（crates.io，vendored + Win10/IME 补丁） |
| windows-canvas | 0.101.0（feature `reactor`） |
| windows-text / windows-core | 0.101.0 |
| windows-window / windows-numerics / windows-collections / windows-reference | 0.101.0 |
| windows-reactor-setup | 0.101.0（self-contained WASDK 2.6.4） |
| portable-pty | 0.9.0（ConPTY；优先 sideloaded conpty.dll） |
| Windows Terminal ConPTY | 仓库内 `Gui/Gui/native/x64/conpty`（conpty.dll + OpenConsole.exe） |
| Win2D | NuGet `Microsoft.Graphics.Win2D 1.4.0` 的 winmd + `Microsoft.Graphics.Canvas.dll` |
| libghostty-vt | 1.0.2（worktree 内 `Gui/Gui/native/x64/ghostty-vt.dll`，raw-dylib） |
| 机器 | Windows 10.0.18363.1556，2560x1600 @60Hz，桌面 200% DPI |

## IME 补丁与验证

补丁点见 `docs/upstream-ime-pr.md`（草稿，未开 PR）。事件级验证（Microsoft Pinyin）：

```
START   {0, 0, ""}
CHANGED {0, 1, "n"} ... {0, 6, "ni'hao"}
CHANGED {0, 2, "你好"}          // 提交
ENDED   {0, 0, "你好"}
```

Esc 取消：ENDED 仍带预编辑 `"ni'hao"`，随后 TextBox 清空；因此提交/取消的最终判定需要读取
ENDED 之后的 TextBox 文本（现版 C# 用“下一 dispatcher turn 读取并清空”）。本 spike 的终端
路径暂时用“非 ASCII 后缀”作为提交判据，能处理中/日文提交，但 IME 处于中文模式时输入的
纯 ASCII 串会被当作取消；需要 reactor 提供 `request_text`/受控 text 才能完整。

`ime_probe` 用于单独观察事件；`gui-spike` 已接入 TextBox sink、组合事件和
`CharacterReceived` 普通字符路径（预编辑不再转发）。

## 渲染路线与性能

同一 16MB perf-emitter、200x50、仓库自带 ConPTY：

| 路线 | 空闲 FPS | flood emitter | UI 解析 16MB | 备注 |
| --- | --- | --- | --- | --- |
| 现版 C# Gui（main `ed43459` 干净构建） | — | 49.6 MB/s（pipe），endToEnd 0.85s，peak 128.9MB | — | `tests/perf-terminals.ps1 -Terminal gui -Mode emit -MB 16`；b7cca6f 为 47.7/0.87/173.4 |
| Win2D COM 探针（96 DPI） | **60.0** | 257.8 ms（~65 MB/s） | 首秒内完成，平均 46.9 fps | 窗口 1100x616，WindowId=HWND，reg-free 激活 |
| windows-canvas（96 DPI，DPI-unaware） | **53.0**（200x49） | 229.7 ms（~73 MB/s） | 首秒 10.5MB、3.9 fps；约 2 秒完成 | scale 1.0 |
| windows-canvas（200% DPI） | 51-52 | 229.7 ms | 同上 | 交换链 2200x1236 |

关键结论：

1. **渲染器差异是真实的，但吞吐数字首先被 ConPTY 决定**。系统 ConPTY（未放 conpty.dll）只有
   ~5.9 MB/s；复制仓库自带 conpty.dll/OpenConsole.exe 后两条路线都到 ~65-73 MB/s（emitter 端）。
2. Win2D 在 200x50/96 DPI 空闲正好 60fps，且 flood 首秒内解析完 16MB，平均 46.9fps；
   windows-canvas 空闲 53fps，flood 时出现 3.9fps 的长帧、约 2 秒才解析完。
3. Win2D COM 路线可行：`Microsoft.Graphics.Canvas.dll` 放在 exe 旁即可 reg-free 激活
   （windows-core 的 FactoryCache 会回退到 `DllGetActivationFactory`）；`CanvasSwapChain`
   可直接用 `WindowId = HWND` 建到普通 Win32 窗口上。这复用了现版的 D2D/DirectWrite 思路。
4. 现版 Gui（ed43459）的 49.6 MB/s 是 reader-thread 的 pipe acceptance，endToEnd 0.85s；本 spike 的
   emitter 结果也是 pipe 口径，UI 解析行才是可比项（Win2D 首秒 vs canvas 约 2 秒）。

## 卡点/限制

1. **Win10 加载失败（原版 0.101）**：静态导入 Win11 的
   `TryCreatePackageDependency`/`AddPackageDependency`；self-contained 也无法启动。已在 vendor
   中懒加载修复，详见 `docs/win10-vendor-patch.md`；上游修复后可移除。
2. **ConPTY 必须用仓库自带 conpty.dll**：系统 ConPTY 在本机 Win10 1909 上只有 ~5.9MB/s；
   现版 Gui 的 47.7MB/s 依赖 Windows Terminal 的 OpenConsole。Rust 核心必须 sideload 同一套文件。
3. **IME 的 ASCII 提交/取消判定**：组合事件已够用于抑制预编辑，但 ENDED 的 text 在取消时仍是
   预编辑；需要 TextBox 文本读取/受控 text。当前 spike 只转发非 ASCII 提交。
4. **日文 IME 未测**：本机只安装了 zh-Hans/en-US；事件语义与语言无关，需要在装有 ja-JP 的机器补测。
5. **UIA**：reactor 内容岛的 XAML 树对桌面 UIA 不可见（FromHandle 返回 0 descendants）；现有
   osc7501.ps1 的 UIA 断言方式迁移后需重做。
6. **100% DPI 的 canvas 测量**用 DPI-unaware 进程得到 scale=1.0；窗口被 DWM 放大（视觉模糊），
   交换链是真实 1x 渲染。干净的 96-DPI 会话仍建议复测。
7. **性能瓶颈**：canvas 路线的逐 cell FFI + 每行 draw_text 是长帧主因；Win2D 路线已接近现版
   端到端，但仍需按现版渲染器做分段/缓存。

## 下一步

1. 渲染决策：优先 Win2D COM（复用现版逻辑、60fps、flood 不卡），windows-canvas 仅作为无
   Win2D 依赖的备选；若保留 canvas，需要行缓存/批量 runs。
2. IME：给 vendored reactor 增加 `ElementRef<TextBox>::request_text`（或受控 text），
   在 ENDED 后下一 turn 读取并清空；补 ja-JP 测试。
3. 用仓库自带 conpty.dll 替换 portable-pty 的系统路径（portable-pty 已支持 sideload；正式
   应用应显式构建 ConPTY 层）。
4. 上游：提交 Win10 lazy-load issue + IME composition PR（草稿见 docs）。
5. 无边框 chrome / AppWindow / AppNotification / ARM64 仍待验证。

## 文件

- `src/main.rs`：reactor 窗口 + windows-canvas 绘制 + 键盘/IME sink + FPS/解析统计
- `src/bin/win2d_probe.rs`：Win2D 交换链 + 相同终端管线 + flood 对比
- `src/ghostty.rs` / `src/pty.rs`：ghostty FFI / ConPTY 会话
- `src/bin/ime_probe.rs` / `pty_probe.rs`：IME/ConPTY 隔离探针
- `vendor/windows-reactor/`：0.101.0 + Win10 lazy-load + IME composition 补丁
- `ref/win2d.rs`：Win2D 生成绑定（commit 内保留；`ref/ime*.rs` 仅本地参考）
- `tools/bindgen/`：从 WASDK/Win2D winmd 生成参考绑定
- `docs/win10-vendor-patch.md`、`docs/upstream-ime-pr.md`

## Round 3: Win2D in reactor + IME request_text

### 渲染

- `gui-spike` 默认渲染器已换成 **Win2D-in-reactor**：`SwapChainPanel` +
  `ElementRef::request_set_swap_chain` 拿到 Win2D `CanvasSwapChain` 的原生 `IDXGISwapChain`
  （内部 COM `ICanvasResourceWrapperNative`，IID `5F10688D-EA55-4D55-A3B0-4DDB55C0C20A`，
  来自 Win2D 1.4.0 的 `Microsoft.Graphics.Canvas.native.h`）。
- `windows-canvas` 保留为 Cargo feature：`cargo build --release --features canvas`。
- 整屏文本画到 `CanvasRenderTarget`，空闲帧只 blit / present；行 layout 缓存。
- 200x50 @200% DPI（2200x1172 物理）：空闲 **58.4 fps**（XAML SwapChainPanel 合成上限；
  同一 192 DPI 的纯 Win32 Win2D 窗口 fill-only 为 60.0 fps）。
- 16MB emitter（reactor Win2D）：**299.1 ms**（~56 MB/s pipe）；首秒解析完 16MB，平均 28.8 fps；
  空闲回到 ~58。对照现版 Gui `ed43459`：49.6 MB/s，endToEnd 0.85s，drain 0.53s。
- DPI-unaware 的 windows-canvas 200x49 @scale 1.0：53 fps；Win2D probe 200x50 @96 DPI：60 fps。

### IME request_text

- vendored reactor 新增 `ElementRef<TextBox>::request_text` / `request_set_text`（新的
  `ImperativeRequest::ReadText/SetText`，adapter 直接读写 TextBox，UI 线程）。
- 组合 ENDED 后等 2 个渲染帧，再读取最终 TextBox 文本：
  - 提交：`ime read base="echo " text="echo 你好" suffix="你好"` → 发送 `你好`；
  - 取消：`ime read base="echo " text="echo " suffix=""` → 不发送；
  - 混输：`ime read base="abcecho " text="abcecho 你好" suffix="你好"`，后续 ASCII 继续经
    `CharacterReceived` 发送。
- 读取后 `request_set_text("")` 清空 sink；`base_text` 只在非组合态更新；组合中的第二次
  START（候选/取消）不再覆盖 base。
- 端到端验证（截图 `ime_final.png`）：
  ```
  C:\Users\szz>echo 你好
  你好
  C:\Users\szz>echo abc
  abc
  C:\Users\szz>echo 你好xyz
  你好xyz
  ```
- 焦点：重试从 6 秒延长到 60 秒；窗口在前台启动后可输入；切走再切回仍可能丢 TextBox
  键盘焦点（没有 window activation 事件），需要点击或后续补 activation hook。

### P0 剩余

- 100% DPI：Win2D probe 200x50 @96 DPI **60.0 fps**；reactor Win2D app 在
  `SPIKE_DPI=unaware` 下 scale=1.0、200x49 **59.1 fps**（XAML SwapChainPanel 上限）。
  200% DPI 下 reactor app 58.4 fps；canvas 53 fps。
- 无边框自定义 chrome：reactor 0.101 的 `WindowPolicy` 无边框/标题栏控件；需要
  AppWindow/OverlappedPresenter（WASDK winmd 绑定）或裸 Win32 + 自绘 header，未实现。
- Toast：AppNotification 是 WASDK winmd，windows-rs 默认不投影；unpackaged 激活链路需要
  CLSID/AUMID 与 COM activator，未实现。
- ARM64：已验证。`aarch64-pc-windows-msvc` target 经 rsproxy 镜像安装，VS ARM64 链接器存在；
  `cargo build --target aarch64-pc-windows-msvc --release --bin gui-spike` 成功，exe 为
  **AA64**（3.3MB），build.rs 按架构复制了 ARM64 的 ghostty-vt.dll、conpty.dll 和
  Microsoft.Graphics.Canvas.dll（win-arm64）；`windows-reactor-setup` 铺设 ARM64 WASDK
  运行时。尚未在真实 ARM64 设备上运行/验证 Win2D 与 ConPTY。
- 无边框/toast：未实现；见上。

## Round 4: 无边框 chrome + activation hook + DPI/IME 修正

### fps 门槛（已决定）

- **接受 58–59 fps** 作为 XAML `SwapChainPanel` 的合成上限（2026-12-02）。依据：同一内容的
  裸 Win32 Win2D 窗口 60.0 fps；reactor Win2D 200x50 @200% 58.4、@100% 59.1；windows-canvas
  51–53。子 HWND 承载方案暂停（复杂度/收益不划算），保留为后续选项。
- 当前默认窗口 560x320 DIP（@200% 为 1120x640 物理），101x26 网格，空闲 59 fps。

### DPI：先修进程 awareness（根因）

- reactor 0.101 的 exe 没有 app.manifest，Win32 默认 **DPI-unaware**：`GetDpiForWindow`
  返回 96，XAML 按 1:1 物理像素布局，而 `SwapChainPanel` 的 rasterization scale 仍是 2，
  于是窗口只有 640 物理、swapchain 却是 1280、内容整体 2x 且右侧/下方截断。
- `main` 开头默认 `SetProcessDpiAwarenessContext(-4)`（PerMonitorV2，等价 C# Gui 的
  app.manifest）；`SPIKE_DPI=unaware` 保留作对照。修正后 560x320 DIP 窗口 =
  1120x640 物理，panel metrics 560x304.5 DIP @192，网格 101x26，59 fps。
- Win2D 渲染器：reactor 的 panel metrics 是 **XAML DIP**，不是物理像素；直接用它创建
  `CanvasSwapChain`（DPI = 96*scale）。此前误按物理像素除以 scale 会让终端只占左半屏
  （58 列）；已撤回，恢复 101/116 列铺满。

### 无边框自定义 chrome

- `ref/appwindow.rs`：从 `Microsoft.UI.winmd` 用 `tools/bindgen` 生成 AppWindow /
  OverlappedPresenter 绑定；`chrome::apply_presenter` 调 `SetBorderAndTitleBar(true, false)`。
- **关键时序**：presenter 不能在 `create`（XAML 内容尚未创建）里调用——实测会让 TextBox 的
  原生 `TextChanged`/`TextComposition*` 与 Button `Click` **全部停止送达**（只有路由事件还通）。
  改为 `PostMessage(WM_APP_PRESENTER)` 在首帧后执行，事件恢复。之后再用
  `SetWindowLong(GWL_STYLE) & ~WS_CAPTION` + `SWP_FRAMECHANGED` 强制去掉 Win10 上仍残留的
  系统 caption。
- 自定义 38 DIP header 由 XAML 画（标题 + 三个 Border）；一整条 **分层 owned popup**
  覆盖 header（`GuiSpikeDragBar`，`WS_EX_LAYERED|NOACTIVATE|TOOLWINDOW`，alpha=1）做命中：
  `WM_NCHITTEST` 左侧 `HTCAPTION`（系统拖动/贴靠），右侧三格 `HTMINBUTTON`/`HTMAXBUTTON`/
  `HTCLOSE`；`WM_NCLBUTTONDOWN` 里直接调 `chrome::minimize/maximize/close`（WinUI 窗口的
  DefWindowProc 不执行 NC 命令，转发无效）。header 宽度/高度用 panel 的 rasterization scale
  （`chrome::set_scale`），因为 `GetDpiForWindow` 在 Rust 侧仍返回 96。
- 200% DPI 实测（DPI-aware 脚本）：拖动 0,0→160,120；最小化 iconic=True；最大化 zoomed=True；
  关闭进程退出；右边缘缩放 1000→880（presenter 保留 resize border）；拖到顶部贴靠
  zoomed=True；工作区居中。caption 字形（—/□/✕）可见；hover/pressed 状态未做（XAML 指针
  在 200% 下坐标不缩放，见下）。
- **已知残留**：Win10 上 WinUI 仍保留默认 TitleBar 区（约 36 px）在自定义 header 上方；
  presenter/原生 style 都去不掉。需要在 reactor 层调用
  `Window.SetExtendsContentIntoTitleBar(true)`（或不带 TitleBar 控件的等价路径）。Windows 11
  的 snap layouts Regions flyout 在 Win10 1909 不可用；Aero Snap 正常。

### XAML 指针输入的 DPI 问题（重要发现）

- PerMonitorV2 + 200% 下，reactor 的 XAML **指针输入没有按 DPI 缩放**：点击 client (410,38)
  物理坐标，`PointerEventInfo.window_y` = 38.5（DIP 空间的 header 高 38，点落在 content），
  视觉上 caption 在 1004..1280 物理却点不到；终端 selection/未来的 palette 同样会偏 2x。
  键盘/IME 不受影响。当前 chrome 用 Win32 overlay 绕开；长期需要上游修复（见
  `docs/reactor-dpi-findings.md`）。

### IME 端到端（本轮补跑）

- 中文提交：Shift 切英文输入 `echo `，再切中文拼音 `ni'hao`，空格选词 → `ime changed ...
  echo 你好`，`ime ended`，`ime read base="echo " text="echo 你好" suffix="你好"`，shell
  `echo 你好` 输出（total 168→303）。
- 取消：拼音 `a'b'c` 后 Esc → 第二次 START、ENDED，`ime read ... suffix=""`，不上屏。
- ASCII 混输：英文 `echo ` 走 TextChanged 逐字发送，中文提交只发后缀。
- 组合期间（composing）所有按键放行给 IME；Enter/Space 选词/提交、Esc 取消，不再被
  content Border 的 PreviewKeyDown 截走。
- 附带修的 bug：组合中的第二次 START（候选/取消）不再覆盖 `base_text`。

### Activation hook

- chrome 在 `WM_ACTIVATE`/`WM_SETFOCUS` 里 `PostMessage(WM_APP_FOCUS)`，由 WndProc 调
  `ElementRef<TextBox>::request_focus()`；组件内重试从 40（20s）/60s 降到 **4 次（2s）** 仅
  覆盖首帧。实测 20s 后（重试早已结束）切到 notepad 再切回，直接输入 `xyz` 触发
  `ime start/changed`，焦点恢复，无 60s 轮询。

### 运行与验证

```bash
cargo build --release
target/release/gui-spike.exe                 # 默认 560x320 DIP, PerMonitorV2
SPIKE_DPI=unaware ...                        # 旧 DPI-unaware 对照
```

- 截图：`final_shot.png`（居中窗口）、`rev_shot.png`（116 列铺满）。
- 鼠标坐标脚本必须**先 SetProcessDpiAwarenessContext(-4)**，否则 PowerShell 的
  GetWindowRect/SetCursorPos 被虚拟化一半，全部点偏。

### 仍未完成

- Win10 默认 TitleBar 区去掉（`SetExtendsContentIntoTitleBar`）。
- caption hover/pressed 视觉；Windows 11 的 snap-layouts Regions。
- Toast（AppNotification 激活链路）尚未开始。
- 真实 ARM64 设备运行；XAML DPI 输入的上游修复。

## Round 5: Win32 指针层、selection/palette、chrome 收尾、toast

### 指针层（200% DPI 绕过，已生效）

- WinUI 3 的输入走 CoreMessaging/raw input：top、DesktopChildSiteBridge、InputSiteWindowClass
  的 `WM_MOUSE*`/`WM_POINTER*` 子类都收不到消息；XAML 指针把物理像素当 DIP（见
  `docs/upstream-xaml-pointer-dpi.md`）。
- 方案：顶层窗口 `RegisterRawInputDevices(RIDEV_INPUTSINK, mouse)` → `WM_INPUT` →
  `GetCursorPos` → `ScreenToClient` → 除以 panel rasterization scale → DIP；前景/客户区过滤；
  点击时 `request_focus` 恢复 TextBox 焦点（`click focus Ok(true)`）。
- terminal selection：down/move/up → ghostty `OPT_SELECTION`+`POINT_VIEWPORT`+grid ref；
  复制用 formatter（plain/trim/unwrap）→ Win32 剪贴板；松开自动复制（P0 演示；正式版是
  copy-on-select 配置）。实测拖选 `crosoft Windows [版本 10.0.18363.1556]`，
  `copy 40 bytes ok=true`，`Get-Clipboard` 一致；高亮截图 `selcopy_shot.png`。
- palette：Win2D 绘制 5 行（Copy/Paste/Clear/Show toast/Close），raw 命中行、选中/hover；
  Ctrl+Shift+P/C/V；点击执行（正式版是 XAML palette，这里用 Win2D 验证指针层）。
  截图 `pal3_shot.png`。
- 键盘/IME 原路径不变；启动 4 次重试 + activation hook。

### chrome 收尾

- 折叠 `TitleBar` 控件触发 reactor 的 `SetExtendsContentIntoTitleBar(true)` +
  `preferred_height(Collapsed)`：WinUI 默认 ~36px TitleBar 条去掉，panel 304.5→275 DIP。
- caption hover：覆盖层 `WM_NCMOUSEMOVE` 的命中码 → `LocalSender` `Message::Hover` →
  XAML 三个 Border 背景重绘（min/max 灰、close 红）；`WM_NCMOUSELEAVE` 清除。
  截图 `hover_close2.png`（close 红色生效）。

### toast（弹出已验证，点击激活未打通）

- bindgen 生成 `ref/appnotifications.rs`（AppNotifications + Builder）；AUMID
  `GuiSpike.P0`；`SetCurrentProcessExplicitAppUserModelID`；`AppNotificationManager.Default`
  + `NotificationInvoked` + `Register()`；`AppNotificationBuilder` AddText/AddArgument/Build；
  `SPIKE_TOAST=1`（2.5s）或 palette "Show toast" 触发。
- 实测：`aumid result=0`、`registered`、`toast shown`；右下角横幅出现
  （`toast_right.png`）。点击 toast 后 `%TEMP%\gui-spike-toast.log` 无 `invoked`。
- 卡点：Win10 unpackaged 的点击激活需要 Start 菜单快捷方式携带 `System.AppUserModel.ID`
  （shell-link 的 IPropertyStore；`SHGetPropertyStoreFromParsingName`+GPS_READWRITE 写的是
  .lnk 文件属性存储，读回为空）；Inno `[Icons] AppUserModelID` 方案可行但 setup 在本机
  安全软件下挂起（已终止并清理）。第二进程激活还需要 `AppInstance.GetCurrent().GetActivatedEventArgs()`
  （C# Program 的做法），当前 spike 只在 create 里 init/Register。
- 下一步：用 ShellLink 的 IPropertyStore 或成功的 Inno 安装创建带 AUMID 的快捷方式；
  处理运行中事件与第二进程参数；记录 wpndatabase/截图。

### ARM64 / 剩余

- ARM64 交叉编译已验（AA64 exe + payload）；无真实设备，待办。
- 剩余：toast 点击激活、XAML 指针上游修复、真实 ARM64 设备。

## Round 6: toast 激活收尾 + P0 状态/go-no-go

- ShellLink 的 IPropertyStore（不是 .lnk 文件属性存储）写入 `System.AppUserModel.ID` 成功：
  `toast-shortcut/make-shortcut.ps1`，读回 `aumid=GuiSpike.P0`；快捷方式在 Start 菜单。
- 点击横幅：shell 确实按 AUMID 启动了激活进程（日志出现第二条 `toast: aumid`，多出 13MB/36K
  的 gui-spike 进程），但激活进程在 `AppInstance.GetCurrent()/GetActivatedEventArgs()` 处挂住，
  未到达 `WM_COPYDATA` 参数转发/前台聚焦。AppLifecycle 第二进程路径在 C# 里是在 XAML App 启动
  之前读取，Rust 侧同样的前置读取仍挂起；替代路径（Inno 快捷方式、手工 COM activator）已记录在
  `docs/p0-status-and-go-no-go.md`，本轮不再耗时间。
- 已实现（代码）：`ref/applifecycle.rs` 绑定、`toast::forward_activation()`（AppInstance 参数 →
  查找运行窗口 → SetForegroundWindow + WM_COPYDATA → 激活进程退出）、首实例 `WM_COPYDATA`/
  `WM_APP_TOAST` 处理 + `chrome::activate()`。快捷方式脚本与 docs/P0 状态表已提交。
- P0 结论：**不启动全量迁移，维持 C# Gui**；理由：XAML 指针 DPI、reactor 原生事件/Presenter
  时序、unpackaged toast 激活三条都需要上游/大量 Win32 复写，而性能无净收益（58-59 fps 是
  XAML 合成上限，C# 同样）。P0 状态表、证据路径、go/no-go 与替代路径见
  `docs/p0-status-and-go-no-go.md`。
