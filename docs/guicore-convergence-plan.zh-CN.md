# Gui.Core 收敛规划（Gui.Core → Gui.Native）

记录日期：2027-01-01。目标：把 `windows/Gui.Core`（约 2.06 万行）收敛为目标结构中的
`windows/Gui.Native`——一层"薄 .NET 核心绑定"，平台中立逻辑全部沉入 Rust `gui-core`，
两个前端（Windows / macOS）通过同一份 Rust 核心 + 各自平台壳工作。

> **对齐说明**：AGENTS.md 末尾已有一份更细的 M0–M4 里程碑（M0 已完成；M1 余项 =
> Windows 侧渲染桥接与 TerminalPane 切换、删除 GhosttyNative.cs；M2 余项 = 类型化
> Config + Settings 领域逻辑；M3 余项 = Text 字形表、Interaction、Strings、
> ThemeTokens、window-state policy、IPC codec；M4 = 薄壳迁入 Gui.Native 并删除
> Gui.Core）。本规划的阶段 A–D 与之对应：A=边界冻结与下沉，B=M1/M2/M3 余项的移植
> 波次，C=M1 余项中的 Windows 切换（待 B 全部完成），D=M4。

**已确认的决策（2027-01-01）**：
1. PTY：采用 **Rust 内置 ConPTY 后端**（`gui-core/src/termio/pty/windows.rs`），
   不走宿主回调注入。
2. Settings：**暂留 Gui.Core**，等阶段 C/M4 拆分时自然解决。
3. 切换节奏：**阶段 C（Windows 切换）等阶段 B 全部波次完成后统一执行**，不双轨。

## 1. 现状盘点

### 1.1 两条前端路径

- **macOS（已收敛完成）**：Swift 直接绑 `gui-core-ffi` 的 C ABI（`macos/` SwiftPM 包 +
  `build/macos/build-core-native.sh` 产 `libguicore.a`）。NativeAOT Gui.Core 桥（提交
  `f6b3ce7`）已被 Swift 直绑取代，Gui.Core 在 macOS 运行时**已无消费方**。
- **Windows（待收敛）**：`Gui`（WinUI 应用）→ `Gui.Core`（C# 平台中立逻辑）→
  `GhosttyNative` 直接 P/Invoke `libghostty-vt`；`Gui.Windows` 提供平台适配
  （ConPTY、Win32、主题门面）。

### 1.2 Gui.Core 构成（按收敛去向分类）

| 目录 | 行数 | 收敛去向 |
| --- | --- | --- |
| `Native/`（GuiCore* 绑定） | 5325 | **保留** → 未来 `Gui.Native` 的主体。已对齐 `gui_core.h` 全量 C ABI，且被 `Gui.CoreNativeSmoke` 在 macOS 上做跨语言一致性验证 |
| `Config/` | 3733 | 移植进 `gui-core`（已有部分镜像）后删除 |
| `Terminal/` | 3510 | 纯逻辑部分移植；**OS 级组件下沉到 `Gui.Windows`**（见 1.3） |
| `Keys/` | 2311 | 移植（`keys_wave3` 波次已部分完成） |
| `Text/` | 2016 | 移植（`text_theme_wave3` 波次已部分完成） |
| `Settings/` | 1761 | **暂留**（决策 2）；M4 拆分时随薄壳处理，其中 Settings 领域逻辑按 M2 波次移植 Rust |
| `Interaction/` | 738 | 移植（`LinkPath` 等已有镜像） |
| `Theme/` | 881 | 移植（`color`/`theme`/`palette_search` 已有镜像） |
| `Diag.cs` + `Strings.cs` | 859 | `Diag` 随 OS 组件下沉；`Strings`（本地化）随应用层处理 |

### 1.3 Gui.Core/Terminal 中的 OS 级组件（已执行下沉，2027-01-01）

`WindowState.cs`、`IpcServer.cs`、`IpcProtocol.cs`、`Updater.cs`、`NewTabLaunch.cs`、
`RestoredCommand.cs`、`SnapshotCache.cs` 已移入 **`Gui.Windows/AppServices/`**（仅依赖
BCL，消费方为应用与 Gui.LogicTests，后者已引用 Gui.Windows 且有 InternalsVisibleTo）。
**例外**：`Tap.cs`、`WindowSizeQueries.cs` 被 `Native/GuiCoreTerminalSession.cs` 使用，
保留在 Gui.Core/Terminal。注意 M3 余项中的 "window-state policy、IPC codec" 指这两类
文件里的**策略/编解码逻辑**后续仍要移植进 Rust，AppServices 只保留 OS 壳（文件 IO、
命名管道）。

### 1.4 Rust 侧缺口

- `gui-core/src/termio/pty/` 只有 `unix.rs`，**无 Windows ConPTY 后端**
- `Settings` 无对应（也不应有）
- `Config`/`Keys`/`Text`/`Theme`/`Interaction` 各有镜像但未覆盖 C# 全量（如
  `config_syntax` 826 行 vs `Config/` 3733 行）

### 1.5 可复用的既有基建

- 绑定层已就绪：`Native/GuiCore*.cs` 15 个文件覆盖 session/frame/config/keys/theme/wave2/wave3
- 一致性门禁已就绪：`tests/Gui.CoreNativeSmoke`（跨语言差分）、`Gui.LogicTests`
  （C# oracle）、`Gui.AbiTests`（布局断言）
- 波次移植模式成熟：wave2 / wave3 / keys_wave3 / text_theme_wave3 均按
  "Rust 实现 + FFI API + 差分测试 + C# 删除"推进

## 2. 分阶段计划

### 阶段 A：划清边界（低风险，先行）

1. `Gui.Core/Terminal` 的 OS 级组件（1.3 清单）下沉到 `Gui.Windows/AppServices/`（已完成）；
   `Settings/` 按决策 2 暂留。
2. 冻结规则写入 AGENTS.md：**Gui.Core 不再新增平台中立逻辑；新逻辑一律进 gui-core**。
3. 不改命名（`Gui.Native` 留到阶段 D，避免中间态反复改 csproj/引用）。

### 阶段 B：补齐 Rust 核心缺口（中风险，按波次）

1. **ConPTY 后端**：`gui-core/src/termio/pty/` 增加 `windows.rs`（参考
   `Gui.Windows/ConPty.cs`）；或采用宿主回调模式（仿 `GuiPngDecoder`，由宿主注入
   PTY 工厂）——先做技术选型 spike 再定。
2. 按波次补齐移植，每波 = Rust 实现 + FFI API + 差分测试通过 + C# 侧标记废弃：
   - B1 `Config`（配置 schema/诊断，最大块）
   - B2 `Keys` 余量（keybind 编辑、action catalog 对齐）
   - B3 `Text` 余量（宽度、box drawing、字体目录）
   - B4 `Theme` 余量（ThemeTokens 对齐）
   - B5 `Interaction` 余量
3. 每波完成即更新 `Gui.CoreNativeSmoke` 覆盖清单。

### 阶段 C：Windows 应用切换数据源（高风险，逐块切换）

1. `GhosttyNative` P/Invoke（libghostty-vt 直调）→ 改走 `Native/GuiCore*` 会话 API
   （gui-core 的 `vt/session` 已封装同一 libghostty-vt，行为由差分测试锁定）。
2. 逐块切换：帧/渲染 → 选择/剪贴板 → 键映射/快捷键 → 主题 → 配置/快照。
   每切一块跑 `tests/*.ps1` UI 回归脚本 + `Gui.LogicTests`。
3. `Gui.Cli` 同步切换（它只依赖 Keybinds/Config/Snapshot/LaunchArguments，量小）。

### 阶段 D：定型

1. Gui.Core 剩余 = `Native/` + Diag/Strings → 改名 `Gui.Native`
   （csproj、`Gui.slnx`、`AGENTS.md`、`build/GuiCore.Native.targets` 同步）。
2. 删除已消失逻辑对应的 C# oracle 测试；保留 smoke 作为长期 ABI 门禁。
3. AGENTS.md 更新边界规则：`Gui.Native` 只允许出现 P/Invoke 与薄包装。

## 3. 关键决策点（已确认，2027-01-01）

1. **PTY 方案**：✅ Rust 内置 ConPTY（`pty/windows.rs`），参考 `Gui.Windows/ConPty.cs`
   与 smoke 的 `AttachPtyProcess` 路径。
2. **Settings 去向**：✅ 暂留 Gui.Core，M4 拆分时随薄壳一并处理（注意 M2 余项中的
   "Settings domain logic" 仍按波次移植进 Rust，view models 本身留 C#）。

> **Profile 平台定位（2027-01-02 决策）**：profile 功能为 **Windows 专属**。
> macOS 侧的独立实现（Swift `TerminalProfile` + `profiles.json` + 设置页 profiles
> 页）已移除；macOS 新建标签走 `effectiveShell`（config `command`），与 profile
> 无关。C# `TerminalProfiles`（GUID + profiles 文件夹 + Windows 内置项）与移植的
> `config/profiles.rs` 保持 Windows 用途；`profile`/`new-tab-profile` 配置项在
> schema 中仍为 `All`（历史配置文件兼容），macOS 前端不再消费。
3. **切换节奏**：✅ 阶段 C 等阶段 B 全部波次完成后再动，避免 Windows 侧长期双轨。

## 4. 风险

- 阶段 C 是行为级切换，涉及渲染/输入路径，Windows UI 回归脚本（17 个 .ps1）必须每块全跑。
- 双轨期 Gui.Core 内 C# oracle 与 Rust 实现并存，差分测试是唯一护栏，不能跳过。
- `GhosttyNative` 的 `internal` 成员被应用大量直调（43 处），切换需要逐个改写调用点。
