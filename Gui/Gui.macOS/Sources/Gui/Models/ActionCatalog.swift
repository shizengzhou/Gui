import Foundation

public enum ActionGroup: String, CaseIterable, Sendable {
    case tabs
    case panes
    case terminal
    case clipboard
    case search
    case window
    case app

    public func title(strings s: Strings) -> String {
        switch self {
        case .tabs: return s.zh ? "标签页" : "Tabs"
        case .panes: return s.zh ? "分屏与窗格" : "Panes & Splits"
        case .terminal: return s.zh ? "终端" : "Terminal"
        case .clipboard: return s.zh ? "剪贴板" : "Clipboard"
        case .search: return s.zh ? "查找" : "Search"
        case .window: return s.zh ? "窗口与布局" : "Window & Layout"
        case .app: return s.zh ? "应用" : "App"
        }
    }
}

public struct PaletteAction: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let englishTitle: String
    public let shortcut: String
    public let group: ActionGroup
    public let isSubmenu: Bool
    public let inPalette: Bool

    public init(
        id: String,
        title: String,
        englishTitle: String,
        shortcut: String = "",
        group: ActionGroup,
        isSubmenu: Bool = false,
        inPalette: Bool = true
    ) {
        self.id = id
        self.title = title
        self.englishTitle = englishTitle
        self.shortcut = shortcut
        self.group = group
        self.isSubmenu = isSubmenu
        self.inPalette = inPalette
    }

    public func matches(query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return true }
        return fuzzyMatch(q, in: title.lowercased())
            || fuzzyMatch(q, in: englishTitle.lowercased())
            || id.lowercased().contains(q)
    }

    private func fuzzyMatch(_ query: String, in text: String) -> Bool {
        if text.contains(query) { return true }
        var idx = text.startIndex
        for ch in query {
            guard let found = text[idx...].firstIndex(of: ch) else { return false }
            idx = text.index(after: found)
        }
        return true
    }
}

public enum ActionCatalog {
    public static func all(strings s: Strings) -> [PaletteAction] {
        var actions: [PaletteAction] = []

        func add(
            _ id: String,
            _ title: String,
            _ englishTitle: String,
            shortcut: String = "",
            group: ActionGroup,
            isSubmenu: Bool = false,
            inPalette: Bool = true
        ) {
            actions.append(PaletteAction(
                id: id,
                title: title,
                englishTitle: englishTitle,
                shortcut: shortcut,
                group: group,
                isSubmenu: isSubmenu,
                inPalette: inPalette
            ))
        }

        func addLocalized(
            _ id: String,
            zh: String,
            en: String,
            shortcut: String = "",
            group: ActionGroup,
            isSubmenu: Bool = false,
            inPalette: Bool = true
        ) {
            add(id, s.zh ? zh : en, en, shortcut: shortcut, group: group, isSubmenu: isSubmenu, inPalette: inPalette)
        }

        // ---- tabs ----
        addLocalized("new_tab", zh: "新建标签页", en: "New Tab", shortcut: "⌘T", group: .tabs)
        addLocalized("next_tab", zh: "下一个标签页", en: "Next Tab", shortcut: "⌘⇧]", group: .tabs)
        addLocalized("previous_tab", zh: "上一个标签页", en: "Previous Tab", shortcut: "⌘⇧[", group: .tabs)
        add("last_tab", s.lastTab, "Last Tab", group: .tabs)
        add("move_tab:-1", s.moveTabLeft, "Move Tab Left", group: .tabs)
        add("move_tab:1", s.moveTabRight, "Move Tab Right", group: .tabs)
        add("move_tab_to_new_window", s.moveTabToNewWindow, "Move Tab to New Window", group: .tabs)
        for slot in 1...8 {
            add(
                "goto_tab:\(slot)",
                s.goToTab(slot),
                "Go to Tab \(slot)",
                group: .tabs,
                inPalette: false
            )
        }
        add("close_tab:this", s.closeTab, "Close Tab", shortcut: "⌘⇧W", group: .tabs)
        add("close_tab:other", s.closeOtherTabs, "Close Other Tabs", group: .tabs)
        add("close_tab:right", s.closeTabsToRight, "Close Tabs to the Right", group: .tabs)
        add("prompt_tab_title", s.renameTab, "Rename Tab", group: .tabs)

        // ---- panes ----
        add("new_split:right", s.splitRight, "Split Right", shortcut: "⌘D", group: .panes)
        add("new_split:down", s.splitDown, "Split Down", shortcut: "⌘⇧D", group: .panes)
        add("new_split:left", s.splitLeft, "Split Left", group: .panes)
        add("new_split:up", s.splitUp, "Split Up", group: .panes)
        add("goto_split:previous", s.focusPrevPane, "Focus Previous Split", shortcut: "⌘[", group: .panes)
        add("goto_split:next", s.focusNextPane, "Focus Next Split", shortcut: "⌘]", group: .panes)
        add("goto_split:left", s.focusSplitLeft, "Focus Split Left", group: .panes)
        add("goto_split:right", s.focusSplitRight, "Focus Split Right", group: .panes)
        add("goto_split:up", s.focusSplitUp, "Focus Split Up", group: .panes)
        add("goto_split:down", s.focusSplitDown, "Focus Split Down", group: .panes)
        add("resize_split:left", s.resizeSplitLeft, "Resize Split Left", group: .panes)
        add("resize_split:right", s.resizeSplitRight, "Resize Split Right", group: .panes)
        add("resize_split:up", s.resizeSplitUp, "Resize Split Up", group: .panes)
        add("resize_split:down", s.resizeSplitDown, "Resize Split Down", group: .panes)
        add("toggle_split_zoom", s.zoomPane, "Toggle Split Zoom", shortcut: "⌘⇧↵", group: .panes)
        add("toggle_readonly", s.toggleReadOnly, "Toggle Read Only", group: .panes)
        add("equalize_splits", s.equalizeSplits, "Equalize Splits", shortcut: "⌘⌃=", group: .panes)
        add("close_surface", s.closePane, "Close Pane", shortcut: "⌘W", group: .panes)

        // ---- terminal ----
        add("increase_font_size:1", s.increaseFontSize, "Increase Font Size", shortcut: "⌘+", group: .terminal)
        add("decrease_font_size:1", s.decreaseFontSize, "Decrease Font Size", shortcut: "⌘-", group: .terminal)
        add("reset_font_size", s.resetFontSize, "Reset Font Size", shortcut: "⌘0", group: .terminal)
        add("scroll_to_top", s.scrollToTop, "Scroll to Top", group: .terminal)
        add("scroll_to_bottom", s.scrollToBottom, "Scroll to Bottom", group: .terminal)
        add("scroll_to_selection", s.scrollToSelection, "Scroll to Selection", group: .terminal)
        add("scroll_page_up", s.scrollPageUp, "Scroll Page Up", group: .terminal)
        add("scroll_page_down", s.scrollPageDown, "Scroll Page Down", group: .terminal)
        add("jump_to_prompt:-1", s.jumpToPreviousPrompt, "Jump to Previous Prompt", group: .terminal, inPalette: false)
        add("jump_to_prompt:1", s.jumpToNextPrompt, "Jump to Next Prompt", group: .terminal, inPalette: false)
        add("select_all", s.selectAll, "Select All", shortcut: "⌘A", group: .terminal)
        add("adjust_selection:left", s.adjustSelectionLeft, "Extend Selection Left", group: .terminal, inPalette: false)
        add("adjust_selection:right", s.adjustSelectionRight, "Extend Selection Right", group: .terminal, inPalette: false)
        add("adjust_selection:up", s.adjustSelectionUp, "Extend Selection Up", group: .terminal, inPalette: false)
        add("adjust_selection:down", s.adjustSelectionDown, "Extend Selection Down", group: .terminal, inPalette: false)
        addLocalized("adjust_selection:page_up", zh: "向上扩展一页选区", en: "Extend Selection Page Up", group: .terminal, inPalette: false)
        addLocalized("adjust_selection:page_down", zh: "向下扩展一页选区", en: "Extend Selection Page Down", group: .terminal, inPalette: false)
        addLocalized("adjust_selection:home", zh: "扩展选区到开头", en: "Extend Selection to Start", group: .terminal, inPalette: false)
        addLocalized("adjust_selection:end", zh: "扩展选区到末尾", en: "Extend Selection to End", group: .terminal, inPalette: false)
        addLocalized("adjust_selection:beginning_of_line", zh: "扩展选区到行首", en: "Extend Selection to Line Start", group: .terminal, inPalette: false)
        addLocalized("adjust_selection:end_of_line", zh: "扩展选区到行尾", en: "Extend Selection to Line End", group: .terminal, inPalette: false)
        addLocalized("scroll_page_fractional:0.5", zh: "向下滚动半页", en: "Scroll Down Half Page", group: .terminal, inPalette: false)
        addLocalized("scroll_page_fractional:-0.5", zh: "向上滚动半页", en: "Scroll Up Half Page", group: .terminal, inPalette: false)
        addLocalized("scroll_page_lines:1", zh: "向下滚动一行", en: "Scroll Down One Line", group: .terminal, inPalette: false)
        addLocalized("scroll_page_lines:-1", zh: "向上滚动一行", en: "Scroll Up One Line", group: .terminal, inPalette: false)
        addLocalized("scroll_to_row:0", zh: "滚动到第一行", en: "Scroll to Row 0", group: .terminal, inPalette: false)
        addLocalized("set_font_size:14", zh: "设置字号 14", en: "Set Font Size 14", group: .terminal, inPalette: false)
        add("clear_screen", s.clearScrollback, "Clear Screen", shortcut: "⌘K", group: .terminal)
        add("reset", s.resetTerminal, "Reset Terminal", group: .terminal)

        // ---- clipboard ----
        add("copy_to_clipboard", s.copy, "Copy", shortcut: "⌘C", group: .clipboard)
        add("copy_to_clipboard:plain", s.copySelectionPlain, "Copy Selection (Plain)", group: .clipboard)
        add("copy_to_clipboard:vt", s.copySelectionAnsi, "Copy Selection (ANSI)", group: .clipboard)
        add("copy_to_clipboard:html", s.copySelectionHtml, "Copy Selection (HTML)", group: .clipboard)
        add("copy_url_to_clipboard", s.copyUrl, "Copy URL", group: .clipboard)
        add("copy_title_to_clipboard", s.copyTitle, "Copy Title", group: .clipboard)
        add("paste_from_clipboard", s.paste, "Paste", shortcut: "⌘V", group: .clipboard)
        add("paste_from_selection", s.pasteFromSelection, "Paste from Selection", group: .clipboard)
        add("write_screen_file:copy", s.writeScreenFileCopy, "Write Screen to File & Copy Path", group: .clipboard)
        add("write_screen_file:paste", s.writeScreenFilePaste, "Write Screen to File & Paste Path", group: .clipboard)
        add("write_screen_file:open", s.writeScreenFileOpen, "Write Screen to File & Open", group: .clipboard)
        addLocalized("write_scrollback_file:copy", zh: "将回滚缓冲写入文件并复制路径", en: "Write Scrollback to File & Copy Path", group: .clipboard)
        addLocalized("write_scrollback_file:paste", zh: "将回滚缓冲写入文件并粘贴路径", en: "Write Scrollback to File & Paste Path", group: .clipboard)
        addLocalized("write_scrollback_file:open", zh: "将回滚缓冲写入文件并打开", en: "Write Scrollback to File & Open", group: .clipboard)
        addLocalized("write_selection_file:copy", zh: "将选区写入文件并复制路径", en: "Write Selection to File & Copy Path", group: .clipboard)
        addLocalized("write_selection_file:paste", zh: "将选区写入文件并粘贴路径", en: "Write Selection to File & Paste Path", group: .clipboard)
        addLocalized("write_selection_file:open", zh: "将选区写入文件并打开", en: "Write Selection to File & Open", group: .clipboard)

        // ---- search ----
        add("start_search", s.find, "Find", shortcut: "⌘F", group: .search)
        add("search_selection", s.searchSelection, "Search Selection", shortcut: "⌘E", group: .search)
        add("end_search", s.endSearch, "End Search", group: .search)
        add("navigate_search:next", s.nextSearchResult, "Next Search Result", shortcut: "⌘G", group: .search)
        add("navigate_search:previous", s.previousSearchResult, "Previous Search Result", shortcut: "⌘⇧G", group: .search)

        // ---- window ----
        add("new_window", s.newWindow, "New Window", shortcut: "⌘N", group: .window)
        add("toggle_sidebar", s.toggleSidebar, "Toggle Sidebar", group: .window)
        add("toggle_maximize", s.toggleMaximize, "Toggle Maximize", group: .window)
        add("toggle_fullscreen", s.toggleFullscreen, "Toggle Fullscreen", group: .window)
        add("toggle_window_float_on_top", s.toggleFloatOnTop, "Toggle Window Float on Top", group: .window)
        add("reset_window_size", s.resetWindowSize, "Reset Window Size", group: .window)
        add("toggle_mouse_reporting", s.toggleMouseReporting, "Toggle Mouse Reporting", group: .window)
        add("prompt_surface_title", s.changeTerminalTitle, "Change Terminal Title…", group: .window)
        add("prompt_window_title", s.changeWindowTitle, "Change Window Title…", group: .window)
        add("close_window", s.closeWindow, "Close Window", group: .window)
        add("close_all_windows", s.closeAllWindows, "Close All Windows", group: .window)
        add("change_theme", s.changeTheme, "Change Theme", group: .window, isSubmenu: true)
        add("toggle_compact", s.toggleCompact, "Toggle Compact Density", group: .window)
        add("toggle_pane_header", s.togglePaneHeader, "Toggle Pane Header", group: .window)
        add("toggle_quick_terminal", s.quickTerminal, "Toggle Quick Terminal", shortcut: "⌘⇧Space", group: .window)
        addLocalized("goto_window:previous", zh: "上一个窗口", en: "Previous Window", group: .window)
        addLocalized("goto_window:next", zh: "下一个窗口", en: "Next Window", group: .window)
        addLocalized("toggle_visibility", zh: "显示/隐藏所有窗口", en: "Toggle Window Visibility", group: .window)

        // ---- app ----
        add("toggle_command_palette", s.commandPalette, "Command Palette", shortcut: "⌘⇧P", group: .app, inPalette: false)
        add("open_config", s.openSettings, "Settings", shortcut: "⌘,", group: .app)
        add("open_config:new_window", s.openConfigNewWindow, "Open Settings in New Window", group: .app)
        add("open_config_file", s.openConfig, "Open Config File", group: .app)
        add("reload_config", s.reloadConfig, "Reload Configuration", shortcut: "⌘⇧,", group: .app)
        add("quit", s.quit, "Quit", shortcut: "⌘Q", group: .app)

        return actions
    }
}
