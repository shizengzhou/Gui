# P0 spike - windows-reactor + windows-canvas + libghostty-vt + ConPTY

状态：最小闭环可运行（窗口 / ConPTY / ghostty 解析 / canvas 文本 / 键盘输入 / FPS+吞吐），
IME 与 Win10 兼容性已拿到明确结论。全部代码只在 `spike/reactor` worktree，未合回 main。

- worktree: `D:\source\repos\Gui-spike`，branch `spike/reactor`（基于 main `b7cca6f`）
- 工程: `spike/`（bin: `gui-spike`、`ime_probe`、`pty_probe`）
- 主工作树未写入；会话期间主树出现的 `Gui/Gui/Term/TerminalRenderer.cs` 修改不是本 spike 产生的

## 运行

```bash
cd D:/source/repos/Gui-spike/spike
cargo build --release

# 终端闭环（默认 16pt；下面用 10pt 得到 200x50）
SPIKE_FONT=10 SPIKE_CLIENT=1100x618 target/release/gui-spike.exe

# IME 探针
target/release/ime_probe.exe
```

- `SPIKE_FONT`：字号（DIP），默认 16
- `SPIKE_CLIENT`：窗口 client 尺寸（DIP），`WxH`，默认 1200x800
- 终端窗口需要先点一下内容区才有键盘焦点（见卡点 4）
- 吞吐：`tests/perf-emitter` 构建后在终端里运行
  `emit.exe 16 <result.txt>`；result 内容为 `毫秒 字节数`

## 版本（本机实测）

| 组件 | 版本/来源 |
| --- | --- |
| rustc / cargo | 1.99.1 (x86_64-pc-windows-msvc) |
| windows-reactor | 0.101.0（crates.io，**vendored + 懒加载补丁**） |
| windows-canvas | 0.101.0（feature `reactor`） |
| windows-text / windows-core | 0.101.0 |
| windows-reactor-setup | 0.101.0（自包含 WASDK 2.6.4 铺设成功） |
| Windows App Runtime | 2.6.4（self-contained，build.rs 下载） |
| portable-pty | 0.9.0（Windows 后端 = 系统 ConPTY） |
| libghostty-vt | 1.0.2（worktree 内 `Gui/Gui/native/x64/ghostty-vt.dll`，raw-dylib） |
| anyhow | 1.0.105 |
| 机器 | Windows 10.0.18363.1556，2560x1600 @60Hz，200% DPI |

## 已验证

1. reactor 单窗口 + 单 pane，`animated_canvas` 每帧绘制；
2. ConPTY 启动 `cmd.exe`，cmd banner / 中文错误 / 提示符正常；
3. libghostty-vt 解析 VT，cursor 与灰阶文本绘制；
4. 键盘输入回写：点击聚焦后 `echo clicktest` 成功往返（截图 `window3.png`）；
5. 200x50 网格（10pt，200% DPI）空闲 ~50-52 fps；
6. 16 MB emitter：200x50 3223.3 ms（~5.2 MB/s），218x65 4255.6 ms（~3.9 MB/s）；
7. 中文 IME 预编辑序列（截图 `ime7.png`）：
   `TEXT n -> ni -> ni'h -> ni'ha -> ni'hao`，候选框正常；空格提交后观察到 `TEXT ""`。

## 卡点 / 发现

### 1. 原版 windows-reactor 0.101 在 Win10 1909 上加载失败（硬卡点）

- 现象：进程启动即弹「无法定位程序输入点 TryCreatePackageDependency」。
- 根因：`windows-reactor` 的 `native/bindings.rs` 静态链接
  `api-ms-win-appmodel-runtime-l1-1-5.dll` 的 `TryCreatePackageDependency` /
  `AddPackageDependency`（Win11 才有）。即使走 self-contained 路径（根本不调用它们），
  导入表仍导致加载失败。
- 处理：worktree 内 vendor 一份 0.101.0，用 `kernelbase.dll` + `GetProcAddress`
  懒加载；Win10 上 framework-dependent 启动返回 E_NOTIMPL，self-contained 不受影响。
  见 `spike/vendor/windows-reactor/src/native/appmodel_lazy.rs`。
- 影响：Gui 最低支持 Win10 1809；这条必须在正式迁移前上游修复，否则 reactor 现阶段
  不能用于 Gui。

### 2. ConPTY 的 INHERIT_CURSOR 需要终端回 DSR

- portable-pty 固定带 `PSEUDOCONSOLE_INHERIT_CURSOR`；不接 ghostty 的 `OPT_WRITE_PTY`
  回调时，ConPTY 等终端答复，终端看起来「0 字节、全黑」。普通 reader（`pty_probe`）
  也可能卡住。
- 处理：`ghostty_terminal_set(OPT_WRITE_PTY, ...)` 把解析器生成的 DSR/DA 答复写回 PTY，
  banner/prompt 才出现。
- 结论：迁移时必须保留 write-pty 链路，且回调在 `vt_write` 内部执行，不能重入终端。

### 3. IME：0.101 没有组合事件，`on_text_changed` 会把预编辑当普通文本

- 探针（`ime_probe`）用 `ElementRef<TextBox>` + 延时消息聚焦成功（`FOCUS Ok(true)`）。
- 预编辑逐键进入 `TextChanged`：`n / ni / ni'h / ni'ha / ni'hao`；没有
  TextCompositionStarted/Changed/Ended，无法区分预编辑与提交。
- 空格提交后观察到 `TEXT ""`（未受控 TextBox 在被重新 reconcile 时被清空），
  没看到 `"你好"` 的最终值。
- 结论：现版 C# 的「隐藏 TextBox + 组合事件」方案不能直接搬到 stock reactor。
  可选路线：
  a) vendor/上游给 reactor 增加组合事件（推荐，改动集中）；
  b) 受控 TextBox + 自己维护 composition 状态（需要拦截 IME 行为，风险高）；
  c) 放弃 reactor 文本输入，另做输入宿主（工作量大）。
- `ElementRef` 只提供焦点/自动化/SwapChain 等定点集成，不能拿到底层 XAML 控件。

### 4. 初始键盘焦点

- `ElementRef<Border>::request_focus` 返回 false/不产生键盘焦点（Border 不是 Control）；
  点击内容后事件才到达 Border。正式实现需要一个可聚焦的输入控件或 root 焦点方案。

### 5. UIA 树不可见

- 从顶层窗口或 `Microsoft.UI.Content.DesktopChildSiteBridge` 子窗口
  `AutomationElement.FromHandle` 都找不到 TextBox（descendants=0）。
- 现有 `tests/osc7501.ps1` 依赖 UIA 读 header；迁移后需要重新验证/补无障碍树。

### 6. 性能与验收门槛

- 200x50（200% DPI）空闲 ~51 fps，未达到 60 fps；218x65 约 48 fps。
- 16 MB flood 端到端 ~5.2 MB/s（200x50）/ ~3.9 MB/s（218x65）。
- 当前实现瓶颈是「每帧逐 cell FFI + 每行 `draw_text` + 每 cell String 分配」，
  不是 ghostty 解析本身；下一步需要缓存行布局/批量 runs，或改用更接近现版的分段绘制。
- 「现版 80%」的基线尚未在本机记录；需要跑 `tests/perf-terminals.ps1 -Mode emit`
  或单独用同一 emitter 跑 C# Gui。

## 下一步（建议）

1. 给 reactor 打两个小补丁并向 upstream 提 issue/PR：
   - Win10 懒加载 PackageDependency API；
   - TextBox 暴露 TextCompositionStarted/Changed/Ended（IME 必需）。
2. 修复初始焦点（root/可聚焦控件），去掉必须点击的前置条件。
3. 渲染优化：行文本缓存、按行/run 绘制、只重绘 dirty 行；目标是 200x50@60fps，
   再用同一 emitter 与现版 Gui 做 80% 门槛对比。
4. 补 AppWindow/OverlappedPresenter 互操作（无边框 chrome）与 AppNotification
   （WASDK winmd 绑定）验证。
5. ARM64 交叉构建 + windows-reactor-setup 的 ARM64 运行时铺设验证。
6. 记录本机现版 Gui 的 flood 基线（同 emitter、同窗口尺寸、同 DPI）。

## 文件

- `src/main.rs`：reactor 窗口 + canvas 绘制 + 键盘 + FPS/MB 统计
- `src/ghostty.rs`：libghostty-vt 最小 FFI（terminal/render state/row cells/write-pty）
- `src/pty.rs`：portable-pty ConPTY + reader 线程 + 队列
- `src/bin/ime_probe.rs`：IME/组合输入探针
- `src/bin/pty_probe.rs`：ConPTY 读取隔离探针
- `vendor/windows-reactor/`：0.101.0 + Win10 懒加载补丁
- 证据截图：`window3.png`（键盘往返）、`ime7.png`（拼音预编辑 + 候选框）、
  `flood1.png`（218x65 flood）
- 日志：`err.txt` / `rel_err.txt` / `rel200_err.txt` / `ime_err.txt`
