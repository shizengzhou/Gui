# Ghostty 功能清单

> 范围：Ghostty 官方（macOS / Linux）截至 2026-12、版本 1.4 的功能概览。
> 依据：Ghostty 官方文档（Features、About、配置与键位参考）及 1.2 / 1.3 / 1.4 发布说明。
> 说明：Ghostty 为跨平台终端模拟器，官方不提供 Windows GUI；其 VT 内核以 libghostty-vt 形式独立发布，可供其他平台复用。

## 定位与平台

- 快速、功能丰富、跨平台的终端模拟器：**macOS**（SwiftUI / AppKit）与 **Linux**（GTK4 / libadwaita）。
- 平台原生界面 + GPU 加速渲染：macOS 使用 Metal，Linux 使用 OpenGL。
- 零配置即可使用：不写配置文件也能获得合理默认值。
- 同时作为库提供：**libghostty**（可嵌入终端）与 **libghostty-vt**（VT 解析内核）。
- 官方不提供 Windows GUI（项目已放弃 Windows GUI 路线）；Windows 上可复用 libghostty-vt。
- 兼容原则：
  1. xterm 兼容：xterm 怎么做，就怎么做。
  2. 协议来源兼容：协议定义终端的特定行为，即使协议未写明也跟随。
  3. 事实标准兼容：被广泛接受为标准的行为，跟随主流意见与使用情况。

## 1. 架构与性能

- 原生界面组件实现窗口、标签、分屏、菜单、「关于」窗口等，而非自绘文本模拟。
- GPU 加速终端网格渲染（Metal / OpenGL）。
- 1.4 引入**滚动缓冲压缩**：对不可见的滚动缓冲进行透明压缩，典型文本负载可减少约 70%–90% 的物理内存；默认滚动缓冲上限随之从 10 MB 提升到 50 MB。
- 1.4 优化 Kitty 图形解析：图像负载改为 SIMD 批量解析，大图像传输更快；整体解析性能继续提升。
- 多线程与增量渲染管线；支持同步输出以避免画面撕裂。

## 2. 窗口、标签、分屏与快速终端

- 原生窗口、标签页、分屏；macOS 与 Linux 按各自平台习惯提供。
- **分屏拖拽重排**：
  - macOS 自 1.3 起支持拖拽分屏到其他分屏、其他窗口或新标签，并与撤销/重做系统集成。
  - Linux/GTK 自 1.4 起对齐该能力（通过把手拖拽重排分屏）。
- **撤销/重做**：1.2 起 macOS 对关闭终端/标签/窗口等操作支持标准 Cmd+Z / Cmd+Shift+Z（可重新绑定）。
- **快速终端（Quick Terminal）**：从屏幕边缘呼出的下拉终端，可绑定全局快捷键；1.2 起在 Linux/GTK 上可用，Linux 上快速终端内支持标签。
- **命令面板**：1.2 加入，可调用大多数 keybind 动作（新建终端、移动焦点、调整选择等）；1.4 支持用鼠标点击条目执行，并可从面板触发「更新并重启」。
- 窗口状态保存与恢复、窗口位置/大小/内边距、确认关闭、最大化/全屏等。

## 3. 终端用户功能

- **滚动缓冲搜索**（1.3）：`Cmd+F`（macOS）/ `Ctrl+Shift+F`（GTK），高亮视口内全部匹配并可导航。
- **原生滚动条**（1.3）。
- **点击移动光标**（1.3，click-to-move cursor）。
- **富剪贴板复制**（1.3）：按格式复制选中内容。
- **AppleScript 支持**（macOS，1.3）。
- **Shell 集成**：为 bash、zsh、fish、elvish、nushell 等 shell 注入提示符标记与工作目录上报（OSC 133 / OSC 7）；支持标题、提示符光标、sudo/ssh 环境、路径等集成特性；1.4 改进 SSH 场景的 shell 集成。
- **选择与剪贴板**：按词/行选择、copy-on-select、剪贴板读写策略、粘贴保护、bracketed paste。
- **链接**：OSC 8 超链接、URL 检测、Ctrl/Cmd+点击打开、悬停链接预览（1.4）。
- **滚动**：离散/精确滚动倍率、滚动到顶/底/选区、滚动条样式、滚动缓冲上限（字节/行）。
- **鼠标**：鼠标上报、Shift 捕获、中键粘贴、右键动作、点击重复间隔。
- **通知与铃铛**：桌面通知、bell features（system / audio / attention / title / border 等）、命令结束通知。
- **搜索**：滚动缓冲全文搜索、增量高亮。
- **配置档案**：通过配置定义可复用的终端启动配置。

## 4. 终端应用开发者特性（VT 与协议）

- **Kitty 图形协议**：
  - 1.4 达到 100% 规范完成度，支持**图形动画**与相对定位，是 Kitty 之外首批支持图形动画的终端之一。
  - 图像负载 SIMD 批量解析，大图像传输更快。
- **Kitty 键盘协议**。
- **同步输出（synchronized rendering）**。
- **亮/暗模式上报**：终端程序可感知系统外观切换。
- **颜色上报**：OSC 4 / 10 / 11 / 12 颜色查询。
- **超链接**：OSC 8。
- **剪贴板**：OSC 52 / kitty 剪贴板协议。
- **桌面通知**：OSC 9 / 777 等通知序列。
- **进度与状态上报**。
- **标题上报**。
- **Shell 集成协议**：OSC 133 语义提示符标记、OSC 7 工作目录。
- **xterm 兼容与新增序列**：1.4 新增软复位（DECSTR）、扩展光标位置报告（DECXCPR）、backarrow key 等序列支持。
- **会话与启动控制**：`command`、`initial-command`、`working-directory`、`env`、`input`、`wait-after-command`、`abnormal-command-exit-runtime`、`term`、`enquiry-response`、`vt-kam-allowed`、`vt-window-resize-allowed` 等。
- **Terminfo** 与终端能力声明。
- 完整的渲染态输出：单元格、样式、颜色、光标、选区、超链接等均可被宿主渲染器读取（libghostty-vt 提供渲染态接口）。

## 5. 外观、主题与字体

### 主题

- 内置主题集（Ghostty 自带大量亮/暗主题）。
- 亮暗分离主题：配置中可分别指定亮色与暗色主题，跟随系统外观或固定一侧。
- 用户主题文件与同名覆盖。
- 主题浏览器：`ghostty +list-themes` 交互预览并写回配置。
- 颜色覆盖：背景、前景、光标、选区、256 色调色板；调色板生成与和谐化、最小对比度等。

### 字体与排版

- 字体族可按常规/粗体/斜体/粗斜体分别指定。
- 连字开关、OpenType 字体特性、字体变体（variable font）、合成样式。
- Nerd Fonts 与内置图标字体支持。
- 码点映射、字体回退与整形控制。
- 字体浏览器：`ghostty +list-fonts` 交互预览并写回配置。
- 单元格宽高、基线、下划线/删除线/上划线、光标尺寸等度量微调。

### 背景与材质

- **背景图片**（1.2）：位置、填充方式、平铺、不透明度。
- 背景不透明度与背景模糊/透明效果。
- **自定义着色器**：Shadertoy 风格 GLSL；支持多级叠加、动画、仅聚焦窗格运行。

### 界面

- 亮/暗外观、平台原生控件与菜单。
- 界面语言与本地化由平台层提供。

## 6. 配置与键位

### 配置

- 纯文本配置文件，每行 `key = value`；`#` 开头为注释。
- 支持 `config-file` 拆分配置：相对路径按声明文件解析，`?path` 为可选，循环引用检测。
- 命令行覆盖：`--key=value` 仅作用于本次启动；`--config-file=PATH`、`--config-default-files=false`。
- 热重载：无需重启即可应用大部分配置（主题、字体、键位等）。
- 校验：`ghostty +validate-config`。
- 配置参考覆盖所有选项：窗口、标签、分屏、字体、主题、颜色、光标、鼠标、滚动、剪贴板、通知、铃铛、shell 集成、自定义着色器、背景图片、快速终端、VT 行为、平台专属项等。

### 键位

- `keybind` 语法与动作目录：
  - 链式按键序列（`ctrl+a>n=new_tab`）。
  - Key tables（`foo/ctrl+a=...`），支持 `activate_key_table` / `activate_key_table_once` / `deactivate_key_table` / `deactivate_all_key_tables`。
  - 前缀：`all:`、`global:`、`unconsumed:`、`physical:`、`performable:`。
  - 特殊动作：`ignore`、`unbind`、`text:`、`csi:`、`esc:`、`cursor_key:`。
  - `key-remap` 重新映射物理键。
- 全局键位：`global:` 在应用未聚焦时也能触发（Linux/GTK 1.2 起支持；macOS 用于快速终端等场景）。
- 命令面板可调用动作目录中的大多数动作。

## 7. 命令行与库

### 命令行

- `ghostty +show-config`：打印有效配置（可按默认值与文档列出全部选项）。
- `ghostty +list-keybinds`：列出当前生效按键绑定。
- `ghostty +list-fonts`：字体浏览器。
- `ghostty +list-themes`：主题浏览器。
- `ghostty +validate-config`：校验配置文件。
- `ghostty +help`、`ghostty +version`。
- 所有配置项可作为启动参数覆盖。

### 库

- **libghostty**：将完整终端能力嵌入其他应用的库。
- **libghostty-vt**：独立发布的 VT 解析内核（终端模拟、渲染态、搜索、选区、键盘/鼠标编码、快照等），被其他平台与项目复用；Windows 版 Gui 即使用此内核。

## 8. 平台原生特性

### macOS

- 原生 SwiftUI / AppKit 界面，原生菜单栏与窗口管理。
- 原生标签与分屏；分屏拖拽重排（1.3）。
- 关闭操作撤销/重做（1.2）。
- AppleScript 支持（1.3）。
- 快速终端（Quick Terminal）。
- Secure Keyboard Entry、窗口恢复、系统外观联动、系统通知与铃声集成等。

### Linux

- GTK4 + libadwaita 原生界面；支持 X11 与 Wayland。
- 全局 keybind（1.2）。
- 原生滚动条（1.3）。
- 分屏拖拽重排（1.4）。
- 快速终端，并支持快速终端内的标签。
- 系统通知、铃声、桌面集成等。

### Windows

- 官方不提供 Windows GUI，也不在路线图中；仅 libghostty-vt 等库可跨平台使用。

## 9. 版本演进速览

### 1.2（2025-09）

- 快速终端登陆 Linux/GTK，支持全局 keybind。
- 命令行面板（Command Palette）。
- 终端背景图片。
- macOS 关闭操作撤销/重做。
- 滚动倍率分别控制离散滚轮与精确触控板（1.2.1）。

### 1.3（2026-03）

- 滚动缓冲搜索（Cmd+F / Ctrl+Shift+F）。
- 原生滚动条。
- 点击移动光标（click-to-move cursor）。
- 富剪贴板复制。
- AppleScript 支持（macOS）。
- 分屏拖拽与拖放到窗口/新标签，并接入撤销/重做。
- key tables 与更完整的键位语法。

### 1.4（2026-10）

- 滚动缓冲压缩：不可见页面压缩约 70%–90%，默认滚动缓冲上限提升至 50 MB。
- Kitty 图形协议 100% 完成：图形动画、相对定位、SIMD 批量解析。
- 解析性能与内存继续优化。
- GTK 分屏拖拽重排，与 macOS 对齐。
- 链接预览（link previews）。
- 新增 VT 序列支持（DECSTR、DECXCPR、backarrow key 等）。
- SSH 场景 shell 集成改进。

## 参考

- [Ghostty Features](https://ghostty.org/docs/features)
- [About Ghostty](https://ghostty.org/docs/about)
- [Ghostty 1.2.0 Release Notes](https://ghostty.org/docs/install/release-notes/1-2-0)
- [Ghostty 1.3.0 Release Notes](https://ghostty.org/docs/install/release-notes/1-3-0)
- [Ghostty 1.4.0 Release Notes](https://ghostty.org/docs/install/release-notes/1-4-0)
- [Ghostty GitHub](https://github.com/ghostty-org/ghostty)
- [Ghostty Configuration Reference](https://ghostty.org/docs/config/reference)
- [Ghostty Keybind Reference](https://ghostty.org/docs/config/keybind/reference)
