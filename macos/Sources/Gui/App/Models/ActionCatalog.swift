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

private struct CoreActionCatalogItem: Decodable {
    let id: String
    let en: String
    let zh: String
    let enVertical: String
    let zhVertical: String
    let group: String?
    let scope: Int
    let precondition: Int
    let inPalette: Bool
    let hint: String
    let verticalHint: String
}

public enum ActionCatalog {
    /// macOS shortcut hints shown before a user keybind overrides them; the catalog itself
    /// (ids, labels, groups, scopes and preconditions) comes from Gui.Core.
    private static let macShortcutHints: [String: String] = [
        "new_tab": "⌘T",
        "next_tab": "⌘⇧]",
        "previous_tab": "⌘⇧[",
        "close_tab:this": "⌘⇧W",
        "new_split:right": "⌘D",
        "new_split:down": "⌘⇧D",
        "goto_split:previous": "⌘[",
        "goto_split:next": "⌘]",
        "toggle_split_zoom": "⌘⇧↵",
        "equalize_splits": "⌘⌃=",
        "close_surface": "⌘W",
        "increase_font_size:1": "⌘+",
        "decrease_font_size:1": "⌘-",
        "reset_font_size": "⌘0",
        "select_all": "⌘A",
        "clear_screen": "⌘K",
        "copy_to_clipboard": "⌘C",
        "paste_from_clipboard": "⌘V",
        "start_search": "⌘F",
        "search_selection": "⌘E",
        "navigate_search:next": "⌘G",
        "navigate_search:previous": "⌘⇧G",
        "new_window": "⌘N",
        "toggle_quick_terminal": "⌘⇧Space",
        "toggle_command_palette": "⌘⇧P",
        "open_config": "⌘,",
        "reload_config": "⌘⇧,",
        "quit": "⌘Q",
    ]

    private static let cacheLock = NSLock()
    private static var cachedItems: [String: [CoreActionCatalogItem]] = [:]

    private static func coreItems(chinese: Bool) -> [CoreActionCatalogItem] {
        let key = chinese ? "zh" : "en"
        cacheLock.lock()
        if let cached = cachedItems[key] {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        let data = GuiCoreBridge.actionCatalogJSON(chinese: chinese)
        let decoded = (try? JSONDecoder().decode([CoreActionCatalogItem].self, from: data)) ?? []
        cacheLock.lock()
        cachedItems[key] = decoded
        cacheLock.unlock()
        return decoded
    }

    public static func all(strings s: Strings) -> [PaletteAction] {
        coreItems(chinese: s.zh).compactMap { item in
            // Windows-only action; macOS has no on-screen keyboard.
            if item.id == "show_on_screen_keyboard" { return nil }
            let group = item.group.flatMap(ActionGroup.init(rawValue:)) ?? .window
            return PaletteAction(
                id: item.id,
                title: s.zh ? item.zh : item.en,
                englishTitle: item.en,
                shortcut: macShortcutHints[item.id] ?? "",
                group: group,
                isSubmenu: item.id == "change_theme",
                inPalette: item.inPalette
            )
        }
    }
}
