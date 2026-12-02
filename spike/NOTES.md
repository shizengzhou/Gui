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
