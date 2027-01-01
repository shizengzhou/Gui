using System;

namespace Gui;

/// <summary>UI language, driven by the Ghostty "language" option.</summary>
public enum Language
{
    /// <summary>Default: every string is English.</summary>
    English,

    /// <summary>Simplified Chinese.</summary>
    Chinese,
}

/// <summary>
/// Every user-facing string the app draws itself. The standard is English; Chinese is a
/// full translation selected by "language = zh-CN" (or "zh", "chinese").
/// </summary>
public static class Strings
{
    private static Language _language = Language.English;

    /// <summary>
    /// Per-thread override used by <see cref="InEnglish"/>, so reading the English text does
    /// not disturb the language the UI is drawing.
    /// </summary>
    [ThreadStatic]
    private static Language? _override;

    public static Language Current => _language;

    /// <summary>
    /// Selects the language. It is applied once at startup and again whenever the config is
    /// reloaded (`Ctrl+Shift+,`), including in the other open windows.
    /// </summary>
    public static void Use(Language language) => _language = language;

    /// <summary>
    /// Reads a string with its English text even when the UI is in another language, so an
    /// English query still finds a translated command in the palette. Scoped to the calling
    /// thread: the UI keeps drawing the selected language.
    /// </summary>
    public static string InEnglish(Func<string> read)
    {
        Language? saved = _override;
        _override = Language.English;
        try
        {
            return read();
        }
        finally
        {
            _override = saved;
        }
    }

    private static bool IsChinese => (_override ?? _language) == Language.Chinese;

    private static string Pick(string english, string chinese) =>
        IsChinese ? chinese : english;

    // ---- terminal pane ----------------------------------------------------

    public static string SplitRight => Pick("Split Right", "向右拆分");
    public static string SplitDown => Pick("Split Down", "向下拆分");
    public static string SplitLeft => Pick("Split Left", "向左拆分");
    public static string SplitUp => Pick("Split Up", "向上拆分");
    public static string ToggleZoom => Pick("Toggle Split Zoom", "切换分屏缩放");
    public static string ClosePane => Pick("Close Pane", "关闭窗格");
    public static string CloseSplit => Pick("Close Split", "关闭拆分");

    /// <summary>
    /// Printed into a surface whose process died too quickly ("abnormal-command-exit-runtime").
    /// {0} is the exit code, {1} the runtime.
    /// </summary>
    public static string AbnormalExit => Pick(
        "Process exited abnormally: code {0} after {1}",
        "进程异常退出：退出码 {0}，运行 {1}");

    /// <summary>
    /// Printed into a restored surface whose saved command ended soon after starting.
    /// {0} is the exit code, {1} the runtime.
    /// </summary>
    public static string RestoredExit => Pick(
        "Restored command exited: code {0} after {1}",
        "恢复的命令已退出：退出码 {0}，运行 {1}");

    // ---- tab context menu -------------------------------------------------

    public static string RenameTab => Pick("Rename Tab", "重命名标签页");
    public static string CloseOtherTabs => Pick("Close Other Tabs", "关闭其他标签页");
    public static string CloseTabsToTheRight => Pick("Close Tabs to the Right", "关闭右侧标签页");
    public static string MoveTabToNewWindow => Pick("Move Tab to New Window", "将标签页移到新窗口");

    // ---- search -----------------------------------------------------------

    public static string FindPlaceholder => Pick("Search", "搜索");

    // ---- command palette --------------------------------------------------

    public static string PalettePlaceholder =>
        Pick("Search commands, tabs or settings\u2026", "搜索命令、标签页或设置\u2026");

    public static string NewTab => Pick("New Tab", "新建标签页");
    public static string NewWindow => Pick("New Window", "新建窗口");
    public static string ToggleQuickTerminal => Pick("Quick Terminal", "快速终端");
    public static string CloseFocusedPane => Pick("Close Focused Pane", "关闭当前窗格");
    public static string CloseTerminal => Pick("Close Terminal", "关闭终端");
    public static string NextTab => Pick("Next Tab", "下一个标签页");
    public static string PreviousTab => Pick("Previous Tab", "上一个标签页");
    public static string LastTab => Pick("Go to Last Tab", "切回上次使用的标签页");
    public static string ToggleSidebar => Pick("Toggle Sidebar", "显示/隐藏侧边栏");
    public static string IncreaseFontSize => Pick("Increase Font Size", "增大字号");
    public static string DecreaseFontSize => Pick("Decrease Font Size", "减小字号");
    public static string ResetFontSize => Pick("Reset Font Size", "恢复默认字号");

    // ---- clipboard & terminal ----
    public static string ResetTerminal => Pick("Reset Terminal", "重置终端");
    public static string CopyToClipboard => Pick("Copy to Clipboard", "复制到剪贴板");
    public static string CopySelectionPlain =>
        Pick("Copy Selection as Plain Text to Clipboard", "以纯文本复制选中内容");
    public static string CopySelectionAnsi =>
        Pick("Copy Selection as ANSI Sequences to Clipboard", "以 ANSI 序列复制选中内容");
    public static string CopySelectionHtml =>
        Pick("Copy Selection as HTML to Clipboard", "以 HTML 复制选中内容");
    public static string CopyUrl => Pick("Copy URL to Clipboard", "复制 URL 到剪贴板");
    public static string CopyTitle => Pick("Copy Terminal Title to Clipboard", "复制终端标题到剪贴板");
    public static string PasteFromClipboard => Pick("Paste from Clipboard", "从剪贴板粘贴");
    public static string PasteFromSelection => Pick("Paste from Selection", "粘贴选中内容");
    public static string Copy => Pick("Copy", "复制");
    public static string Paste => Pick("Paste", "粘贴");

    // ---- main menu ----
    public static string MainMenu => Pick("Main Menu", "主菜单");
    public static string FileMenu => Pick("File", "文件");
    public static string EditMenu => Pick("Edit", "编辑");
    public static string ViewMenu => Pick("View", "视图");
    public static string WindowMenu => Pick("Window", "窗口");
    public static string ViewLayout => Pick("Tabs Position", "标签栏位置");
    public static string ViewZoomSplit => Pick("Zoom Split", "缩放分屏");
    public static string ViewResizeSplit => Pick("Resize Split", "调整分屏");
    public static string ViewFocusSplit => Pick("Focus Split", "聚焦分屏");
    public static string EditFind => Pick("Find", "查找");
    public static string OpenDirectory => Pick("Open Directory…", "打开目录…");
    public static string CommandPalette => Pick("Command Palette", "命令面板");
    public static string Settings => Pick("Settings", "设置");
    public static string Exit => Pick("Exit", "退出");

    public static string HelpMenu => Pick("Help", "帮助");
    public static string HelpAbout => Pick("About", "关于");
    public static string HelpCheckForUpdates => Pick("Check for Updates", "检查更新");
    public static string UpdateChecking => Pick("Checking for Updates\u2026", "正在检查更新\u2026");
    public static string UpdateUpToDate => Pick("No Updates Available", "没有可用更新");
    public static string UpdateAvailable(string version) =>
        Pick($"Update Available: {version}", $"有可用更新：{version}");
    public static string UpdateFailed =>
        Pick("Update Check Failed, Please Try Again Later", "检查更新失败，请稍后重试");
    public static string UpdateDismiss => Pick("Dismiss update notice", "关闭更新提示");
    public static string HelpReleaseNotes => Pick("Release Notes", "发布说明");
    public static string HelpDocumentation => Pick("Documentation", "文档");
    public static string HelpFeedback => Pick("Feedback", "反馈");

    // ---- settings ----
    public static string SettingsTitle => Pick("Settings", "设置");
    public static string SettingsSearch => Pick("Search settings", "搜索设置");
    public static string SettingsSearchNoMatch => Pick("No matching settings", "没有匹配的设置");
    public static string SettingsNavGeneral => Pick("General", "通用");
    public static string SettingsNavAppearance => Pick("Appearance", "外观");
    public static string SettingsNavTerminal => Pick("Terminal", "终端");
    public static string SettingsNavKeys => Pick("Key bindings", "快捷键");
    public static string SettingsNavAbout => Pick("About", "关于");
    public static string SettingsNavNotifications => Pick("Notifications", "通知");
    public static string SettingsNavProfiles => Pick("Profiles", "配置文件");
    public static string SettingsWindow => Pick("Window", "窗口");
    public static string SettingsWindowSaveState => Pick("Save window state", "保存窗口状态");
    public static string SettingsConfirmClose => Pick("Confirm before closing", "关闭前确认");
    public static string SettingsConfirmCloseRunning => Pick("Running", "运行中");
    public static string SettingsConfirmCloseAlways => Pick("Always", "总是");
    public static string SettingsConfirmCloseNever => Pick("Never", "从不");
    public static string SettingsUpdates => Pick("Updates", "更新");
    public static string SettingsAutoUpdate => Pick("Check for updates automatically", "自动检查更新");
    public static string SettingsLanguage => Pick("Language", "语言");
    public static string ChooseLanguage => Pick("Choose Language\u2026", "选择语言\u2026");
    public static string SettingsWindowAppearance => Pick("Window theme", "窗口外观");
    public static string SettingsTabPosition => Pick("Tabs position", "标签栏位置");
    public static string SettingsTabTop => Pick("Top", "顶部");
    public static string SettingsTabLeft => Pick("Left", "左侧");
    public static string SettingsTabRight => Pick("Right", "右侧");
    public static string SettingsCompact => Pick("Compact mode", "紧凑模式");
    public static string ViewCompact => Pick("Compact Mode", "紧凑模式");

    public static string SettingsCompactDescription => Pick(
        "Drop the pane gaps and rounded corners so the terminal fills the window edges.",
        "去掉窗格间距与圆角，终端内容贴满窗口边缘。");

    public static string SettingsPaneHeader => Pick("Pane header", "窗格头部");
    public static string SettingsPaneHeaderShow => Pick("Show", "显示");
    public static string SettingsPaneHeaderHidden => Pick("Hidden", "隐藏");

    public static string SettingsThemes => Pick("Themes", "主题");
    public static string SettingsSearchThemes => Pick("Search themes", "搜索主题");
    public static string SettingsLightTheme => Pick("Light theme", "浅色主题");
    public static string SettingsDarkTheme => Pick("Dark theme", "深色主题");
    public static string SettingsBackground => Pick("Background", "背景");
    public static string SettingsBackgroundOpacity => Pick("Background opacity", "背景不透明度");
    public static string SettingsWindowBackgroundOpacity => Pick("Window opacity", "窗口不透明度");
    public static string SettingsWindowBackgroundOpacityDescription => Pick(
        "Below 100% the window layer (title bar, tab strip and the gaps around panes) uses the window backdrop material, tinted with the window colour at this opacity.",
        "低于 100% 时窗口层（标题栏、标签栏以及窗格间隙）使用窗口背景材质，并用窗口色按本不透明度着色。");
    public static string SettingsWindowBackdrop => Pick("Window backdrop", "窗口背景材质");
    public static string SettingsWindowBackdropMica => Pick("Mica", "云母");
    public static string SettingsWindowBackdropMicaAlt => Pick("MicaAlt", "云母 Alt");
    public static string SettingsWindowBackdropAcrylic => Pick("Acrylic", "亚克力");
    public static string SettingsWindowBackdropDescription => Pick(
        "The material behind the window layer while window opacity is below 100%, tinted with the window colour at that opacity. Windows 11 uses what you pick; Windows 10 can only use acrylic.",
        "窗口不透明度低于 100% 时窗口层（标题栏、标签栏以及窗格间隙）背后的材质，并用窗口色按该不透明度着色。Windows 11 按所选生效；Windows 10 只能用亚克力。");
    public static string SettingsBackgroundImage => Pick("Background image", "背景图片");
    public static string SettingsBackgroundImageOpacity => Pick("Background image opacity", "背景图片不透明度");
    public static string SettingsBackgroundImagePosition => Pick("Background image position", "背景图片位置");
    public static string SettingsBackgroundImageFit => Pick("Background image fit", "背景图片适配");
    public static string SettingsBackgroundImageRepeat => Pick("Background image repeat", "背景图片平铺");
    public static string SettingsBackgroundImagePositionTopLeft => Pick("Top left", "左上");
    public static string SettingsBackgroundImagePositionTop => Pick("Top", "上方居中");
    public static string SettingsBackgroundImagePositionTopRight => Pick("Top right", "右上");
    public static string SettingsBackgroundImagePositionLeft => Pick("Left", "左侧居中");
    public static string SettingsBackgroundImagePositionCenter => Pick("Center", "居中");
    public static string SettingsBackgroundImagePositionRight => Pick("Right", "右侧居中");
    public static string SettingsBackgroundImagePositionBottomLeft => Pick("Bottom left", "左下");
    public static string SettingsBackgroundImagePositionBottom => Pick("Bottom", "下方居中");
    public static string SettingsBackgroundImagePositionBottomRight => Pick("Bottom right", "右下");
    public static string SettingsBackgroundImageFitContain => Pick("Contain", "包含");
    public static string SettingsBackgroundImageFitCover => Pick("Cover", "覆盖");
    public static string SettingsBackgroundImageFitStretch => Pick("Stretch", "拉伸");
    public static string SettingsBackgroundImageFitNone => Pick("None", "原始大小");
    public static string SettingsBrowse => Pick("Browse…", "浏览…");
    public static string SettingsRemove => Pick("Remove", "移除");
    public static string SettingsStartup => Pick("Startup", "启动");
    public static string SettingsNewTabProfile => Pick("New tab profile", "新标签页配置文件");
    public static string SettingsNewTabPosition => Pick("New tab position", "新标签页位置");
    public static string SettingsNewTabPositionCurrent => Pick("After current", "当前之后");
    public static string SettingsNewTabPositionEnd => Pick("At end", "末尾");
    public static string SettingsTabInheritWorkingDirectory =>
        Pick("Inherit working directory in new tabs", "新标签页继承工作目录");
    public static string SettingsSplitInheritWorkingDirectory =>
        Pick("Inherit working directory in new splits", "新分屏继承工作目录");

    // ---- profiles ----
    public static string SettingsProfilesDescription => Pick(
        "Right-click the new-tab button or use the command palette.",
        "右键“新建标签页”按钮和命令面板中可用。");
    public static string SettingsProfileName => Pick("Name", "名称");
    public static string SettingsProfileCommand => Pick("Command", "命令");
    public static string SettingsProfileWorkingDirectory => Pick("Working directory", "工作目录");
    public static string SettingsProfileAdministrator => Pick("Run as administrator", "以管理员运行");
    public static string SettingsProfileAdminHint => Pick(
        "Opens in a separate elevated window", "在单独的提权窗口中打开");
    public static string SettingsProfileAdd => Pick("Add profile", "添加配置文件");
    public static string SettingsProfileSave => Pick("Save", "保存");
    public static string SettingsProfileEdit => Pick("Edit", "编辑");
    public static string SettingsProfileDelete => Pick("Delete", "删除");
    public static string SettingsProfileDeleteTitle => Pick("Delete profile?", "删除配置文件？");
    public static string SettingsProfileAddTitle => Pick("Add profile", "添加配置文件");
    public static string SettingsProfileEditTitle => Pick("Edit profile", "编辑配置文件");
    public static string SettingsProfileDirectoryPlaceholder => "%USERPROFILE%";
    public static string NewTabWithProfile(string name) =>
        Pick("New tab: " + name, "新建标签页：" + name);
    public static string NewTabWith => Pick("New tab with", "使用配置文件新建标签页");
    public static string SettingsRightClickAction => Pick("Right-click action", "右键菜单");
    public static string SettingsRightClickContextMenu => Pick("Context menu", "上下文菜单");
    public static string SettingsRightClickPaste => Pick("Paste", "粘贴");
    public static string SettingsRightClickCopy => Pick("Copy", "复制");
    public static string SettingsRightClickCopyOrPaste =>
        Pick("Copy or paste", "有选中则复制，否则粘贴");
    public static string SettingsRightClickIgnore => Pick("Ignore", "忽略");

    public static string SettingsFont => Pick("Font", "字体");
    public static string SettingsFontFamily => Pick("Font family", "字体族");
    public static string SettingsFontSize => Pick("Font size", "字号");
    public static string SettingsFontFeatures => Pick("Font features", "字体特性");
    public static string SettingsCursor => Pick("Cursor", "光标");
    public static string SettingsCursorShape => Pick("Cursor shape", "光标形状");
    public static string SettingsCursorBlock => Pick("Block", "方块");
    public static string SettingsCursorBar => Pick("Bar", "竖线");
    public static string SettingsCursorUnderline => Pick("Underline", "下划线");
    public static string SettingsCursorBlockHollow => Pick("Hollow block", "空心方块");
    public static string SettingsCursorBlink => Pick("Blink cursor", "光标闪烁");

    public static string SettingsSelection => Pick("Selection", "选择");
    public static string SettingsCopyOnSelect => Pick("Copy on select", "选中即复制");

    public static string SettingsScrolling => Pick("Scrolling", "滚动");
    public static string SettingsScrollbar => Pick("Scrollbar", "滚动条");
    public static string SettingsScrollbarSystem => Pick("System", "跟随系统");
    public static string SettingsScrollbarNever => Pick("Hidden", "隐藏");

    public static string SettingsShaders => Pick("Shaders", "着色器");
    public static string SettingsCustomShader => Pick("Custom shader", "自定义着色器");
    public static string SettingsAddShader => Pick("Add shader", "添加着色器");
    public static string SettingsShaderAnimation => Pick("Shader animation", "着色器动画");

    public static string SettingsNotifyCommand => Pick("Notify", "命令通知");
    public static string SettingsNotifyAction => Pick("Notify on command finish action", "命令结束时通知动作");
    public static string SettingsNotifyOnFinish => Pick("Notify on command finish", "命令结束时通知");
    public static string SettingsNotifyOnFinishDescription => Pick(
        "Reads the OSC 133 D report from the shell integration. \"Unfocused\" only fires while the pane or the window is not focused.",
        "依赖 shell 集成上报的 OSC 133 D。选择“未聚焦时”只在窗格或窗口未聚焦时通知。");
    public static string SettingsNotifyNever => Pick("Never", "从不");
    public static string SettingsNotifyUnfocused => Pick("Unfocused", "未聚焦时");
    public static string SettingsNotifyAlways => Pick("Always", "总是");
    public static string SettingsNotifyBell => Pick("Bell", "响铃");
    public static string SettingsNotifyToast => Pick("System", "系统通知");
    public static string SettingsNotifyAfter => Pick("Notify on command finish after", "命令运行多长时间后才通知");
    public static string SettingsNotifyProgram => Pick("Program status (OSC 7501)", "程序状态（OSC 7501）");
    public static string SettingsNotifyProgramBlock => Pick("Blocked / needs input", "等待操作");
    public static string SettingsNotifyProgramDone => Pick("Done", "已完成");
    public static string SettingsNotifyProgramFail => Pick("Failed", "失败");
    public static string SettingsDesktopNotifications => Pick("Desktop notifications", "桌面通知");
    public static string SettingsDesktopNotificationsAllow => Pick(
        "Allow programs to send notifications", "允许程序发送通知");
    public static string SettingsDesktopNotificationsDescription => Pick(
        "Allow programs to raise a notification with OSC 9 or OSC 777.",
        "允许程序通过 OSC 9 / OSC 777 发起通知。");
    public static string SettingsBell => Pick("Bell features", "提示音");
    public static string SettingsBellSystem => Pick("System", "系统提示音");
    public static string SettingsBellAudio => Pick("Custom audio file", "自定义音频");
    public static string SettingsBellAttention => Pick("Flash the taskbar", "任务栏闪烁");
    public static string SettingsBellTitle => Pick("Mark the title", "标题标记");
    public static string SettingsBellBorder => Pick("Highlight the pane border", "高亮窗格边框");
    public static string SettingsBellAudioGroup => Pick("Bell audio", "响铃音频");
    public static string SettingsBellAudioPath => Pick("Audio file", "音频文件");
    public static string SettingsBellVolume => Pick("Volume", "音量");

    public static string SettingsKeysUnbound => Pick("None", "未绑定");
    public static string SettingsKeysPress => Pick("Press keys…", "请按快捷键…");
    public static string SettingsKeysInUseTitle => Pick("Shortcut already in use", "快捷键已被占用");
    public static string SettingsKeysInUseBody(string chord, string label) => Pick(
        $"\"{chord}\" is already bound to \"{label}\". Overwrite it?",
        $"「{chord}」已绑定到「{label}」，要覆盖吗？");
    public static string SettingsKeysOverwrite => Pick("Overwrite", "覆盖");
    public static string SettingsKeysHint => Pick(
        "Click a shortcut to replace it, or + to add another. Esc cancels, Delete clears the clicked one.",
        "点击快捷键可修改，点击 + 可添加；Esc 取消，Delete 清除所点的绑定。");
    public static string SettingsKeysSearch => Pick("Search key bindings", "搜索快捷键");
    public static string SettingsKeysNoMatch => Pick("No shortcuts match", "没有匹配的快捷键");
    public static string SettingsKeysGroupTabs => Pick("Tabs", "标签页");
    public static string SettingsKeysGroupPanes => Pick("Panes", "窗格");
    public static string SettingsKeysGroupTerminal => Pick("Terminal", "终端");
    public static string SettingsKeysGroupClipboard => Pick("Clipboard", "剪贴板");
    public static string SettingsKeysGroupSearch => Pick("Search", "搜索");
    public static string SettingsKeysGroupWindow => Pick("Window", "窗口");
    public static string SettingsKeysGroupApp => Pick("Application", "应用");
    public static string SettingsKeysGroupOther => Pick("Other", "其他");
    public static string SettingsOpenConfig => Pick("Open config file", "打开配置文件");
    public static string AboutRepository => Pick("Repository", "仓库地址");
    public static string AboutCopyRepository => Pick("Copy repository URL", "复制仓库地址");
    public static string AboutLicense => Pick("Open source license", "开源协议");
    public static string AboutVersion(string version) =>
        Pick($"Version {version}", $"版本 {version}");
    public static string AboutCopyright(int year) => Pick(
        $"\u00a9 {year} Gui. All rights reserved.", $"\u00a9 {year} Gui. 保留所有权利。");


    // ---- search ----
    public static string StartSearch => Pick("Start Search", "开始搜索");
    public static string SearchSelection => Pick("Search Selection", "搜索选中内容");
    public static string SearchPrevious => Pick("Previous Match", "上一个匹配");
    public static string SearchNext => Pick("Next Match", "下一个匹配");
    public static string SearchClose => Pick("Close Search", "关闭搜索");
    public static string EndSearch => Pick("End Search", "结束搜索");
    public static string NextSearchResult => Pick("Next Search Result", "下一个搜索结果");
    public static string PreviousSearchResult => Pick("Previous Search Result", "上一个搜索结果");

    // ---- screen & scroll ----
    public static string ClearScreen => Pick("Clear Screen", "清屏");
    public static string SelectAll => Pick("Select All", "全选");
    public static string ScrollToTop => Pick("Scroll to Top", "滚动到顶部");
    public static string ScrollToBottom => Pick("Scroll to Bottom", "滚动到底部");
    public static string ScrollToSelection => Pick("Scroll to Selection", "滚动到选中内容");
    public static string ScrollPageUp => Pick("Scroll Page Up", "向上翻页");
    public static string ScrollPageDown => Pick("Scroll Page Down", "向下翻页");
    public static string JumpToPreviousPrompt => Pick("Jump to Previous Prompt", "跳转到上一个提示符");
    public static string JumpToNextPrompt => Pick("Jump to Next Prompt", "跳转到下一个提示符");
    public static string AdjustSelectionLeft => Pick("Extend Selection Left", "向左扩展选中");
    public static string AdjustSelectionRight => Pick("Extend Selection Right", "向右扩展选中");
    public static string AdjustSelectionUp => Pick("Extend Selection Up", "向上扩展选中");
    public static string AdjustSelectionDown => Pick("Extend Selection Down", "向下扩展选中");
    public static string GoToTab(int slot) => Pick($"Go to Tab {slot}", $"切换到标签页 {slot}");

    // ---- export to a temporary file ----
    public static string WriteScreenFile(string action, string emit) =>
        WriteFileCommand(true, action, emit);

    public static string WriteSelectionFile(string action, string emit) =>
        WriteFileCommand(false, action, emit);

    private static string WriteFileCommand(bool screen, string action, string emit)
    {
        string what = screen ? Pick("Screen", "屏幕") : Pick("Selection", "选中内容");
        if (emit.Length > 0)
        {
            what += emit == "html"
                ? Pick(" as HTML", "（HTML）")
                : Pick(" as ANSI Sequences", "（ANSI 序列）");
        }

        string verb = action switch
        {
            "copy" => Pick("Copy Path", "复制路径"),
            "paste" => Pick("Paste Path", "粘贴路径"),
            _ => Pick("Open", "打开"),
        };
        return Pick("Copy ", "复制") + what + Pick(" to Temporary File and ", "到临时文件并") + verb;
    }

    // ---- window & tabs ----
    // A top rail moves tabs sideways; a left/right rail moves them vertically.
    public static string MoveTabLeft => Pick("Move Tab Left", "标签页左移");
    public static string MoveTabRight => Pick("Move Tab Right", "标签页右移");
    public static string MoveTabUp => Pick("Move Tab Up", "标签页上移");
    public static string MoveTabDown => Pick("Move Tab Down", "标签页下移");
    public static string ChangeTerminalTitle => Pick("Change Terminal Title\u2026", "修改终端标题\u2026");
    public static string ChangeTabTitle => Pick("Change Tab Title\u2026", "修改标签页标题\u2026");
    public static string ChangeWindowTitle => Pick("Change Window Title\u2026", "修改窗口标题\u2026");

    // ---- splits ----
    public static string FocusSplitPrevious => Pick("Focus Split: Previous", "聚焦分屏：上一个");
    public static string FocusSplitNext => Pick("Focus Split: Next", "聚焦分屏：下一个");
    public static string FocusSplitLeft => Pick("Focus Split: Left", "聚焦分屏：向左");
    public static string FocusSplitRight => Pick("Focus Split: Right", "聚焦分屏：向右");
    public static string FocusSplitUp => Pick("Focus Split: Up", "聚焦分屏：向上");
    public static string FocusSplitDown => Pick("Focus Split: Down", "聚焦分屏：向下");
    public static string ToggleReadOnly => Pick("Toggle Read-Only Mode", "切换只读模式");
    public static string ReadOnlyStatus => Pick("Read-Only", "只读");
    public static string EqualizeSplits => Pick("Equalize Splits", "均分分屏");
    public static string ResizeSplitLeft => Pick("Resize Split Left", "调整分屏：向左");
    public static string ResizeSplitRight => Pick("Resize Split Right", "调整分屏：向右");
    public static string ResizeSplitUp => Pick("Resize Split Up", "调整分屏：向上");
    public static string ResizeSplitDown => Pick("Resize Split Down", "调整分屏：向下");

    // ---- debug & config ----
    public static string ResetWindowSize => Pick("Reset Window Size", "重置窗口大小");
    public static string ShowOnScreenKeyboard => Pick("Show On-Screen Keyboard", "显示屏幕键盘");
    public static string OpenConfigOs => Pick("Open Config Using OS Editor", "用系统编辑器打开配置");
    public static string OpenConfigNewWindow =>
        Pick("Open Config in New Terminal Window", "在新终端窗口中打开配置");

    // ---- close ----
    public static string CloseWindowCommand => Pick("Close Window", "关闭窗口");
    public static string CloseAllWindows => Pick("Close All Windows", "关闭所有窗口");
    public static string Quit => Pick("Quit", "退出 Gui");

    // ---- window state ----
    public static string ToggleMaximize => Pick("Toggle Maximize", "切换最大化");
    public static string ToggleFullscreen => Pick("Toggle Fullscreen", "切换全屏");
    public static string ToggleFloatOnTop => Pick("Toggle Float on Top", "切换窗口置顶");
    public static string ToggleMouseReporting => Pick("Toggle Mouse Reporting", "切换鼠标上报");

    public static string Ok => Pick("OK", "确定");
    public static string PasteWarningTitle => Pick("Paste multiple lines?", "粘贴多行内容？");

    public static string PasteWarningBody => Pick(
        "The clipboard contains multiple lines or control characters. Pasted text can run commands in the terminal.",
        "剪贴板内容包含多行文本或控制字符，粘贴后可能直接在终端中执行命令。");

    public static string PasteAnyway => Pick("Paste anyway", "仍然粘贴");
    public static string Cancel => Pick("Cancel", "取消");

    public static string CloseWarningTitle => Pick("Close window?", "关闭窗口？");

    public static string CloseWarningBody => Pick(
        "A command is still running in this window. Closing it will stop the command.",
        "此窗口中仍有命令正在运行，关闭窗口会终止该命令。");

    public static string CloseTerminalWarningTitle => Pick("Close terminal?", "关闭终端？");

    public static string CloseTerminalWarningBody => Pick(
        "A command is still running in this terminal. Closing it will stop the command.",
        "此终端中仍有命令正在运行，关闭会终止该命令。");

    public static string CommandFinishedTitle => Pick("Command finished", "命令已完成");

    public static string ProgramBlockedTitle => Pick("Program needs input", "程序等待操作");
    public static string ProgramDoneTitle => Pick("Program finished", "程序已完成");
    public static string ProgramFailedTitle => Pick("Program failed", "程序失败");

    public static string ProgramStatusWorking => Pick("Working", "运行中");
    public static string ProgramStatusBlocked => Pick("Blocked", "等待操作");
    public static string ProgramStatusDone => Pick("Done", "已完成");
    public static string ProgramStatusFailed => Pick("Error", "失败");

    public static string CommandFinishedNotification(string title, int exitCode)
    {
        string name = string.IsNullOrEmpty(title) ? Pick("Terminal", "终端") : title;
        return IsChinese
            ? $"{name} 中的命令已完成（退出码 {exitCode}）"
            : $"Command finished in {name} (exit {exitCode})";
    }
    public static string ReloadConfig => Pick("Reload Configuration", "重新加载配置");
    public static string OpenConfig => Pick("Open Configuration File", "打开配置文件");
    public static string OpenDiagnosticsLog => Pick("Open Diagnostics Log", "打开调试日志");

    // ---- config problems ------------------------------------------------

    public static string ConfigProblemsTitle => Pick("Configuration problems", "配置有问题");

    public static string ConfigProblemsIntro => Pick(
        "These lines were not used:",
        "以下配置行没有被使用：");

    /// <summary>Where a problem sits: "line 12" / "第 12 行".</summary>
    public static string ConfigProblemLine(int line) =>
        IsChinese ? $"第 {line} 行" : $"line {line}";

    /// <summary>The tail of the list: "…and 3 more".</summary>
    public static string ConfigProblemMore(int count) =>
        IsChinese ? $"…还有 {count} 条" : $"…and {count} more";

    /// <summary>Dismisses the dialog: the problems stay in the file, the notice is just an FYI.</summary>
    public static string ConfigProblemIgnore => Pick("Ignore", "忽略");
    public static string CopyDiagnosticsLog => Pick("Copy Diagnostics Log", "复制调试日志");
    public static string EnableCrashDumps => Pick("Enable Crash Dumps", "启用崩溃转储");

    public static string ChooseTheme => Pick("Choose Theme\u2026", "选择主题\u2026");
    public static string WindowTheme => Pick("Window Theme", "窗口主题");
    public static string WindowThemeOption(string value) =>
        Pick($"Window Theme: {value}", $"窗口主题：{value}");
    public static string Theme => Pick("Theme", "主题");

    public static string TabBarTop => Pick("Tabs on Top", "标签栏在顶部");
    public static string TabBarLeft => Pick("Tabs on Left", "标签栏在左侧");
    public static string TabBarRight => Pick("Tabs on Right", "标签栏在右侧");

    public static string FollowSystem => Pick("System", "系统");
    public static string Light => Pick("Light", "浅色");
    public static string Dark => Pick("Dark", "深色");

    public static string NoMatchingCommands =>
        Pick("No matching commands. Try \u201cnew\u201d, \u201csplit\u201d or \u201cconfig\u201d.",
            "没有匹配的命令，试试\u201c新建\u201d\u201c分屏\u201d或\u201c配置文件\u201d。");

    public static string HintSelect => Pick("\u2191\u2193 select", "\u2191\u2193 选择");
    public static string HintRun => Pick("Enter run", "Enter 执行");
    public static string HintClose => Pick("Esc close", "Esc 关闭");
    public static string HintBack => Pick("Backspace back", "Backspace 返回");

    public static string TapOn =>
        Pick("Debug Tap: On (Records VT Bytes)", "调试 tap：开（记录 VT 收发字节）");

    public static string TapOff =>
        Pick("Debug Tap: Off (Records VT Bytes)", "调试 tap：关（记录 VT 收发字节）");

    // ---- window buttons ----------------------------------------------------

    public static string Minimize => Pick("Minimize", "最小化");
    public static string Maximize => Pick("Maximize", "最大化");
    public static string Restore => Pick("Restore", "还原");
    public static string CloseWindow => Pick("Close", "关闭");

    /// <summary>The palette row that switches the pane layout.</summary>
    public static string CompactOn => Pick("Compact Mode: On", "紧凑模式：开");
    public static string CompactOff => Pick("Compact Mode: Off", "紧凑模式：关");

    // ---- automation names -------------------------------------------------

    public static string CloseTab => Pick("Close Tab", "关闭标签页");

    public static string TabName(string title) => Pick("Tab: ", "标签页: ") + title;

    // ---- shared with the macOS front end ----------------------------------

    public static string RenameTabPrompt => Pick("Enter a new tab title (leave empty to reset)", "输入新标签页标题（留空恢复默认）");
    public static string UnzoomPane => Pick("Restore Split", "恢复分屏");
    public static string FocusNextPane => Pick("Focus Next Split", "下一个窗格");
    public static string FocusPrevPane => Pick("Focus Previous Split", "上一个窗格");
    public static string ThemePickerPlaceholder => Pick("Search themes (live preview on selection)…", "搜索主题（悬停或方向键可实时预览）…");
    public static string NoMatches => Pick("No matches", "没有匹配项");
    public static string ChangeTheme => Pick("Change Theme…", "切换主题…");
    public static string QuickTerminal => Pick("Toggle Quick Terminal", "快捷终端");
    public static string TabPositionTop => Pick("Tab Position: Top", "标签栏位置：顶部");
    public static string TabPositionLeft => Pick("Tab Position: Left", "标签栏位置：左侧");
    public static string TabPositionRight => Pick("Tab Position: Right", "标签栏位置：右侧");
    public static string ToggleCompact => Pick("Toggle Compact Density", "切换紧凑模式");
    public static string TogglePaneHeader => Pick("Toggle Pane Header", "切换窗格标题栏");
    public static string NavKeys => Pick("Keyboard", "快捷键");
    public static string ConfirmClose => Pick("Confirm before closing surface", "关闭窗格前确认");
    public static string ConfirmRunning => Pick("When a process is running", "有运行中进程时");
    public static string WindowAppearance => Pick("Window appearance", "窗口外观");
    public static string TabPosition => Pick("Tab position", "标签栏位置");
    public static string CompactDesc => Pick("Remove pane corners and gaps so terminals sit edge to edge", "移除窗格圆角与间隙，终端内容贴边显示");
    public static string BackgroundSection => Pick("Background & Opacity", "背景与透明度");
    public static string WindowOpacity => Pick("Window background opacity", "窗口不透明度");
    public static string TerminalOpacity => Pick("Terminal background opacity", "终端不透明度");
    public static string UnfocusedOpacity => Pick("Unfocused split opacity", "非焦点分屏不透明度");
    public static string FontSection => Pick("Typography", "字体与排版");
    public static string MinimumContrast => Pick("Minimum contrast", "最小对比度");
    public static string CursorStyle => Pick("Cursor style", "光标样式");
    public static string CursorBlink => Pick("Cursor blink", "光标闪烁");
    public static string BehaviorSection => Pick("Behavior & Clipboard", "行为与剪贴板");
    public static string CopyOnSelectPrimary => Pick("Selection clipboard", "选区剪贴板");
    public static string CopyOnSelectClipboard => Pick("System clipboard", "系统剪贴板");
    public static string CopyOnSelectBoth => Pick("Both", "两者");
    public static string TrimTrailingSpaces => Pick("Trim trailing spaces", "复制时移除行尾空格");
    public static string PasteProtection => Pick("Paste protection", "多行粘贴保护");
    public static string MouseReporting => Pick("Mouse reporting", "向终端程序上报鼠标事件");
    public static string SelectionClearOnTyping => Pick("Clear selection when typing", "键入时清除选区");
    public static string SelectionClearOnCopy => Pick("Clear selection after copy", "复制后清除选区");
    public static string RightClickContextMenu => Pick("Show menu", "显示菜单");
    public static string RightClickCopy => Pick("Copy selection", "复制选区");
    public static string InheritCwdTab => Pick("New tabs inherit working directory", "新标签继承当前目录");
    public static string InheritCwdSplit => Pick("New splits inherit working directory", "新分屏继承当前目录");
    public static string ShellIntegration => Pick("Shell integration", "Shell 集成");
    public static string ShellIntegrationAuto => Pick("Automatic", "自动检测");
    public static string ShellIntegrationNone => Pick("Disabled", "关闭");
    public static string QuickPosition => Pick("Position", "停靠位置");
    public static string QuickSize => Pick("Size", "尺寸");
    public static string QuickAutohide => Pick("Autohide on deactivate", "失去焦点时自动隐藏");
    public static string AddProfile => Pick("Add Profile", "添加配置");
    public static string WriteScreenFileCopy => Pick("Write Screen to File & Copy Path", "导出屏幕到文件并复制路径");
    public static string WriteScreenFilePaste => Pick("Write Screen to File & Paste Path", "导出屏幕到文件并粘贴路径");
    public static string WriteScreenFileOpen => Pick("Write Screen to File & Open", "导出屏幕到文件并打开");
    public static string RestoredBanner => Pick("── restored · session ended {0} ──", "── 已恢复 · 会话结束于 {0} ──");

    // ---- actions shared with the macOS front end --------------------------

    public static string AdjustSelectionPageUp => Pick("Extend Selection Page Up", "向上扩展一页选区");
    public static string AdjustSelectionPageDown => Pick("Extend Selection Page Down", "向下扩展一页选区");
    public static string AdjustSelectionHome => Pick("Extend Selection to Start", "扩展选区到开头");
    public static string AdjustSelectionEnd => Pick("Extend Selection to End", "扩展选区到末尾");
    public static string AdjustSelectionLineStart => Pick("Extend Selection to Line Start", "扩展选区到行首");
    public static string AdjustSelectionLineEnd => Pick("Extend Selection to Line End", "扩展选区到行尾");
    public static string ScrollDownHalfPage => Pick("Scroll Down Half Page", "向下滚动半页");
    public static string ScrollUpHalfPage => Pick("Scroll Up Half Page", "向上滚动半页");
    public static string ScrollDownOneLine => Pick("Scroll Down One Line", "向下滚动一行");
    public static string ScrollUpOneLine => Pick("Scroll Up One Line", "向上滚动一行");
    public static string ScrollToRow0 => Pick("Scroll to Row 0", "滚动到第一行");
    public static string SetFontSize14 => Pick("Set Font Size 14", "设置字号 14");
    public static string WriteScrollbackFileCopy => Pick("Write Scrollback to File & Copy Path", "将回滚缓冲写入文件并复制路径");
    public static string WriteScrollbackFilePaste => Pick("Write Scrollback to File & Paste Path", "将回滚缓冲写入文件并粘贴路径");
    public static string WriteScrollbackFileOpen => Pick("Write Scrollback to File & Open", "将回滚缓冲写入文件并打开");
    public static string WriteSelectionFileCopy => Pick("Write Selection to File & Copy Path", "将选区写入文件并复制路径");
    public static string WriteSelectionFilePaste => Pick("Write Selection to File & Paste Path", "将选区写入文件并粘贴路径");
    public static string WriteSelectionFileOpen => Pick("Write Selection to File & Open", "将选区写入文件并打开");
    public static string GotoWindowPrevious => Pick("Previous Window", "上一个窗口");
    public static string GotoWindowNext => Pick("Next Window", "下一个窗口");
    public static string ToggleWindowVisibility => Pick("Toggle Window Visibility", "显示/隐藏所有窗口");
}
