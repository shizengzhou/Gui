import Foundation

public struct Strings: Sendable {
    public let zh: Bool

    public init(language: GuiLanguage) {
        self.zh = language.isChinese
    }

    // Chrome & Tabs
    public var newTab: String { zh ? "新建标签页" : "New Tab" }
    public var closeTab: String { zh ? "关闭标签页" : "Close Tab" }
    public var closeOtherTabs: String { zh ? "关闭其他标签页" : "Close Other Tabs" }
    public var closeTabsToRight: String { zh ? "关闭右侧标签页" : "Close Tabs to the Right" }
    public var renameTab: String { zh ? "重命名标签页" : "Rename Tab" }
    public var renameTabPrompt: String { zh ? "输入新标签页标题（留空恢复默认）" : "Enter a new tab title (leave empty to reset)" }
    public var toggleSidebar: String { zh ? "切换侧边栏" : "Toggle Sidebar" }
    public var commandPalette: String { zh ? "命令面板" : "Command Palette" }

    // Panes
    public var splitRight: String { zh ? "向右分屏" : "Split Right" }
    public var splitDown: String { zh ? "向下分屏" : "Split Down" }
    public var splitLeft: String { zh ? "向左分屏" : "Split Left" }
    public var splitUp: String { zh ? "向上分屏" : "Split Up" }
    public var closePane: String { zh ? "关闭窗格" : "Close Pane" }
    public var zoomPane: String { zh ? "缩放窗格" : "Toggle Split Zoom" }
    public var unzoomPane: String { zh ? "恢复分屏" : "Restore Split" }
    public var equalizeSplits: String { zh ? "均分窗格" : "Equalize Splits" }
    public var focusNextPane: String { zh ? "下一个窗格" : "Focus Next Split" }
    public var focusPrevPane: String { zh ? "上一个窗格" : "Focus Previous Split" }

    // Terminal actions
    public var copy: String { zh ? "复制" : "Copy" }
    public var paste: String { zh ? "粘贴" : "Paste" }
    public var selectAll: String { zh ? "全选" : "Select All" }
    public var find: String { zh ? "查找" : "Find" }
    public var findPlaceholder: String { zh ? "在终端中查找…" : "Find in terminal…" }
    public var clearScrollback: String { zh ? "清除屏幕与回滚" : "Clear Screen" }
    public var increaseFontSize: String { zh ? "增大字号" : "Increase Font Size" }
    public var decreaseFontSize: String { zh ? "减小字号" : "Decrease Font Size" }
    public var resetFontSize: String { zh ? "重置字号" : "Reset Font Size" }

    // Palette
    public var palettePlaceholder: String { zh ? "输入命令名称…" : "Type a command…" }
    public var themePickerPlaceholder: String { zh ? "搜索主题（悬停或方向键可实时预览）…" : "Search themes (live preview on selection)…" }
    public var noMatches: String { zh ? "没有匹配项" : "No matches" }
    public var changeTheme: String { zh ? "切换主题…" : "Change Theme…" }
    public var quickTerminal: String { zh ? "快捷终端" : "Toggle Quick Terminal" }
    public var reloadConfig: String { zh ? "重新加载配置" : "Reload Configuration" }
    public var openConfig: String { zh ? "打开配置文件" : "Open Config File" }
    public var openSettings: String { zh ? "设置" : "Settings" }
    public var tabPositionTop: String { zh ? "标签栏位置：顶部" : "Tab Position: Top" }
    public var tabPositionLeft: String { zh ? "标签栏位置：左侧" : "Tab Position: Left" }
    public var tabPositionRight: String { zh ? "标签栏位置：右侧" : "Tab Position: Right" }
    public var toggleCompact: String { zh ? "切换紧凑模式" : "Toggle Compact Density" }
    public var togglePaneHeader: String { zh ? "切换窗格标题栏" : "Toggle Pane Header" }

    // Settings Nav
    public var settingsTitle: String { zh ? "设置" : "Settings" }
    public var settingsSearch: String { zh ? "搜索设置…" : "Search settings…" }
    public var navGeneral: String { zh ? "通用" : "General" }
    public var navAppearance: String { zh ? "外观" : "Appearance" }
    public var navTerminal: String { zh ? "终端" : "Terminal" }
    public var navProfiles: String { zh ? "配置文件" : "Profiles" }
    public var navNotifications: String { zh ? "通知" : "Notifications" }
    public var navKeys: String { zh ? "快捷键" : "Keyboard" }
    public var navAbout: String { zh ? "关于" : "About" }

    // Settings labels
    public var saveWindowState: String { zh ? "记住窗口状态" : "Save window state" }
    public var confirmClose: String { zh ? "关闭窗格前确认" : "Confirm before closing surface" }
    public var confirmRunning: String { zh ? "有运行中进程时" : "When a process is running" }
    public var confirmAlways: String { zh ? "总是确认" : "Always" }
    public var confirmNever: String { zh ? "从不确认" : "Never" }
    public var autoUpdate: String { zh ? "自动检查更新" : "Check for updates automatically" }

    public var languageLabel: String { zh ? "语言" : "Language" }
    public var windowAppearance: String { zh ? "窗口外观" : "Window appearance" }
    public var tabPosition: String { zh ? "标签栏位置" : "Tab position" }
    public var paneHeader: String { zh ? "窗格标题栏" : "Pane header" }
    public var compactMode: String { zh ? "紧凑模式" : "Compact mode" }
    public var compactDesc: String { zh ? "移除窗格圆角与间隙，终端内容贴边显示" : "Remove pane corners and gaps so terminals sit edge to edge" }
    public var themesSection: String { zh ? "主题" : "Themes" }
    public var lightTheme: String { zh ? "浅色主题" : "Light theme" }
    public var darkTheme: String { zh ? "深色主题" : "Dark theme" }
    public var backgroundSection: String { zh ? "背景与透明度" : "Background & Opacity" }
    public var windowOpacity: String { zh ? "窗口不透明度" : "Window background opacity" }
    public var terminalOpacity: String { zh ? "终端不透明度" : "Terminal background opacity" }
    public var unfocusedOpacity: String { zh ? "非焦点分屏不透明度" : "Unfocused split opacity" }
    public var backgroundImage: String { zh ? "背景图片" : "Background image" }

    public var fontSection: String { zh ? "字体与排版" : "Typography" }
    public var fontFamily: String { zh ? "字体" : "Font family" }
    public var fontSize: String { zh ? "字号" : "Font size" }
    public var minimumContrast: String { zh ? "最小对比度" : "Minimum contrast" }
    public var cursorSection: String { zh ? "光标" : "Cursor" }
    public var cursorStyle: String { zh ? "光标样式" : "Cursor style" }
    public var cursorBlink: String { zh ? "光标闪烁" : "Cursor blink" }
    public var behaviorSection: String { zh ? "行为与剪贴板" : "Behavior & Clipboard" }
    public var copyOnSelect: String { zh ? "选中即复制" : "Copy on select" }
    public var copyOnSelectNone: String { zh ? "不复制" : "None" }
    public var copyOnSelectPrimary: String { zh ? "选区剪贴板" : "Selection clipboard" }
    public var copyOnSelectClipboard: String { zh ? "系统剪贴板" : "System clipboard" }
    public var copyOnSelectBoth: String { zh ? "两者" : "Both" }
    public var trimTrailingSpaces: String { zh ? "复制时移除行尾空格" : "Trim trailing spaces" }
    public var pasteProtection: String { zh ? "多行粘贴保护" : "Paste protection" }
    public var mouseReporting: String { zh ? "向终端程序上报鼠标事件" : "Mouse reporting" }
    public var selectionClearOnTyping: String { zh ? "键入时清除选区" : "Clear selection when typing" }
    public var selectionClearOnCopy: String { zh ? "复制后清除选区" : "Clear selection after copy" }
    public var rightClickAction: String { zh ? "右键点击" : "Right-click action" }
    public var rightClickContextMenu: String { zh ? "显示菜单" : "Show menu" }
    public var rightClickCopy: String { zh ? "复制选区" : "Copy selection" }
    public var rightClickPaste: String { zh ? "粘贴" : "Paste" }
    public var rightClickCopyOrPaste: String { zh ? "有选区复制，否则粘贴" : "Copy or paste" }
    public var rightClickIgnore: String { zh ? "忽略" : "Ignore" }
    public var inheritCwdTab: String { zh ? "新标签继承当前目录" : "New tabs inherit working directory" }
    public var inheritCwdSplit: String { zh ? "新分屏继承当前目录" : "New splits inherit working directory" }
    public var shellIntegration: String { zh ? "Shell 集成" : "Shell integration" }
    public var shellIntegrationAuto: String { zh ? "自动检测" : "Automatic" }
    public var shellIntegrationNone: String { zh ? "关闭" : "Disabled" }
    public var quickTerminalSection: String { zh ? "快捷终端" : "Quick Terminal" }
    public var quickPosition: String { zh ? "停靠位置" : "Position" }
    public var quickSize: String { zh ? "尺寸" : "Size" }
    public var quickAutohide: String { zh ? "失去焦点时自动隐藏" : "Autohide on deactivate" }

    public var cancel: String { zh ? "取消" : "Cancel" }
    public var confirm: String { zh ? "确定" : "OK" }
    public var addProfile: String { zh ? "添加配置" : "Add Profile" }
    public var delete: String { zh ? "删除" : "Delete" }

    // Action catalog
    public var lastTab: String { zh ? "最后一个标签页" : "Last Tab" }
    public var moveTabLeft: String { zh ? "标签页左移" : "Move Tab Left" }
    public var moveTabRight: String { zh ? "标签页右移" : "Move Tab Right" }
    public var moveTabToNewWindow: String { zh ? "标签页移到新窗口" : "Move Tab to New Window" }
    public func goToTab(_ slot: Int) -> String { zh ? "跳转到标签页 \(slot)" : "Go to Tab \(slot)" }

    public var focusSplitLeft: String { zh ? "聚焦左侧分屏" : "Focus Split Left" }
    public var focusSplitRight: String { zh ? "聚焦右侧分屏" : "Focus Split Right" }
    public var focusSplitUp: String { zh ? "聚焦上方分屏" : "Focus Split Up" }
    public var focusSplitDown: String { zh ? "聚焦下方分屏" : "Focus Split Down" }
    public var resizeSplitLeft: String { zh ? "向左调整分屏" : "Resize Split Left" }
    public var resizeSplitRight: String { zh ? "向右调整分屏" : "Resize Split Right" }
    public var resizeSplitUp: String { zh ? "向上调整分屏" : "Resize Split Up" }
    public var resizeSplitDown: String { zh ? "向下调整分屏" : "Resize Split Down" }
    public var toggleReadOnly: String { zh ? "切换只读模式" : "Toggle Read Only" }
    public var readOnlyStatus: String { zh ? "只读" : "Read Only" }

    public var scrollToTop: String { zh ? "滚动到顶部" : "Scroll to Top" }
    public var scrollToBottom: String { zh ? "滚动到底部" : "Scroll to Bottom" }
    public var scrollToSelection: String { zh ? "滚动到选区" : "Scroll to Selection" }
    public var scrollPageUp: String { zh ? "向上翻页" : "Scroll Page Up" }
    public var scrollPageDown: String { zh ? "向下翻页" : "Scroll Page Down" }
    public var jumpToPreviousPrompt: String { zh ? "跳到上一个提示符" : "Jump to Previous Prompt" }
    public var jumpToNextPrompt: String { zh ? "跳到下一个提示符" : "Jump to Next Prompt" }
    public var adjustSelectionLeft: String { zh ? "向左扩展选区" : "Extend Selection Left" }
    public var adjustSelectionRight: String { zh ? "向右扩展选区" : "Extend Selection Right" }
    public var adjustSelectionUp: String { zh ? "向上扩展选区" : "Extend Selection Up" }
    public var adjustSelectionDown: String { zh ? "向下扩展选区" : "Extend Selection Down" }
    public var resetTerminal: String { zh ? "重置终端" : "Reset Terminal" }

    public var copySelectionPlain: String { zh ? "复制选区（纯文本）" : "Copy Selection (Plain)" }
    public var copySelectionAnsi: String { zh ? "复制选区（ANSI）" : "Copy Selection (ANSI)" }
    public var copySelectionHtml: String { zh ? "复制选区（HTML）" : "Copy Selection (HTML)" }
    public var copyUrl: String { zh ? "复制链接" : "Copy URL" }
    public var copyTitle: String { zh ? "复制标题" : "Copy Title" }
    public var pasteFromSelection: String { zh ? "从选区粘贴" : "Paste from Selection" }
    public var writeScreenFileCopy: String { zh ? "导出屏幕到文件并复制路径" : "Write Screen to File & Copy Path" }
    public var writeScreenFilePaste: String { zh ? "导出屏幕到文件并粘贴路径" : "Write Screen to File & Paste Path" }
    public var writeScreenFileOpen: String { zh ? "导出屏幕到文件并打开" : "Write Screen to File & Open" }

    public var searchSelection: String { zh ? "搜索选区" : "Search Selection" }
    public var endSearch: String { zh ? "结束搜索" : "End Search" }
    public var nextSearchResult: String { zh ? "下一个匹配项" : "Next Search Result" }
    public var previousSearchResult: String { zh ? "上一个匹配项" : "Previous Search Result" }

    public var newWindow: String { zh ? "新建窗口" : "New Window" }
    public var toggleMaximize: String { zh ? "最大化 / 还原" : "Toggle Maximize" }
    public var toggleFullscreen: String { zh ? "切换全屏" : "Toggle Fullscreen" }
    public var toggleFloatOnTop: String { zh ? "窗口置顶" : "Toggle Window Float on Top" }
    public var resetWindowSize: String { zh ? "重置窗口大小" : "Reset Window Size" }
    public var toggleMouseReporting: String { zh ? "切换鼠标上报" : "Toggle Mouse Reporting" }
    public var changeTerminalTitle: String { zh ? "修改终端标题…" : "Change Terminal Title…" }
    public var changeTabTitle: String { zh ? "修改标签页标题…" : "Change Tab Title…" }
    public var changeWindowTitle: String { zh ? "修改窗口标题…" : "Change Window Title…" }
    public var closeWindow: String { zh ? "关闭窗口" : "Close Window" }
    public var closeAllWindows: String { zh ? "关闭所有窗口" : "Close All Windows" }
    public var closeWarningTitle: String { zh ? "关闭终端？" : "Close Terminal?" }
    public var closeWarningBody: String { zh ? "仍有命令在运行，关闭会终止它。" : "A command is still running. Closing this terminal will terminate it." }
    public var closeAction: String { zh ? "关闭" : "Close" }
    public func abnormalExitText(code: Int32, runtime: String) -> String {
        zh ? "进程异常退出：退出码 \(code)，运行 \(runtime)" : "Process exited abnormally: code \(code) after \(runtime)"
    }
    public func restoredExitText(code: Int32, runtime: String) -> String {
        zh ? "恢复的命令已退出：退出码 \(code)，运行 \(runtime)" : "Restored command exited: code \(code) after \(runtime)"
    }
    public func restoredBanner(when time: String) -> String {
        zh ? "── 已恢复 · 会话结束于 \(time) ──" : "── restored · session ended \(time) ──"
    }
    public var openConfigNewWindow: String { zh ? "在新窗口打开设置" : "Open Settings in New Window" }
    public var quit: String { zh ? "退出" : "Quit" }
}
