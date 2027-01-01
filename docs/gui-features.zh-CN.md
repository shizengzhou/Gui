# Windows 版 Gui 功能清单

> 范围：本仓库中的 Windows 版 Gui（WinUI 3 应用）截至 2026-12 已实现的功能。
> 依据：`AGENTS.md`、`site/docs/`、`windows/Gui.Core` 与 `windows/Gui/Term` 源码、`Gui.Cli` 命令行入口。
> 说明：配置键覆盖 Ghostty 1.4 全集，其中少数键仅能解析、暂无对应行为，文中已单独标注。

## 定位与架构

- 面向 Windows 10 1809（build 17763）及以上，支持 x64 / ARM64 的原生终端模拟器。
- 界面层为 WinUI 3 控件，渲染层为 Win2D + DirectWrite，窗口 chrome 自绘。
- VT 解析直接使用官方预编译的 **libghostty-vt**，行为与控制序列跟随 Ghostty（xterm 兼容、协议来源兼容、事实标准兼容）。
- 进程通过 **ConPTY** 承载（优先使用随应用附带的 Windows Terminal ConPTY）。
- 配置格式、内置主题集、键位语法、终端语义均对齐 Ghostty 1.4。

## 1. 窗口、标签页与分屏

### 多窗口与窗口 chrome

- 多窗口；`Ctrl+Shift+N` 新建窗口，新窗口可继承当前 shell 工作目录（`window-inherit-working-directory`）和字体大小（`window-inherit-font-size`）。
- 无系统标题栏，标题栏、标签栏、窗格标题栏由 WinUI 控件构成。
- 原生拖拽（窗口移动、贴靠、拖拽还原、双击最大化、系统菜单）、Windows 11 Snap Layouts。
- 最大化、全屏（按原窗口矩形精确恢复）、窗口置顶（`toggle_window_float_on_top`）、重置窗口尺寸（`reset_window_size`）。
- 初始窗口大小与位置可配置：`window-width`、`window-height`（按单元格扩展）、`window-position-x`、`window-position-y`。
- 窗口主题：`window-theme = system / light / dark`。
- 窗口保存状态：`window-save-state` 保存标签、分屏、命令，并借助 libghostty 快照恢复屏幕与滚动历史（恢复后重新启动 shell 并叠加在历史之上）。
- 关闭确认：`confirm-close-surface` 在 shell 仍有命令运行时才确认；空闲提示符下直接关闭（依赖 shell 集成判断）。

### 标签栏

- 位置可选：`tab-position = top / left / right`。
- 左右侧栏可拖宽（各侧独立记忆，`sidebar-width-left` / `sidebar-width-right`，范围 160–480 DIP，并保证窗格最少 320 DIP）。
- `Ctrl+Shift+B` 收起/展开标签栏；`window-show-tab-bar` 可关闭。
- 标签操作：新建、上一个、下一个、最后一个、跳转到 1–8、左右移动、移动到新窗口、关闭当前/其他/右侧。
- 标签重命名：通过标签菜单的 Rename 项（`prompt_tab_title`）；提交自定义标题，清空则交还给 shell 标题。
- 每个标签显示 shell 图标与标题；`window-title-font-family` 可指定标签标题字体。
- 新标签插入位置：`window-new-tab-position = after-current / end`。

### 分屏

- 新建方向：右、下、左、上（`new_split:*`）。
- 焦点切换：上/下/左/右、上一个/下一个（`goto_split:*`）。
- 边界拖拽调整比例；聚焦时拖拽实时重排；每个分屏最小 40 DIP。
- 均分（`equalize_splits`）、缩放当前分屏（`toggle_split_zoom`）、只读模式（`toggle_readonly`）、关闭分屏（`close_surface`）。
- 未聚焦分屏外观：`unfocused-split-opacity`、`unfocused-split-fill`、`split-divider-color`。
- 鼠标重排分屏（对齐 Ghostty 1.4）：
  - 拖拽窗格标题栏的图标/目录区域作为把手；`drag-handle = auto / always / never`。
  - `pane-header = hidden` 时以顶部中央三点为抓取把手，指针进入顶部悬停带时显示。
  - 拖拽生成浮动卡片与目标半区高亮，松手后将窗格从分屏树取出并插入目标分屏旁，保留会话、滚动历史与工作目录。
  - Esc 或丢失捕获取消；缩放中的标签禁用拖拽。
- 紧凑/浮岛布局：`compact = true`（贴边方角、1 DIP 分隔）或 `false`（圆角浮岛、6 DIP 间距）。
- 窗格标题栏：显示 shell 图标、当前目录、程序状态徽标；`pane-header = show / hidden` 可整条隐藏。
- 左侧/右侧标签栏顶部有侧栏开关、新建标签、搜索按钮，空间不足时自动折叠为溢出菜单。

## 2. 快速终端（下拉终端）

- 从屏幕边缘滑出/滑入的无边框窗口，隐藏而非销毁，shell 与滚动历史在多次开关之间保留。
- 位置：`quick-terminal-position = top / bottom / left / right / center`。
- 尺寸：`quick-terminal-size`（百分比、像素或双轴）。
- 显示器：`quick-terminal-screen = mouse / primary`。
- 动画时长：`quick-terminal-animation-duration`（0 关闭动画）。
- 失焦自动隐藏：`quick-terminal-autohide`。
- 触发方式：`global:` 全局键位（系统级 `RegisterHotKey`，无默认组合键，可在配置中绑定或从命令面板调用 `toggle_quick_terminal`）；组合键被其他应用占用时记录警告。
- 始终使用紧凑布局；忽略 `tab-position` 与 `window-show-tab-bar`；`Alt+F4` 仅隐藏窗口。

## 3. 渲染、字体与输入

### 渲染

- Win2D GPU 加速绘制；libghostty-vt 提供增量渲染态（脏区消费），每帧重绘。
- 背景图片绘制在整个窗格框架之后（含标题带与内边距），文字网格画布保持透明叠加。
- 字体经 DirectWrite 排版（含自定义字体集合以加载随应用字体）。

### 字体

- 字族可按常规、粗体、斜体、粗斜体分别指定：`font-family`、`font-family-bold`、`font-family-italic`、`font-family-bold-italic`。
- 字体样式与变体：`font-style-*`、`font-variation-*`、`font-synthetic-style`。
- OpenType 特性：`font-feature`（如 `-calt` 禁用连字、`-liga`、`-dlig` 等）。
- 码点映射：`font-codepoint-map`、`clipboard-codepoint-map`。
- 整形断点：`font-shaping-break`。
- 度量微调：`adjust-cell-width`、`adjust-cell-height`、`adjust-font-baseline`、下划线/删除线/上划线的位置与粗细、光标粗细与高度、制表符/图标高度等。
- 随应用内置 Symbols Nerd Font（进程内注册，无需系统安装）；默认字体 Consolas。
- 内置字体浏览器：`gui +list-fonts`，Enter 将选择写入配置。

### 字符与输入

- 宽字符、组合字符、代理对、emoji 呈现、盒字符、块元素、内置字形兜底。
- 光标样式：`cursor-style`（block / bar / underline）、`cursor-style-blink`、`cursor-color`、`cursor-opacity`、`cursor-text`。
- 中文/日文 IME：以不可见 1×1 TextBox 承接组字；预编辑文本实时绘制在光标处；提交、取消组字分别处理，取消时丢弃中间串。
- 死键由 IME 流程处理；系统文本输入与快捷键共用统一键盘入口。
- 鼠标隐藏（`mouse-hide-while-typing`）、滚动倍率（`mouse-scroll-multiplier`）、Shift 鼠标捕获（`mouse-shift-capture`）、鼠标上报（`mouse-reporting`）、点击重复间隔（`click-repeat-interval`）。

## 4. 外观与主题

- 内置数百套 Ghostty 主题（按背景亮度分到 light / dark），另有内置设计主题 `Gui Light` 与 `Gui Dark`。
- 分离亮/暗主题：`theme = light:...,dark:...`；`window-theme` 决定使用哪一侧（`system` 跟随 Windows 外观）。
- 用户主题目录：配置旁的 `themes` 文件夹（`%APPDATA%\gui\themes`），同名主题覆盖内置版本；按背景亮度自动分类。
- 颜色覆盖：`background`、`foreground`、`cursor-color`、`cursor-text`、`selection-foreground`、`selection-background`、`palette`、`palette-generate`、`palette-harmonious`、`minimum-contrast`、`bold-color`、`faint-opacity`。
- 主题浏览器：`gui +list-themes` 交互式预览（All/Light/Dark 筛选、亮度排序列表、16 色 ANSI 与 shell/代码示例），Enter 只写回对应 `light:` 或 `dark:` 半区；输出重定向时逐行打印名称。
- 应用内：设置页的亮色/暗色主题列表可搜索，选中即应用并写回配置；命令面板按背景亮度分组列出并实时预览。
- 背景图片：`background-image`、`background-image-opacity`、`background-image-position`、`background-image-fit`、`background-image-repeat`。
- 窗口材质与透明度：`background-opacity`、`window-background-opacity`、`window-backdrop = acrylic / mica / micaalt`（Windows 11 优先所选材质，Windows 10 回退亚克力）。
- 自定义着色器：
  - `custom-shader` 支持多行、多级叠加。
  - 支持 Shadertoy 风格 GLSL，运行时经 GLSL → SPIR-V → HLSL → DXBC 编译成 Win2D `PixelShaderEffect`。
  - 支持 `custom-shader-animation`，并可仅让焦点窗格运行动画。
  - 编译结果按路径与时间戳缓存，编译在后台线程进行。
- 界面语言：English、简体中文、跟随系统（`language`）。

## 5. 交互、选择与剪贴板

### 选择

- 鼠标单击/拖拽选择；双击选词、三击选行（间隔由 `click-repeat-interval` 控制）。
- 跨行与软换行选区处理；按 `selection-word-chars` 决定单词字符集。
- 键盘扩展选区（`adjust_selection:left/right/up/down`）、全选（`select_all`）、滚动到选区（`scroll_to_selection`）。
- 选区清除策略：`selection-clear-on-typing`、`selection-clear-on-copy`。

### 复制与粘贴

- 复制为纯文本（`copy_to_clipboard` / `copy_to_clipboard:plain`）、VT/ANSI（`copy_to_clipboard:vt`）、HTML（`copy_to_clipboard:html`）。
- 复制 URL（`copy_url_to_clipboard`）、复制标题（`copy_title_to_clipboard`）。
- 粘贴（`paste_from_clipboard`）、从选区粘贴（`paste_from_selection`）。
- `copy-on-select = none / primary / clipboard / both`（Windows 无主选区剪贴板，`primary` 不生效，`both` 复制到系统剪贴板）。
- 右键菜单：`right-click-action`，默认显示 Copy/Paste 菜单；中键粘贴（`middle-click-action`）。
- 粘贴保护：`clipboard-paste-protection` 对多行或含控制字符的文本先确认；`clipboard-paste-bracketed-safe` 在 bracketed paste 下跳过确认。
- 从资源管理器复制的文件优先按路径粘贴，按 shell 安全引用并用空格连接。
- 屏幕/选区导出（`write_screen_file` / `write_selection_file`）：将屏幕或选区格式化为临时文件（txt / vt / html），随后可复制路径、粘贴路径或直接打开。

### 剪贴板协议

- OSC 52 与 kitty 剪贴板协议通过 Win32 剪贴板同步应答。
- 只服务文本 MIME 类型，图片返回 `unsupported`。
- `clipboard-read` / `clipboard-write` 支持 allow / deny / ask（ask 当前等同 deny，无阻塞弹窗）。
- `clipboard-write-limit-bytes` 限制单次写入字节数。

## 6. 搜索、链接与滚动

### 搜索

- 每窗格独立查找条：`Ctrl+Shift+F`（`start_search`），`search_selection` 可搜索当前选区。
- 覆盖滚动缓冲；25 ms 增量扫描；高亮全部候选与当前选中项；颜色可配（`search-*`）。
- Enter / Shift+Enter 导航；Esc 或点击终端关闭（`end_search`）。

### 链接

- Ctrl+点击打开链接：优先解析 OSC 8 超链接（`ghostty_grid_ref_hyperlink_uri`），否则扫描单元格文本中的 URL / 本地路径。
- `link-url`、`link-osc8` 分别控制两类链接；相对路径按窗格工作目录解析。
- 悬停显示下划线与 URL 预览徽标（`link-previews = true / osc8 / false`）。
- 命令行动作：`copy_url_to_clipboard`、`copy_title_to_clipboard`。

### 滚动

- 滚动到顶部/底部（`scroll_to_top` / `scroll_to_bottom`）、翻页（`scroll_page_up` / `scroll_page_down`）。
- 滚动到选区、在提示符之间跳转（`jump_to_prompt:±1`，依赖 shell 集成）。
- `scroll-to-bottom` 可分别控制按键与输出两种情况（`keystroke` / `output` / `no-keystroke` / `no-output`）。
- 滚动条：`scrollbar = system / never`（`system` 仅在历史超出可视区时显示）。
- 滚动缓冲上限：`scrollback-limit-bytes`（默认 50 MB）、`scrollback-limit-lines`（默认 unlimited），两者先到先裁。
- `mouse-scroll-multiplier` 控制每格滚轮行数（Windows 滚轮为离散设备）。

## 7. Shell 集成、通知与程序状态

### Shell 集成

- `shell-integration = detect`（默认）：
  - PowerShell（`powershell` / `pwsh`）：以 `-NoExit -EncodedCommand` 内联注入脚本，不落文件、不改 profile。
  - Git for Windows bash：生成 `%TEMP%\gui\bash-integration-<hash>.bash`，通过 `--rcfile` 加载；登录 shell 被改写为 rcfile 形式，WSL 启动器不注入。
  - 自动经注册表 `HKLM\SOFTWARE\GitForWindows` 定位 Git 自带 bash，避免 `bash` 被解析到 System32 的 WSL 启动器。
  - `zsh` / `fish` / `elvish` / `nushell` 名称可识别，但 Windows 无对应脚本，记录提示后以无集成方式启动。
- 注入内容：OSC 133 语义提示符标记（A/B/C/D）与 OSC 7 工作目录上报。
- `shell-integration-features`：`cursor`、`cursor:steady`、`title`；`sudo`、`ssh-*`、`path` 可解析但 Windows 无行为。
- 集成能力：
  - 提示符处使用竖线光标。
  - 标题跟随 shell 工作目录。
  - `jump_to_prompt` 在提示符间前后跳转。
  - `clear_screen` 向 shell 发送换页符（Ctrl+L）。
  - 新标签/分屏继承来源窗格工作目录（`tab-inherit-working-directory`、`split-inherit-working-directory`）。
  - 根据命令运行状态决定关闭确认。
  - 命令结束触发通知。
- 无集成时（如 `shell-integration = none`）通过子进程扫描判断是否仍有命令在运行。

### 通知与铃铛

- 命令结束通知：`notify-on-command-finish`（按 always / never / unfocused 等模式）、`notify-on-command-finish-action`（铃铛、系统通知）、`notify-on-command-finish-after`（延迟秒数）。
- 进度上报：OSC 9;4 进度状态与百分比，`progress-style` 控制显示样式。
- 程序状态（OSC 7501）：支持 blocked / working / done / error 等状态、kind、消息、进度，记录层级与继承；窗格标题栏显示状态徽标；`notify-on-program-status` 可分别通知 blocked / done / fail。
- 桌面通知：Windows App 通知（含 Toast 激活参数）、`desktop-notifications`。
- 铃铛：`bell-features`（system / audio / attention / title / border）、`bell-audio-path`、`bell-audio-volume`；系统通知失败时回退到任务栏闪烁。

## 8. 终端（VT）与开发者特性

- 解析与终端语义由 libghostty-vt 提供，与 Ghostty 对同样的查询给出同样的回答。
- 主要协议与能力：
  - Kitty 图形协议：PNG 解码、图片存储上限（`image-storage-limit`）、图形动画 tick。
  - Kitty 键盘协议。
  - 同步输出（synchronized rendering）。
  - 亮/暗模式上报。
  - 颜色上报：OSC 4/10/11/12 查询，`osc-color-report-format` 可改写回复格式（16-bit / 8-bit 等）。
  - OSC 52 / kitty 剪贴板读写。
  - OSC 8 超链接、标题上报、桌面通知、OSC 133/7、OSC 9;4、OSC 7501。
  - 鼠标上报编码与键盘编码由 libghostty 的编码器按终端模式生成。
- 启动与会话控制：
  - `command`、`initial-command`、`working-directory`。
  - `env`、`input`、`wait-after-command`、`abnormal-command-exit-runtime`。
  - `term`、`enquiry-response`、`vt-kam-allowed`、`vt-window-resize-allowed`、`vt-xt-checksum-extension`、`vt-xt-checksum-report`。
- 终端状态快照：libghostty 快照编码/解码用于窗口状态恢复，将历史画面重新绘制后启动新 shell。
- 已识别但暂无行为的 Ghostty 1.4 配置键：`scrollback-compression`、`link`、`gtk-*` 等。

## 9. 配置、设置与键位

### 配置文件

- 路径：`%APPDATA%\gui\config`，与 Ghostty 相同的 `key = value` 文本格式。
- 键名不区分大小写；值可带引号或不带；空值恢复默认（列表键清空）；未知键给出警告并忽略。
- `config-file` 可多次出现：相对路径相对于声明它的文件；前缀 `?` 表示文件不存在时跳过；被引入文件在当前文件之后加载并覆盖；检测循环引用并警告。
- 命令行覆盖：任意配置键可写成 `--key=value`，仅作用于本次启动；`--config-file=PATH` 追加配置文件；`--config-default-files=false` 不读取默认配置。
- 热重载：`Ctrl+Shift+,`（`reload_config`）在不重启的情况下重读配置；主题、字体、分屏、滚动、标签栏、语言等即时生效；`command`、`working-directory` 等仅影响新窗格。

### 设置窗口

- `Ctrl+,`（`open_config`）打开独立设置窗口；再次按下复用已有窗口。
- 页面：General、Appearance、Terminal、Profiles、Keys、Notifications、About。
- 设置页搜索；改动实时应用并写回配置文件；通过防抖广播同步到其他终端窗口。
- 配置变更时仅在没有对话框/弹出菜单/按键捕获时重建页面，避免打断编辑。

### 配置档案（Profiles）

- 内置档案：Command Prompt、Windows PowerShell、PowerShell、WSL，以及三个管理员变体。
- 支持从设置页新增、编辑、删除档案；每个档案保存为配置旁 `profiles/` 目录下的独立键值文件。
- 档案字段：名称、命令、工作目录、是否以管理员身份运行。
- `new-tab-profile` 指定新标签默认档案；新标签菜单可按档案启动。

### 键位与动作

- 动作目录按 标签 / 分屏 / 终端 / 剪贴板 / 搜索 / 窗口 / 应用 七组管理；命令面板、设置页快捷键页、分发器共用同一张表。
- 动作具备作用域（窗口级 / 窗格级）与前置条件（选区、搜索进行中、多标签、多分屏、可向上/下滚动、标签槽位等）。
- `keybind` 支持：
  - 链式序列：`ctrl+a>n=new_tab`；前缀键等待无超时，不匹配时把暂存按键回放给 shell。
  - Key tables：`foo/ctrl+a=...`，`activate_key_table` / `activate_key_table_once` / `deactivate_key_table` / `deactivate_all_key_tables`；表内绑定可遮蔽下层，`foo/` 清空表。
  - 作用域前缀：`all:`（对每个窗格执行）、`global:`（系统级注册，隐含 `all:`）。
  - 修饰前缀：`unconsumed:`（动作执行后继续传给 shell）、`physical:`（只按物理键码匹配）、`performable:`（前置条件不满足时继续查找）。
  - 特殊动作：`ignore`、`unbind`、`text:`、`csi:`、`esc:`、`cursor_key:`。
  - `key-remap` 重新映射物理键。
- `+list-keybinds` 输出当前生效键位，保持 Ghostty 的 `keybind` 行格式。

### 命令面板

- `Ctrl+Shift+P`（`toggle_command_palette`）。
- 列出动作目录中的每个动作及其当前快捷键；根据前置条件过滤。
- 支持实时预览并切换主题、切换标签栏位置/紧凑模式等布局开关；执行后写回配置。

## 10. 命令行、IPC 与维护

### 伴随 CLI

- `gui` 提供以下 `+动作`：
  - `+show-config`：按 Ghostty 格式输出有效配置；`--default --docs` 列出全部键及单行说明。
  - `+list-keybinds`：输出当前生效按键绑定。
  - `+list-fonts`：交互式字体浏览器，Enter 写入 `font-family`。
  - `+list-themes`：交互式主题浏览器，Enter 写入对应亮/暗半区。
  - `+new-tab`：在运行中的实例打开新标签；未运行时启动应用。
  - `+help`、`+version`。
- 所有配置键可作为 `--key=value` 启动参数；键或值错误时以退出码 2 结束，不启动进程。

### IPC 与实例协同

- 通过命名管道与运行中的实例通信（`Gui.Core/Terminal/IpcServer.cs`、`Gui.Core/Terminal/IpcProtocol.cs`）。
- `gui +new-tab` 复用运行实例；设置、主题、配置广播在多窗口间同步。

### 自动更新

- `auto-update = off / check`（默认 check），`auto-update-channel = stable / tip`。
- 启动时按间隔检查更新，发现新版本时提示；也可从命令面板手动检查。

### 诊断

- `GUI_LOG` 控制日志级别（debug / info / warn / error / off，未知值保持默认）。
- 日志写入 `%TEMP%\gui-startup.log`，每行一条记录，超 2 MB 轮转为 `.1`，每次会话写会话头。
- `debug-tap` / `GUI_TAP=1` 记录双向原始字节的十六进制。
- `crash-dumps` 注册 `HKCU\Software\Microsoft\Windows\Windows Error Reporting\LocalDumps`（DumpType=2）生成完整转储。

## 11. 构建、分发与性能测试

- `Gui.Core` 为无 UI/Windows 依赖的跨平台层；`CoreBoundaryTests` 断言程序集不引用 WinUI/WinRT/Windows SDK。
- Native AOT 自包含 .NET 10，默认产出 x64 / ARM64 安装包（`dist/Gui-<version>-<arch>-setup.exe`），Inno Setup 打包；x86 可构建但无原生内核；`-Variant lite` 仍可按需生成框架依赖包。
- 随应用附带 libghostty-vt（官方预编译）、ConPTY、Symbols Nerd Font、约 890 套 Ghostty 主题。
- 性能与回归测试：
  - 无头解析/每帧读取/滚动裁剪基准（`tests/Gui.PerfTests`）。
  - GUI 启动、shell 交接、空闲 CPU、私有字节（`tests/perf-gui.ps1`）。
  - 与其他终端对比（`tests/perf-terminals.ps1`）、PTY 吞吐（`tests/perf-pty.ps1`）。
  - UI 自动化验证：OSC 7501 徽标、分屏布局、全屏、设置窗口、对话框 Enter、动作目录、标签重命名、CLI 进程行为等。
- 已知问题：Windows PowerShell 5.1 自带 PSReadLine 2.0.0 在浅色主题下输入空格会显式写黑底，属 shell 侧问题，升级 PSReadLine 或使用 PowerShell 7 可解。

## 附：与 Ghostty 的对应与差异

- 复用 Ghostty：libghostty-vt 解析内核、配置格式、键位语法、主题集、终端协议与查询语义。
- Gui 额外提供（Windows 平台实现）：WinUI 原生窗口 chrome、Acrylic/Mica 材质、ConPTY、PowerShell/Git-bash shell 集成、配置档案、独立设置窗口、命令面板、伴随 CLI 与命名管道 IPC、自动更新、中文 IME、常用诊断工具。
- Gui 尚未覆盖的 Ghostty 能力：关闭标签/分屏/窗口的撤销与重做、滚动缓冲压缩（配置键可解析但无行为）、`link` 与 `gtk-*` 等平台专属功能，以及 macOS/Linux 各自的原生菜单、AppleScript、GTK/X11/Wayland 集成等。
