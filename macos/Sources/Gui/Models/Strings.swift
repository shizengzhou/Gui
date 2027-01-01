import Foundation

public struct Strings: Sendable {
    public let zh: Bool

    public init(language: GuiLanguage) {
        self.zh = language.isChinese
    }

    private func core(_ key: String) -> String {
        GuiCoreBridge.string(key, chinese: zh)
    }

    // Chrome & Tabs
    public var newTab: String { core("newTab") }
    public var closeTab: String { core("closeTab") }
    public var closeOtherTabs: String { core("closeOtherTabs") }
    public var closeTabsToRight: String { core("closeTabsToRight") }
    public var renameTab: String { core("renameTab") }
    public var renameTabPrompt: String { core("renameTabPrompt") }
    public var toggleSidebar: String { core("toggleSidebar") }
    public var commandPalette: String { core("commandPalette") }

    // Panes
    public var splitRight: String { core("splitRight") }
    public var splitDown: String { core("splitDown") }
    public var splitLeft: String { core("splitLeft") }
    public var splitUp: String { core("splitUp") }
    public var closePane: String { core("closePane") }
    public var zoomPane: String { core("zoomPane") }
    public var unzoomPane: String { core("unzoomPane") }
    public var equalizeSplits: String { core("equalizeSplits") }
    public var focusNextPane: String { core("focusNextPane") }
    public var focusPrevPane: String { core("focusPrevPane") }

    // Terminal actions
    public var copy: String { core("copy") }
    public var paste: String { core("paste") }
    public var selectAll: String { core("selectAll") }
    public var find: String { core("find") }
    public var findPlaceholder: String { core("findPlaceholder") }
    public var clearScrollback: String { core("clearScrollback") }
    public var increaseFontSize: String { core("increaseFontSize") }
    public var decreaseFontSize: String { core("decreaseFontSize") }
    public var resetFontSize: String { core("resetFontSize") }

    // Palette
    public var palettePlaceholder: String { core("palettePlaceholder") }
    public var themePickerPlaceholder: String { core("themePickerPlaceholder") }
    public var noMatches: String { core("noMatches") }
    public var changeTheme: String { core("changeTheme") }
    public var quickTerminal: String { core("quickTerminal") }
    public var reloadConfig: String { core("reloadConfig") }
    public var openConfig: String { core("openConfig") }
    public var openSettings: String { core("openSettings") }
    public var tabPositionTop: String { core("tabPositionTop") }
    public var tabPositionLeft: String { core("tabPositionLeft") }
    public var tabPositionRight: String { core("tabPositionRight") }
    public var toggleCompact: String { core("toggleCompact") }
    public var togglePaneHeader: String { core("togglePaneHeader") }

    // Settings Nav
    public var settingsTitle: String { core("settingsTitle") }
    public var settingsSearch: String { core("settingsSearch") }
    public var navGeneral: String { core("navGeneral") }
    public var navAppearance: String { core("navAppearance") }
    public var navTerminal: String { core("navTerminal") }
    public var navProfiles: String { core("navProfiles") }
    public var navNotifications: String { core("navNotifications") }
    public var navKeys: String { core("navKeys") }
    public var navAbout: String { core("navAbout") }

    // Settings labels
    public var saveWindowState: String { core("saveWindowState") }
    public var confirmClose: String { core("confirmClose") }
    public var confirmRunning: String { core("confirmRunning") }
    public var confirmAlways: String { core("confirmAlways") }
    public var confirmNever: String { core("confirmNever") }
    public var autoUpdate: String { core("autoUpdate") }

    public var languageLabel: String { core("languageLabel") }
    public var windowAppearance: String { core("windowAppearance") }
    public var tabPosition: String { core("tabPosition") }
    public var paneHeader: String { core("paneHeader") }
    public var compactMode: String { core("compactMode") }
    public var compactDesc: String { core("compactDesc") }
    public var themesSection: String { core("themesSection") }
    public var lightTheme: String { core("lightTheme") }
    public var darkTheme: String { core("darkTheme") }
    public var backgroundSection: String { core("backgroundSection") }
    public var windowOpacity: String { core("windowOpacity") }
    public var terminalOpacity: String { core("terminalOpacity") }
    public var unfocusedOpacity: String { core("unfocusedOpacity") }
    public var backgroundImage: String { core("backgroundImage") }

    public var fontSection: String { core("fontSection") }
    public var fontFamily: String { core("fontFamily") }
    public var fontSize: String { core("fontSize") }
    public var minimumContrast: String { core("minimumContrast") }
    public var cursorSection: String { core("cursorSection") }
    public var cursorStyle: String { core("cursorStyle") }
    public var cursorBlink: String { core("cursorBlink") }
    public var behaviorSection: String { core("behaviorSection") }
    public var copyOnSelect: String { core("copyOnSelect") }
    public var copyOnSelectNone: String { core("copyOnSelectNone") }
    public var copyOnSelectPrimary: String { core("copyOnSelectPrimary") }
    public var copyOnSelectClipboard: String { core("copyOnSelectClipboard") }
    public var copyOnSelectBoth: String { core("copyOnSelectBoth") }
    public var trimTrailingSpaces: String { core("trimTrailingSpaces") }
    public var pasteProtection: String { core("pasteProtection") }
    public var mouseReporting: String { core("mouseReporting") }
    public var selectionClearOnTyping: String { core("selectionClearOnTyping") }
    public var selectionClearOnCopy: String { core("selectionClearOnCopy") }
    public var rightClickAction: String { core("rightClickAction") }
    public var rightClickContextMenu: String { core("rightClickContextMenu") }
    public var rightClickCopy: String { core("rightClickCopy") }
    public var rightClickPaste: String { core("rightClickPaste") }
    public var rightClickCopyOrPaste: String { core("rightClickCopyOrPaste") }
    public var rightClickIgnore: String { core("rightClickIgnore") }
    public var inheritCwdTab: String { core("inheritCwdTab") }
    public var inheritCwdSplit: String { core("inheritCwdSplit") }
    public var shellIntegration: String { core("shellIntegration") }
    public var shellIntegrationAuto: String { core("shellIntegrationAuto") }
    public var shellIntegrationNone: String { core("shellIntegrationNone") }
    public var quickTerminalSection: String { core("quickTerminalSection") }
    public var quickPosition: String { core("quickPosition") }
    public var quickSize: String { core("quickSize") }
    public var quickAutohide: String { core("quickAutohide") }

    public var cancel: String { core("cancel") }
    public var confirm: String { core("confirm") }
    public var addProfile: String { core("addProfile") }
    public var delete: String { core("delete") }

    // Action catalog
    public var lastTab: String { core("lastTab") }
    public var moveTabLeft: String { core("moveTabLeft") }
    public var moveTabRight: String { core("moveTabRight") }
    public var moveTabToNewWindow: String { core("moveTabToNewWindow") }
    public func goToTab(_ slot: Int) -> String { GuiCoreBridge.goToTab(slot, chinese: zh) }

    public var focusSplitLeft: String { core("focusSplitLeft") }
    public var focusSplitRight: String { core("focusSplitRight") }
    public var focusSplitUp: String { core("focusSplitUp") }
    public var focusSplitDown: String { core("focusSplitDown") }
    public var resizeSplitLeft: String { core("resizeSplitLeft") }
    public var resizeSplitRight: String { core("resizeSplitRight") }
    public var resizeSplitUp: String { core("resizeSplitUp") }
    public var resizeSplitDown: String { core("resizeSplitDown") }
    public var toggleReadOnly: String { core("toggleReadOnly") }
    public var readOnlyStatus: String { core("readOnlyStatus") }

    public var scrollToTop: String { core("scrollToTop") }
    public var scrollToBottom: String { core("scrollToBottom") }
    public var scrollToSelection: String { core("scrollToSelection") }
    public var scrollPageUp: String { core("scrollPageUp") }
    public var scrollPageDown: String { core("scrollPageDown") }
    public var jumpToPreviousPrompt: String { core("jumpToPreviousPrompt") }
    public var jumpToNextPrompt: String { core("jumpToNextPrompt") }
    public var adjustSelectionLeft: String { core("adjustSelectionLeft") }
    public var adjustSelectionRight: String { core("adjustSelectionRight") }
    public var adjustSelectionUp: String { core("adjustSelectionUp") }
    public var adjustSelectionDown: String { core("adjustSelectionDown") }
    public var resetTerminal: String { core("resetTerminal") }

    public var copySelectionPlain: String { core("copySelectionPlain") }
    public var copySelectionAnsi: String { core("copySelectionAnsi") }
    public var copySelectionHtml: String { core("copySelectionHtml") }
    public var copyUrl: String { core("copyUrl") }
    public var copyTitle: String { core("copyTitle") }
    public var pasteFromSelection: String { core("pasteFromSelection") }
    public var writeScreenFileCopy: String { core("writeScreenFileCopy") }
    public var writeScreenFilePaste: String { core("writeScreenFilePaste") }
    public var writeScreenFileOpen: String { core("writeScreenFileOpen") }

    public var searchSelection: String { core("searchSelection") }
    public var endSearch: String { core("endSearch") }
    public var nextSearchResult: String { core("nextSearchResult") }
    public var previousSearchResult: String { core("previousSearchResult") }

    public var newWindow: String { core("newWindow") }
    public var toggleMaximize: String { core("toggleMaximize") }
    public var toggleFullscreen: String { core("toggleFullscreen") }
    public var toggleFloatOnTop: String { core("toggleFloatOnTop") }
    public var resetWindowSize: String { core("resetWindowSize") }
    public var toggleMouseReporting: String { core("toggleMouseReporting") }
    public var changeTerminalTitle: String { core("changeTerminalTitle") }
    public var changeTabTitle: String { core("changeTabTitle") }
    public var changeWindowTitle: String { core("changeWindowTitle") }
    public var closeWindow: String { core("closeWindow") }
    public var closeAllWindows: String { core("closeAllWindows") }
    public var closeWarningTitle: String { core("closeWarningTitle") }
    public var closeWarningBody: String { core("closeWarningBody") }
    public var closeAction: String { core("closeAction") }
    public func abnormalExitText(code: Int32, runtime: String) -> String {
        core("abnormalExitText")
            .replacingOccurrences(of: "{0}", with: "\(code)")
            .replacingOccurrences(of: "{1}", with: runtime)
    }
    public func restoredExitText(code: Int32, runtime: String) -> String {
        core("restoredExitText")
            .replacingOccurrences(of: "{0}", with: "\(code)")
            .replacingOccurrences(of: "{1}", with: runtime)
    }
    public func restoredBanner(when time: String) -> String {
        core("restoredBanner").replacingOccurrences(of: "{0}", with: time)
    }
    public var openConfigNewWindow: String { core("openConfigNewWindow") }
    public var quit: String { core("quit") }
}
