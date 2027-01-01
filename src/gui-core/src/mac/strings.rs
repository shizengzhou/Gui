//! User-facing UI strings for both front ends (`Gui.Core/Strings.cs`).
//! Keys are the Swift model names used by `gui_strings_get`.

use std::collections::HashMap;
use std::sync::LazyLock;

pub const LANG_EN: i32 = 0;
pub const LANG_ZH: i32 = 1;

static TABLE: LazyLock<HashMap<&'static str, (&'static str, &'static str)>> = LazyLock::new(|| {
    let mut map = HashMap::new();
    map.reserve(164);
    map.insert("newTab", ("New Tab", "新建标签页"));
    map.insert("closeTab", ("Close Tab", "关闭标签页"));
    map.insert("closeOtherTabs", ("Close Other Tabs", "关闭其他标签页"));
    map.insert(
        "closeTabsToRight",
        ("Close Tabs to the Right", "关闭右侧标签页"),
    );
    map.insert("renameTab", ("Rename Tab", "重命名标签页"));
    map.insert(
        "renameTabPrompt",
        (
            "Enter a new tab title (leave empty to reset)",
            "输入新标签页标题（留空恢复默认）",
        ),
    );
    map.insert("toggleSidebar", ("Toggle Sidebar", "显示/隐藏侧边栏"));
    map.insert("commandPalette", ("Command Palette", "命令面板"));
    map.insert("splitRight", ("Split Right", "向右拆分"));
    map.insert("splitDown", ("Split Down", "向下拆分"));
    map.insert("splitLeft", ("Split Left", "向左拆分"));
    map.insert("splitUp", ("Split Up", "向上拆分"));
    map.insert("closePane", ("Close Pane", "关闭窗格"));
    map.insert("zoomPane", ("Toggle Split Zoom", "切换分屏缩放"));
    map.insert("unzoomPane", ("Restore Split", "恢复分屏"));
    map.insert("equalizeSplits", ("Equalize Splits", "均分分屏"));
    map.insert("focusNextPane", ("Focus Next Split", "下一个窗格"));
    map.insert("focusPrevPane", ("Focus Previous Split", "上一个窗格"));
    map.insert("copy", ("Copy", "复制"));
    map.insert("paste", ("Paste", "粘贴"));
    map.insert("selectAll", ("Select All", "全选"));
    map.insert("find", ("Find", "查找"));
    map.insert("findPlaceholder", ("Search", "搜索"));
    map.insert("clearScrollback", ("Clear Screen", "清屏"));
    map.insert("increaseFontSize", ("Increase Font Size", "增大字号"));
    map.insert("decreaseFontSize", ("Decrease Font Size", "减小字号"));
    map.insert("resetFontSize", ("Reset Font Size", "恢复默认字号"));
    map.insert(
        "palettePlaceholder",
        (
            "Search commands, tabs or settings…",
            "搜索命令、标签页或设置…",
        ),
    );
    map.insert(
        "themePickerPlaceholder",
        (
            "Search themes (live preview on selection)…",
            "搜索主题（悬停或方向键可实时预览）…",
        ),
    );
    map.insert("noMatches", ("No matches", "没有匹配项"));
    map.insert("changeTheme", ("Change Theme…", "切换主题…"));
    map.insert("quickTerminal", ("Toggle Quick Terminal", "快捷终端"));
    map.insert("reloadConfig", ("Reload Configuration", "重新加载配置"));
    map.insert("openConfig", ("Open Configuration File", "打开配置文件"));
    map.insert("openSettings", ("Settings", "设置"));
    map.insert("tabPositionTop", ("Tab Position: Top", "标签栏位置：顶部"));
    map.insert(
        "tabPositionLeft",
        ("Tab Position: Left", "标签栏位置：左侧"),
    );
    map.insert(
        "tabPositionRight",
        ("Tab Position: Right", "标签栏位置：右侧"),
    );
    map.insert("toggleCompact", ("Toggle Compact Density", "切换紧凑模式"));
    map.insert("togglePaneHeader", ("Toggle Pane Header", "切换窗格标题栏"));
    map.insert("settingsTitle", ("Settings", "设置"));
    map.insert("settingsSearch", ("Search settings", "搜索设置"));
    map.insert("navGeneral", ("General", "通用"));
    map.insert("navAppearance", ("Appearance", "外观"));
    map.insert("navTerminal", ("Terminal", "终端"));
    map.insert("navProfiles", ("Profiles", "配置文件"));
    map.insert("navNotifications", ("Notifications", "通知"));
    map.insert("navKeys", ("Keyboard", "快捷键"));
    map.insert("navAbout", ("About", "关于"));
    map.insert("saveWindowState", ("Save window state", "保存窗口状态"));
    map.insert(
        "confirmClose",
        ("Confirm before closing surface", "关闭窗格前确认"),
    );
    map.insert(
        "confirmRunning",
        ("When a process is running", "有运行中进程时"),
    );
    map.insert("confirmAlways", ("Always", "总是"));
    map.insert("confirmNever", ("Never", "从不"));
    map.insert(
        "autoUpdate",
        ("Check for updates automatically", "自动检查更新"),
    );
    map.insert("languageLabel", ("Language", "语言"));
    map.insert("windowAppearance", ("Window appearance", "窗口外观"));
    map.insert("tabPosition", ("Tab position", "标签栏位置"));
    map.insert("paneHeader", ("Pane header", "窗格头部"));
    map.insert("compactMode", ("Compact mode", "紧凑模式"));
    map.insert(
        "compactDesc",
        (
            "Remove pane corners and gaps so terminals sit edge to edge",
            "移除窗格圆角与间隙，终端内容贴边显示",
        ),
    );
    map.insert("themesSection", ("Themes", "主题"));
    map.insert("lightTheme", ("Light theme", "浅色主题"));
    map.insert("darkTheme", ("Dark theme", "深色主题"));
    map.insert(
        "backgroundSection",
        ("Background & Opacity", "背景与透明度"),
    );
    map.insert(
        "windowOpacity",
        ("Window background opacity", "窗口不透明度"),
    );
    map.insert(
        "terminalOpacity",
        ("Terminal background opacity", "终端不透明度"),
    );
    map.insert(
        "unfocusedOpacity",
        ("Unfocused split opacity", "非焦点分屏不透明度"),
    );
    map.insert("backgroundImage", ("Background image", "背景图片"));
    map.insert("fontSection", ("Typography", "字体与排版"));
    map.insert("fontFamily", ("Font family", "字体族"));
    map.insert("fontSize", ("Font size", "字号"));
    map.insert("minimumContrast", ("Minimum contrast", "最小对比度"));
    map.insert("cursorSection", ("Cursor", "光标"));
    map.insert("cursorStyle", ("Cursor style", "光标样式"));
    map.insert("cursorBlink", ("Cursor blink", "光标闪烁"));
    map.insert("behaviorSection", ("Behavior & Clipboard", "行为与剪贴板"));
    map.insert("copyOnSelect", ("Copy on select", "选中即复制"));
    map.insert("copyOnSelectNone", ("None", "原始大小"));
    map.insert("copyOnSelectPrimary", ("Selection clipboard", "选区剪贴板"));
    map.insert("copyOnSelectClipboard", ("System clipboard", "系统剪贴板"));
    map.insert("copyOnSelectBoth", ("Both", "两者"));
    map.insert(
        "trimTrailingSpaces",
        ("Trim trailing spaces", "复制时移除行尾空格"),
    );
    map.insert("pasteProtection", ("Paste protection", "多行粘贴保护"));
    map.insert(
        "mouseReporting",
        ("Mouse reporting", "向终端程序上报鼠标事件"),
    );
    map.insert(
        "selectionClearOnTyping",
        ("Clear selection when typing", "键入时清除选区"),
    );
    map.insert(
        "selectionClearOnCopy",
        ("Clear selection after copy", "复制后清除选区"),
    );
    map.insert("rightClickAction", ("Right-click action", "右键菜单"));
    map.insert("rightClickContextMenu", ("Show menu", "显示菜单"));
    map.insert("rightClickCopy", ("Copy selection", "复制选区"));
    map.insert("rightClickPaste", ("Paste", "粘贴"));
    map.insert(
        "rightClickCopyOrPaste",
        ("Copy or paste", "有选中则复制，否则粘贴"),
    );
    map.insert("rightClickIgnore", ("Ignore", "忽略"));
    map.insert(
        "inheritCwdTab",
        ("New tabs inherit working directory", "新标签继承当前目录"),
    );
    map.insert(
        "inheritCwdSplit",
        ("New splits inherit working directory", "新分屏继承当前目录"),
    );
    map.insert("shellIntegration", ("Shell integration", "Shell 集成"));
    map.insert("shellIntegrationAuto", ("Automatic", "自动检测"));
    map.insert("shellIntegrationNone", ("Disabled", "关闭"));
    map.insert("quickTerminalSection", ("Quick Terminal", "快速终端"));
    map.insert("quickPosition", ("Position", "停靠位置"));
    map.insert("quickSize", ("Size", "尺寸"));
    map.insert(
        "quickAutohide",
        ("Autohide on deactivate", "失去焦点时自动隐藏"),
    );
    map.insert("cancel", ("Cancel", "取消"));
    map.insert("confirm", ("OK", "确定"));
    map.insert("addProfile", ("Add Profile", "添加配置"));
    map.insert("delete", ("Delete", "删除"));
    map.insert("lastTab", ("Go to Last Tab", "切回上次使用的标签页"));
    map.insert("moveTabLeft", ("Move Tab Left", "标签页左移"));
    map.insert("moveTabRight", ("Move Tab Right", "标签页右移"));
    map.insert(
        "moveTabToNewWindow",
        ("Move Tab to New Window", "将标签页移到新窗口"),
    );
    map.insert("focusSplitLeft", ("Focus Split: Left", "聚焦分屏：向左"));
    map.insert("focusSplitRight", ("Focus Split: Right", "聚焦分屏：向右"));
    map.insert("focusSplitUp", ("Focus Split: Up", "聚焦分屏：向上"));
    map.insert("focusSplitDown", ("Focus Split: Down", "聚焦分屏：向下"));
    map.insert("resizeSplitLeft", ("Resize Split Left", "调整分屏：向左"));
    map.insert("resizeSplitRight", ("Resize Split Right", "调整分屏：向右"));
    map.insert("resizeSplitUp", ("Resize Split Up", "调整分屏：向上"));
    map.insert("resizeSplitDown", ("Resize Split Down", "调整分屏：向下"));
    map.insert("toggleReadOnly", ("Toggle Read-Only Mode", "切换只读模式"));
    map.insert("readOnlyStatus", ("Read-Only", "只读"));
    map.insert("scrollToTop", ("Scroll to Top", "滚动到顶部"));
    map.insert("scrollToBottom", ("Scroll to Bottom", "滚动到底部"));
    map.insert(
        "scrollToSelection",
        ("Scroll to Selection", "滚动到选中内容"),
    );
    map.insert("scrollPageUp", ("Scroll Page Up", "向上翻页"));
    map.insert("scrollPageDown", ("Scroll Page Down", "向下翻页"));
    map.insert(
        "jumpToPreviousPrompt",
        ("Jump to Previous Prompt", "跳转到上一个提示符"),
    );
    map.insert(
        "jumpToNextPrompt",
        ("Jump to Next Prompt", "跳转到下一个提示符"),
    );
    map.insert(
        "adjustSelectionLeft",
        ("Extend Selection Left", "向左扩展选中"),
    );
    map.insert(
        "adjustSelectionRight",
        ("Extend Selection Right", "向右扩展选中"),
    );
    map.insert("adjustSelectionUp", ("Extend Selection Up", "向上扩展选中"));
    map.insert(
        "adjustSelectionDown",
        ("Extend Selection Down", "向下扩展选中"),
    );
    map.insert("resetTerminal", ("Reset Terminal", "重置终端"));
    map.insert(
        "copySelectionPlain",
        (
            "Copy Selection as Plain Text to Clipboard",
            "以纯文本复制选中内容",
        ),
    );
    map.insert(
        "copySelectionAnsi",
        (
            "Copy Selection as ANSI Sequences to Clipboard",
            "以 ANSI 序列复制选中内容",
        ),
    );
    map.insert(
        "copySelectionHtml",
        (
            "Copy Selection as HTML to Clipboard",
            "以 HTML 复制选中内容",
        ),
    );
    map.insert("copyUrl", ("Copy URL to Clipboard", "复制 URL 到剪贴板"));
    map.insert(
        "copyTitle",
        ("Copy Terminal Title to Clipboard", "复制终端标题到剪贴板"),
    );
    map.insert(
        "pasteFromSelection",
        ("Paste from Selection", "粘贴选中内容"),
    );
    map.insert(
        "writeScreenFileCopy",
        (
            "Write Screen to File & Copy Path",
            "导出屏幕到文件并复制路径",
        ),
    );
    map.insert(
        "writeScreenFilePaste",
        (
            "Write Screen to File & Paste Path",
            "导出屏幕到文件并粘贴路径",
        ),
    );
    map.insert(
        "writeScreenFileOpen",
        ("Write Screen to File & Open", "导出屏幕到文件并打开"),
    );
    map.insert("searchSelection", ("Search Selection", "搜索选中内容"));
    map.insert("endSearch", ("End Search", "结束搜索"));
    map.insert("nextSearchResult", ("Next Search Result", "下一个搜索结果"));
    map.insert(
        "previousSearchResult",
        ("Previous Search Result", "上一个搜索结果"),
    );
    map.insert("newWindow", ("New Window", "新建窗口"));
    map.insert("toggleMaximize", ("Toggle Maximize", "切换最大化"));
    map.insert("toggleFullscreen", ("Toggle Fullscreen", "切换全屏"));
    map.insert("toggleFloatOnTop", ("Toggle Float on Top", "切换窗口置顶"));
    map.insert("resetWindowSize", ("Reset Window Size", "重置窗口大小"));
    map.insert(
        "toggleMouseReporting",
        ("Toggle Mouse Reporting", "切换鼠标上报"),
    );
    map.insert(
        "changeTerminalTitle",
        ("Change Terminal Title…", "修改终端标题…"),
    );
    map.insert("changeTabTitle", ("Change Tab Title…", "修改标签页标题…"));
    map.insert(
        "changeWindowTitle",
        ("Change Window Title…", "修改窗口标题…"),
    );
    map.insert("closeWindow", ("Close", "关闭"));
    map.insert("closeAllWindows", ("Close All Windows", "关闭所有窗口"));
    map.insert("closeWarningTitle", ("Close window?", "关闭窗口？"));
    map.insert(
        "closeWarningBody",
        (
            "A command is still running in this window. Closing it will stop the command.",
            "此窗口中仍有命令正在运行，关闭窗口会终止该命令。",
        ),
    );
    map.insert("closeAction", ("Close", "关闭"));
    map.insert(
        "openConfigNewWindow",
        (
            "Open Config in New Terminal Window",
            "在新终端窗口中打开配置",
        ),
    );
    map.insert("quit", ("Quit", "退出 Gui"));
    map.insert(
        "abnormalExitText",
        (
            "Process exited abnormally: code {0} after {1}",
            "进程异常退出：退出码 {0}，运行 {1}",
        ),
    );
    map.insert(
        "restoredExitText",
        (
            "Restored command exited: code {0} after {1}",
            "恢复的命令已退出：退出码 {0}，运行 {1}",
        ),
    );
    map.insert(
        "restoredBanner",
        (
            "── restored · session ended {0} ──",
            "── 已恢复 · 会话结束于 {0} ──",
        ),
    );
    map
});

/// Returns the localized string for a Swift model key.
pub fn get(language: i32, key: &str) -> Option<&'static str> {
    let (en, zh) = TABLE.get(key)?;
    Some(if language == LANG_ZH { zh } else { en })
}

/// `Strings.GoToTab`: "Go to Tab N" / "切换到标签页 N".
pub fn go_to_tab(language: i32, slot: i32) -> String {
    if language == LANG_ZH {
        format!("切换到标签页 {slot}")
    } else {
        format!("Go to Tab {slot}")
    }
}

/// `Strings.WriteScreenFile` / `WriteSelectionFile` label builder.
pub fn write_file_command(language: i32, screen: bool, action: &str, emit: &str) -> String {
    let zh = language == LANG_ZH;
    let what = if screen {
        if zh {
            "屏幕"
        } else {
            "Screen"
        }
    } else if zh {
        "选中内容"
    } else {
        "Selection"
    };
    let mut what = what.to_string();
    if !emit.is_empty() {
        what.push_str(if emit == "html" {
            if zh {
                "（HTML）"
            } else {
                " as HTML"
            }
        } else if zh {
            "（ANSI 序列）"
        } else {
            " as ANSI Sequences"
        });
    }
    let verb = match action {
        "copy" => {
            if zh {
                "复制路径"
            } else {
                "Copy Path"
            }
        }
        "paste" => {
            if zh {
                "粘贴路径"
            } else {
                "Paste Path"
            }
        }
        _ => {
            if zh {
                "打开"
            } else {
                "Open"
            }
        }
    };
    if zh {
        format!("复制{what}到临时文件并{verb}")
    } else {
        format!("Copy {what} to Temporary File and {verb}")
    }
}

/// `Strings.TabName`.
pub fn tab_name(language: i32, title: &str) -> String {
    let prefix = if language == LANG_ZH {
        "标签页: "
    } else {
        "Tab: "
    };
    format!("{prefix}{title}")
}
