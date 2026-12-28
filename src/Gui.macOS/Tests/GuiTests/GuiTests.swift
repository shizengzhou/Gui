import AppKit
import Foundation
import ImageIO
import Metal
import XCTest
import GuiCoreFFI
@testable import Gui

final class GuiTests: XCTestCase {
    func testThemeTokensDesignDefaults() {
        let dark = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        XCTAssertEqual(dark.windowMica(), Rgba(255, 45, 50, 67))
        XCTAssertEqual(dark.contentBg(), Rgba(255, 37, 42, 56))
        XCTAssertEqual(dark.termSurfaceRgb(), Rgb(7, 9, 14))
        XCTAssertEqual(dark.accent(), Rgba(255, 96, 205, 255))

        let light = ThemeTokens(light: true, windowLight: true, terminal: .createDesign(light: true))
        XCTAssertEqual(light.windowMica(), Rgba(255, 241, 244, 250))
        XCTAssertEqual(light.contentBg(), Rgba(255, 245, 247, 252))
        XCTAssertEqual(light.termSurfaceRgb(), Rgb(255, 255, 255))
        XCTAssertEqual(light.accent(), Rgba(255, 0, 95, 184))
    }

    func testDesignPaletteComesFromCore() {
        let dark = TerminalTheme.default256Palette(light: false)
        XCTAssertEqual(dark[0], Rgb(29, 31, 33))
        XCTAssertEqual(dark[1], Rgb(204, 102, 102))
        XCTAssertEqual(dark[16], Rgb(0, 0, 0))
        XCTAssertEqual(dark[196], Rgb(255, 0, 0))

        let light = TerminalTheme.default256Palette(light: true)
        XCTAssertEqual(light[0], Rgb(36, 41, 47))
        XCTAssertEqual(light[15], Rgb(36, 41, 47))
        XCTAssertEqual(light[16], Rgb(36, 41, 47))
    }

    func testThemeTokensCustomDerivation() {
        let customText = """
        background = #1a1b26
        foreground = #c0caf5
        palette = 4=#7aa2f7
        palette = 12=#89b4fa
        """
        let theme = ThemeCatalog.parseThemeText(customText, name: "Tokyo Night")
        XCTAssertTrue(theme.custom)
        XCTAssertFalse(theme.isLight)
        XCTAssertEqual(theme.background, Rgb(0x1a, 0x1b, 0x26))

        let tokens = ThemeTokens(light: false, windowLight: false, terminal: theme)
        XCTAssertEqual(tokens.accentRgb(), Rgb(0x89, 0xb4, 0xfa))
        XCTAssertEqual(tokens.contentBg(), ThemeTokens.over(tokens.scrim(), tokens.windowMica()))
    }

    func testConfigParsingAndRoundTrip() throws {
        var config = GuiConfig()
        config.applyText("""
        # sample
        font-family = JetBrains Mono
        font-size = 14.5
        tab-position = left
        pane-header = hidden
        compact = true
        theme = light:Catppuccin Latte,dark:TokyoNight
        window-background-opacity = 0.85
        background-opacity = 0.9
        sidebar-width-left = 280
        """)

        XCTAssertEqual(config.fontFamily, "JetBrains Mono")
        XCTAssertEqual(config.fontSize, 14.5, accuracy: 0.5)
        XCTAssertEqual(config.tabPlacement, .left)
        XCTAssertEqual(config.paneHeader, .hidden)
        XCTAssertTrue(config.compact)
        XCTAssertEqual(config.themeLightName, "Catppuccin Latte")
        XCTAssertEqual(config.themeDarkName, "TokyoNight")
        XCTAssertEqual(config.windowBackgroundOpacity, 0.85, accuracy: 0.5)
        XCTAssertEqual(config.backgroundOpacity, 0.9, accuracy: 0.5)
        XCTAssertEqual(config.sidebarWidthLeft, 280, accuracy: 0.1)

        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("gui-mac-test-\(UUID().uuidString).conf")
        defer { try? FileManager.default.removeItem(at: tmp) }
        GuiConfig.saveValue("tab-position", "right", to: tmp)
        GuiConfig.saveValue("font-size", "15", to: tmp)
        GuiConfig.saveValue("tab-position", "left", to: tmp)

        let reloaded = GuiConfig.load(from: tmp)
        XCTAssertEqual(reloaded.tabPlacement, .left)
        XCTAssertEqual(reloaded.fontSize, 15.0, accuracy: 0.5)
    }

    func testSplitTreeOperations() {
        let a = UUID()
        let b = UUID()
        let c = UUID()

        let root = SplitNode(paneId: a)
        XCTAssertTrue(root.split(targetPaneId: a, newPaneId: b, direction: .right))
        XCTAssertEqual(root.allPaneIds(), [a, b])

        XCTAssertTrue(root.split(targetPaneId: b, newPaneId: c, direction: .down))
        XCTAssertEqual(root.allPaneIds(), [a, b, c])

        XCTAssertEqual(root.nearestPane(from: a, dx: 1, dy: 0), b)
        XCTAssertEqual(root.nearestPane(from: b, dx: 0, dy: 1), c)

        XCTAssertTrue(root.resizeDivider(for: a, dx: 1, dy: 0, step: 0.1))
        XCTAssertEqual(root.ratio, 0.6, accuracy: 0.001)

        root.equalize()
        XCTAssertEqual(root.ratio, 0.5, accuracy: 0.001)

        let afterClose = root.removing(paneId: b)
        XCTAssertEqual(afterClose?.allPaneIds(), [a, c])
    }

    func testProgramStatusPriorityAndClear() {
        let tracker = ProgramStatusTracker()
        XCTAssertNil(tracker.current)

        // Blocked without kind is not visible
        tracker.apply(ProgramStatusInfo(state: .blocked, kind: .none, id: "job", message: "waiting"))
        XCTAssertNil(tracker.current)

        tracker.apply(ProgramStatusInfo(state: .working, progress: 42, id: "build", app: "swift", message: "Compiling"))
        XCTAssertEqual(tracker.current?.state, .working)
        XCTAssertEqual(tracker.current?.summaryText, "Compiling 42%")

        tracker.apply(ProgramStatusInfo(state: .blocked, kind: .permission, id: "build.sign", message: "Approve signing"))
        XCTAssertEqual(tracker.current?.state, .blocked)
        XCTAssertEqual(tracker.current?.app, "swift")

        tracker.clear(id: "build")
        XCTAssertNil(tracker.current)
    }

    @MainActor
    func testGhosttySessionVTParsingAndCallbacks() {
        let session = GhosttySession(cols: 40, rows: 10, theme: .createDesign(light: false))
        var observedTitle = ""
        session.onTitleChanged = { observedTitle = $0 }

        session.feedVT("\u{1B}]0;Hello Gui\u{07}Hello, \u{1B}[1;32mSwiftUI\u{1B}[0m!")
        XCTAssertEqual(observedTitle, "Hello Gui")

        let frame = session.extractFrame()
        XCTAssertEqual(frame.cols, 40)
        XCTAssertEqual(frame.rows, 10)
        let row0 = frame.cellsByRow.first ?? []
        let lineText = row0.map(\.text).joined()
        XCTAssertTrue(lineText.contains("Hello, SwiftUI!"), "Unexpected row0 text: \(lineText)")
        XCTAssertTrue(row0.contains(where: { $0.text == "S" && $0.bold }))
    }

    @MainActor
    func testRealPosixPtyEndToEndOutput() async {
        let session = GhosttySession(cols: 60, rows: 12, theme: .createDesign(light: false))
        let exp = expectation(description: "Receive real PTY output")
        var matched = false

        session.onFrameDirty = {
            if matched { return }
            let frame = session.extractFrame()
            let allText = frame.cellsByRow.map { $0.map(\.text).joined() }.joined(separator: "\n")
            if allText.contains("MAC_PTY_VERIFIED") {
                matched = true
                exp.fulfill()
            }
        }

        session.startShell(command: "/bin/echo MAC_PTY_VERIFIED", workingDirectory: "/tmp")
        await fulfillment(of: [exp], timeout: 5.0)
        session.close()
        XCTAssertTrue(matched)
    }

    func testTopTabBarAlwaysVisibleByDefaultInRexLayout() {
        let visibility = GuiConfig().tabBarVisibility
        XCTAssertEqual(visibility, .always)
        XCTAssertTrue(visibility.isVisible(tabCount: 1, placement: .top))
        XCTAssertTrue(visibility.isVisible(tabCount: 2, placement: .top))
        XCTAssertTrue(visibility.isVisible(tabCount: 1, placement: .left))
        XCTAssertTrue(visibility.isVisible(tabCount: 1, placement: .right))
    }

    func testTabBarVisibilityHonorsExplicitAlwaysAndNever() {
        var config = GuiConfig()
        config.applyText("window-show-tab-bar = always")
        XCTAssertTrue(config.tabBarVisibility.isVisible(tabCount: 1, placement: .top))
        config.applyText("window-show-tab-bar = never")
        XCTAssertFalse(config.tabBarVisibility.isVisible(tabCount: 2, placement: .top))
        XCTAssertFalse(config.tabBarVisibility.isVisible(tabCount: 2, placement: .left))
        config.applyText("window-show-tab-bar = auto")
        XCTAssertFalse(config.tabBarVisibility.isVisible(tabCount: 1, placement: .top))
        XCTAssertTrue(config.tabBarVisibility.isVisible(tabCount: 2, placement: .top))
    }

    @MainActor
    func testNativeTabsChromeUsesTabbingIdentifierAndTransparentTitlebar() {
        _ = NSApplication.shared
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        let chrome = TerminalWindowChromeView()
        chrome.title = "zsh ~"
        window.contentView = chrome
        chrome.applyChrome()

        XCTAssertEqual(window.title, "zsh ~")
        XCTAssertEqual(window.tabbingIdentifier, TerminalWindowManager.tabbingIdentifier)
        XCTAssertTrue(window.titlebarAppearsTransparent)
        XCTAssertEqual(window.titleVisibility, .hidden)
        XCTAssertEqual(window.titlebarSeparatorStyle, .none)
        XCTAssertFalse(window.styleMask.contains(.fullSizeContentView))
    }

    @MainActor
    func testStoreDrivesNativeTabWindows() {
        final class FakeManager: WorkspaceWindowManaging {
            var opened: [(UUID, Int, Bool)] = []
            var activated: [UUID] = []
            var closed: [UUID] = []

            func openTabWindow(for tab: TabModel, atIndex index: Int, select: Bool) {
                opened.append((tab.id, index, select))
            }

            func activateTabWindow(_ id: UUID) {
                activated.append(id)
            }

            func closeTabWindow(_ id: UUID) {
                closed.append(id)
            }
        }

        let store = WorkspaceStore()
        let manager = FakeManager()
        store.windowManager = manager
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }

        let first = store.tabs[0]
        let second = store.newTab()
        XCTAssertEqual(store.tabs.count, 2)
        XCTAssertEqual(manager.opened.count, 1)
        XCTAssertEqual(manager.opened.first?.0, second.id)
        XCTAssertEqual(manager.opened.first?.1, 1)
        XCTAssertEqual(manager.opened.first?.2, true)
        XCTAssertEqual(store.activeTabId, second.id)

        store.selectTab(first.id)
        XCTAssertEqual(manager.activated.last, first.id)
        XCTAssertEqual(store.activeTabId, first.id)

        store.closeTab(first.id)
        XCTAssertEqual(manager.closed, [first.id])
        XCTAssertEqual(store.tabs.map(\.id), [second.id])
        XCTAssertEqual(store.activeTabId, second.id)
    }

    @MainActor
    func testNativeTabWindowsJoinOneTabGroup() throws {
        _ = NSApplication.shared
        let manager = TerminalWindowManager()
        manager.showInitialWindowIfNeeded()
        defer {
            manager.currentStore?.performAction("close_tab:this")
            manager.currentStore?.performAction("close_tab:this")
            for controller in manager.windowControllers {
                controller.window?.close()
            }
        }

        let store = try XCTUnwrap(manager.currentStore)
        XCTAssertEqual(store.tabs.count, 1)
        let firstWindow = try XCTUnwrap(manager.windowControllers.first?.window)
        XCTAssertTrue(firstWindow is TerminalTabWindow)
        XCTAssertEqual((firstWindow as? TerminalTabWindow)?.keepsTabBarVisible, true)
        XCTAssertNotNil(firstWindow.toolbar)
        XCTAssertEqual(firstWindow.toolbarStyle, .unifiedCompact)
        XCTAssertEqual(firstWindow.tabbingIdentifier, TerminalWindowManager.tabbingIdentifier)
        XCTAssertEqual(firstWindow.tabbingMode, .preferred)
        XCTAssertTrue(firstWindow.titlebarAppearsTransparent)
        XCTAssertEqual(firstWindow.titleVisibility, .hidden)

        manager.newTabAction(nil)
        XCTAssertEqual(store.tabs.count, 2)
        XCTAssertEqual(store.activeTabId, store.tabs[1].id)

        let windows = manager.windowControllers.compactMap(\.window)
        XCTAssertEqual(windows.count, 2)
        let group = try XCTUnwrap(firstWindow.tabGroup)
        XCTAssertEqual(group.windows.count, 2)
        XCTAssertEqual(group.identifier, TerminalWindowManager.tabbingIdentifier)
        XCTAssertTrue(group.selectedWindow === windows.first { $0 !== firstWindow })
    }

    @MainActor
    func testTabBarSitsOneInsetFromWindowTopAndPaneIsland() throws {
        _ = NSApplication.shared
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-tabbar-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = WorkspaceStore(
            config: GuiConfig(),
            restoreSessionState: false,
            stateFile: dir.appendingPathComponent("window-state.json"),
            sessionDirectory: dir.appendingPathComponent("sessions")
        )
        let tab = try XCTUnwrap(store.tabs.first)
        let manager = TerminalWindowManager()
        let controller = TerminalWindowController(store: store, tab: tab, manager: manager)
        defer {
            for pane in tab.panes.values { pane.close() }
            controller.window?.close()
        }
        controller.showWindow(nil)
        let window = try XCTUnwrap(controller.window as? TerminalTabWindow)

        func descendant(named name: String, in view: NSView) -> NSView? {
            if String(describing: type(of: view)) == name { return view }
            for sub in view.subviews {
                if let found = descendant(named: name, in: sub) { return found }
            }
            return nil
        }
        func ancestor(named name: String, of view: NSView) -> NSView? {
            var current = view.superview
            while let v = current {
                if String(describing: type(of: v)) == name { return v }
                current = v.superview
            }
            return nil
        }

        window.ensureTabBarVisible()
        let deadline = Date().addingTimeInterval(2.0)
        var tabBarView: NSView?
        while Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            guard let root = window.contentView?.superview,
                  let tabBar = descendant(named: "NSTabBar", in: root) else { continue }
            tabBarView = tabBar
            let clipView = ancestor(named: "NSTitlebarAccessoryClipView", of: tabBar)
                ?? ancestor(named: "NSTitlebarAccessoryContainerView", of: tabBar)
            if clipView != nil { break }
        }
        guard let tabBarView else {
            XCTFail("the native tab bar accessory never materialised")
            return
        }
        let root = try XCTUnwrap(window.contentView?.superview)
        let content = try XCTUnwrap(window.contentView)
        window.layoutIfNeeded()

        let tabBarRect = tabBarView.convert(tabBarView.bounds, to: root)
        let contentRect = content.convert(content.bounds, to: root)
        XCTAssertEqual(
            root.bounds.maxY - tabBarRect.maxY,
            WorkspaceMetrics.inset,
            accuracy: 0.5,
            "tab bar top must sit one inset below the window top"
        )
        XCTAssertEqual(
            tabBarRect.minY - contentRect.maxY,
            WorkspaceMetrics.inset,
            accuracy: 0.5,
            "pane island top must sit one inset below the tab bar"
        )

        let tabButton = try XCTUnwrap(descendant(named: "NSTabButton", in: tabBarView))
        let tabButtonRect = tabButton.convert(tabButton.bounds, to: root)
        XCTAssertGreaterThan(
            tabButtonRect.width,
            tabBarRect.width * 0.8,
            "a single tab must keep the centered full-width pill, not shrink to a chip"
        )
    }

    func testBundledThemesDiscovery() {
        let themes = ThemeCatalog.shared.allThemes()
        XCTAssertGreaterThanOrEqual(themes.count, 2)
        XCTAssertTrue(themes.contains(where: { $0.name == TerminalTheme.darkThemeName }))
        XCTAssertTrue(themes.contains(where: { $0.name == TerminalTheme.lightThemeName }))
    }

    func testActionCatalogMatchesCanonicalWindowsIds() {
        let ids = Set(ActionCatalog.all(strings: Strings(language: .en)).map(\.id))
        let canonical: [String] = [
            "new_tab", "next_tab", "previous_tab", "last_tab", "move_tab:-1", "move_tab:1",
            "move_tab_to_new_window", "close_tab:this", "close_tab:other", "close_tab:right",
            "prompt_tab_title",
            "new_split:right", "new_split:down", "new_split:left", "new_split:up",
            "goto_split:previous", "goto_split:next", "goto_split:left", "goto_split:right",
            "goto_split:up", "goto_split:down",
            "resize_split:left", "resize_split:right", "resize_split:up", "resize_split:down",
            "toggle_split_zoom", "toggle_readonly", "equalize_splits", "close_surface",
            "increase_font_size:1", "decrease_font_size:1", "reset_font_size",
            "scroll_to_top", "scroll_to_bottom", "scroll_to_selection", "scroll_page_up",
            "scroll_page_down", "jump_to_prompt:-1", "jump_to_prompt:1", "select_all",
            "adjust_selection:left", "adjust_selection:right", "adjust_selection:up",
            "adjust_selection:down", "clear_screen", "reset",
            "copy_to_clipboard", "copy_to_clipboard:plain", "copy_to_clipboard:vt",
            "copy_to_clipboard:html", "copy_url_to_clipboard", "copy_title_to_clipboard",
            "paste_from_clipboard", "paste_from_selection", "write_screen_file:copy",
            "write_screen_file:paste", "write_screen_file:open",
            "start_search", "search_selection", "end_search", "navigate_search:next",
            "navigate_search:previous",
            "new_window", "toggle_sidebar", "toggle_maximize", "toggle_fullscreen",
            "toggle_window_float_on_top", "reset_window_size", "toggle_mouse_reporting",
            "prompt_surface_title", "prompt_window_title", "close_window", "close_all_windows",
            "toggle_command_palette", "open_config", "open_config:new_window",
            "open_config_file", "reload_config", "quit", "toggle_quick_terminal",
        ]
        for id in canonical {
            XCTAssertTrue(ids.contains(id), "Missing canonical action id: \(id)")
        }
        for slot in 1...8 {
            XCTAssertTrue(ids.contains("goto_tab:\(slot)"))
        }
        for legacy in ["rename_tab", "open_settings", "increase_font_size", "decrease_font_size"] {
            XCTAssertFalse(ids.contains(legacy), "Legacy action id still present: \(legacy)")
        }
    }

    func testActionCatalogHidesNonPaletteEntries() {
        let actions = ActionCatalog.all(strings: Strings(language: .en))
        for id in ["goto_tab:1", "jump_to_prompt:-1", "adjust_selection:left", "toggle_command_palette"] {
            XCTAssertEqual(actions.first(where: { $0.id == id })?.inPalette, false, "Expected hidden: \(id)")
        }
        XCTAssertEqual(actions.first(where: { $0.id == "new_tab" })?.inPalette, true)
    }

    @MainActor
    func testSessionSelectionScrollAndClipboardFormats() {
        let session = GhosttySession(cols: 24, rows: 6, theme: .createDesign(light: false))
        session.feedVT("hello world\r\nsecond line\r\n")

        XCTAssertTrue(session.copyScreen()?.contains("hello world") == true)

        session.setSelection(startCol: 0, startRow: 0, endCol: 4, endRow: 0)
        XCTAssertEqual(session.copySelection(trimTrailingSpaces: false), "hello")
        session.adjustSelection(dx: 1, dy: 0)
        XCTAssertTrue(session.hasSelection)
        XCTAssertNotNil(session.copySelectionVT())

        session.scrollToSelection()
        session.scrollToTop()
        session.scrollPage(up: true)
        session.scrollPage(up: false)
        session.scrollToBottom()
        session.jumpToPrompt(delta: -1)
        session.jumpToPrompt(delta: 1)
        XCTAssertTrue(session.hasSelection)

        session.clearSelection()
        session.adjustSelection(dx: 1, dy: 0)
        XCTAssertTrue(session.hasSelection)
    }

    @MainActor
    func testStoreToggleReadOnlyAndRenameAction() {
        let store = WorkspaceStore()
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        store.performAction("prompt_tab_title")
        XCTAssertEqual(store.activeTab?.renaming, true)

        XCTAssertEqual(store.focusedPane?.isReadOnly, false)
        store.performAction("toggle_readonly")
        XCTAssertEqual(store.focusedPane?.isReadOnly, true)
        store.performAction("toggle_readonly")
        XCTAssertEqual(store.focusedPane?.isReadOnly, false)

        XCTAssertEqual(store.focusedPane?.mouseReportingEnabled, true)
        store.performAction("toggle_mouse_reporting")
        XCTAssertEqual(store.focusedPane?.mouseReportingEnabled, false)
    }

    func testShellIntegrationConfigParsing() {
        var config = GuiConfig()
        XCTAssertEqual(config.shellIntegration, "detect")
        XCTAssertEqual(config.shellIntegrationFeatures, .defaults)

        config.applyText("""
        shell-integration = ZSH
        shell-integration-features = cursor:steady,no-title
        """)
        XCTAssertEqual(config.shellIntegration, "zsh")
        XCTAssertTrue(config.shellIntegrationFeatures.cursor)
        XCTAssertTrue(config.shellIntegrationFeatures.cursorSteady)
        XCTAssertFalse(config.shellIntegrationFeatures.title)

        config.applyText("shell-integration = none")
        XCTAssertEqual(config.shellIntegration, "none")
        config.applyText("shell-integration = auto")
        XCTAssertEqual(config.shellIntegration, "detect")
    }

    func testShellIntegrationPlansPerShell() throws {
        let features = ShellIntegrationFeatures.defaults

        let zsh = ShellIntegration.plan(
            executablePath: "/bin/zsh",
            arguments: [],
            mode: "detect",
            features: features,
            environment: [:]
        )
        XCTAssertEqual(zsh.argv0, "-zsh")
        XCTAssertEqual(zsh.arguments, [])
        let zdotdir = try XCTUnwrap(zsh.environment["ZDOTDIR"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: zdotdir + "/.zshenv"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: zdotdir + "/.zshrc"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: zdotdir + "/integration.zsh"))

        let bash = ShellIntegration.plan(
            executablePath: "/bin/bash",
            arguments: [],
            mode: "detect",
            features: features,
            environment: [:]
        )
        XCTAssertEqual(bash.argv0, "bash")
        XCTAssertEqual(bash.arguments.first, "--rcfile")
        XCTAssertTrue(bash.arguments.contains("-i"))

        let fish = ShellIntegration.plan(
            executablePath: "/opt/homebrew/bin/fish",
            arguments: [],
            mode: "detect",
            features: features,
            environment: [:]
        )
        XCTAssertEqual(fish.argv0, "-fish")
        XCTAssertTrue(fish.arguments.first?.hasPrefix("--init-command=source '") == true)

        let none = ShellIntegration.plan(
            executablePath: "/bin/zsh",
            arguments: [],
            mode: "none",
            features: features,
            environment: [:]
        )
        XCTAssertEqual(none.argv0, "-zsh")
        XCTAssertTrue(none.environment.isEmpty)

        let mismatch = ShellIntegration.plan(
            executablePath: "/bin/bash",
            arguments: [],
            mode: "zsh",
            features: features,
            environment: [:]
        )
        XCTAssertEqual(mismatch.argv0, "-bash")
        XCTAssertTrue(mismatch.arguments.isEmpty)

        let withCommand = ShellIntegration.plan(
            executablePath: "/bin/bash",
            arguments: ["-c", "echo hi"],
            mode: "detect",
            features: features,
            environment: [:]
        )
        XCTAssertEqual(withCommand.argv0, "/bin/bash")
        XCTAssertEqual(withCommand.arguments, ["-c", "echo hi"])
    }

    func testShellIntegrationScriptsAreValidAndEmitMarks() throws {
        let features = ShellIntegrationFeatures(cursor: true, cursorSteady: true, title: true)

        let bashPlan = ShellIntegration.plan(
            executablePath: "/bin/bash",
            arguments: [],
            mode: "detect",
            features: features,
            environment: [:]
        )
        let bashRc = try XCTUnwrap(bashPlan.arguments.dropFirst().first)
        let bashScript = try String(contentsOfFile: bashRc, encoding: .utf8)
        for marker in ["133;A", "133;B", "133;C", "133;D", "]7;file://", "[6 q"] {
            XCTAssertTrue(bashScript.contains(marker), "bash script missing \(marker)")
        }
        let bashCheck = Process()
        bashCheck.executableURL = URL(fileURLWithPath: "/bin/bash")
        bashCheck.arguments = ["-n", bashRc]
        try bashCheck.run()
        bashCheck.waitUntilExit()
        XCTAssertEqual(bashCheck.terminationStatus, 0, "bash integration script has a syntax error")

        let zshPlan = ShellIntegration.plan(
            executablePath: "/bin/zsh",
            arguments: [],
            mode: "detect",
            features: features,
            environment: [:]
        )
        let zdotdir = try XCTUnwrap(zshPlan.environment["ZDOTDIR"])
        let zshScript = try String(contentsOfFile: zdotdir + "/integration.zsh", encoding: .utf8)
        for marker in ["133;A", "133;B", "133;C", "133;D", "]7;file://", "[6 q"] {
            XCTAssertTrue(zshScript.contains(marker), "zsh script missing \(marker)")
        }
        let zshCheck = Process()
        zshCheck.executableURL = URL(fileURLWithPath: "/bin/zsh")
        zshCheck.arguments = ["-n", zdotdir + "/integration.zsh"]
        try zshCheck.run()
        zshCheck.waitUntilExit()
        XCTAssertEqual(zshCheck.terminationStatus, 0, "zsh integration script has a syntax error")

        for fishPath in ["/opt/homebrew/bin/fish", "/usr/local/bin/fish"] where FileManager.default.isExecutableFile(atPath: fishPath) {
            let fishPlan = ShellIntegration.plan(
                executablePath: fishPath,
                arguments: [],
                mode: "detect",
                features: features,
                environment: [:]
            )
            let arg = try XCTUnwrap(fishPlan.arguments.first)
            let quoteStart = try XCTUnwrap(arg.firstIndex(of: "'"))
            let quoteEnd = arg.lastIndex(of: "'")
            let scriptPath = String(arg[arg.index(after: quoteStart)..<quoteEnd!])
            let fishScript = try String(contentsOfFile: scriptPath, encoding: .utf8)
            for marker in ["133;A", "133;B", "133;C", "133;D", "]7;file://", "[6 q"] {
                XCTAssertTrue(fishScript.contains(marker), "fish script missing \(marker)")
            }
            let fishCheck = Process()
            fishCheck.executableURL = URL(fileURLWithPath: fishPath)
            fishCheck.arguments = ["-n", scriptPath]
            try fishCheck.run()
            fishCheck.waitUntilExit()
            XCTAssertEqual(fishCheck.terminationStatus, 0, "fish integration script has a syntax error")
            break
        }
    }

    @MainActor
    func testSemanticPromptMarksDrivePromptAndCommandState() {
        let session = GhosttySession(cols: 40, rows: 8, theme: .createDesign(light: false))
        XCTAssertFalse(session.shellIntegrationEngaged)
        XCTAssertFalse(session.atPrompt)
        XCTAssertFalse(session.commandRunning)

        session.feedVT("\u{1b}]133;A\u{07}")
        XCTAssertTrue(session.shellIntegrationEngaged)
        XCTAssertTrue(session.atPrompt)
        XCTAssertFalse(session.commandRunning)

        session.feedVT("\u{1b}]133;B\u{07}")
        XCTAssertTrue(session.atPrompt)

        session.feedVT("\u{1b}]133;C\u{07}")
        XCTAssertFalse(session.atPrompt)
        XCTAssertTrue(session.commandRunning)

        session.feedVT("\u{1b}]133;D;0\u{07}")
        XCTAssertFalse(session.commandRunning)

        session.feedVT("\u{1b}]133;A\u{07}")
        XCTAssertTrue(session.atPrompt)
    }

    @MainActor
    func testCloseConfirmationModes() {
        let store = WorkspaceStore()
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }

        store.config.confirmCloseSurface = "false"
        XCTAssertFalse(store.shouldConfirmClosing(store.tabs))

        store.config.confirmCloseSurface = "always"
        XCTAssertTrue(store.shouldConfirmClosing(store.tabs))

        store.config.confirmCloseSurface = "true"
        XCTAssertFalse(store.shouldConfirmClosing(store.tabs))

        store.focusedPane?.session.feedVT("\u{1b}]133;C\u{07}")
        XCTAssertTrue(store.focusedPane?.commandRunning == true)
        XCTAssertTrue(store.shouldConfirmClosing(store.tabs))

        store.focusedPane?.session.feedVT("\u{1b}]133;A\u{07}")
        XCTAssertFalse(store.shouldConfirmClosing(store.tabs))
    }

    func testExitHoldConfigParsing() {
        var config = GuiConfig()
        XCTAssertFalse(config.waitAfterCommand)
        XCTAssertEqual(config.abnormalCommandExitRuntime, 250)
        config.applyText("""
        wait-after-command = true
        abnormal-command-exit-runtime = 1500
        """)
        XCTAssertTrue(config.waitAfterCommand)
        XCTAssertEqual(config.abnormalCommandExitRuntime, 1500)
    }

    @MainActor
    func testWindowStateSaveRestoreRoundTrip() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-state-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }
        let stateFile = tempRoot.appendingPathComponent("window-state.json")
        let sessionDir = tempRoot.appendingPathComponent("session", isDirectory: true)

        var config = GuiConfig()
        config.windowSaveState = "always"

        let store = WorkspaceStore(
            config: config,
            restoreSessionState: false,
            stateFile: stateFile,
            sessionDirectory: sessionDir
        )
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }

        let firstTab = try XCTUnwrap(store.tabs.first)
        let firstPane = try XCTUnwrap(firstTab.focusedPane)
        firstPane.session.feedVT("RESTORE_MARKER\r\n")
        firstPane.workingDirectory = "/tmp"
        firstPane.titleOverride = "Main Pane"

        store.splitFocused(direction: .down)
        XCTAssertEqual(firstTab.panes.count, 2)
        firstTab.root.ratio = 0.4
        firstTab.zoomed = true

        let secondTab = store.newTab(command: nil, workingDirectory: "/private/tmp")
        secondTab.titleOverride = "Work"
        secondTab.zoomed = false
        store.activeTabId = secondTab.id

        store.saveWindowState()
        XCTAssertTrue(FileManager.default.fileExists(atPath: stateFile.path))
        let saved = try XCTUnwrap(WindowStateStore.load(from: stateFile))
        XCTAssertEqual(saved.tabs.count, 2)
        XCTAssertEqual(saved.activeTab, 1)
        let snaps = try FileManager.default.contentsOfDirectory(at: sessionDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "snap" }
        XCTAssertEqual(snaps.count, 3)

        let restoredStore = WorkspaceStore(
            config: config,
            restoreSessionState: true,
            stateFile: stateFile,
            sessionDirectory: sessionDir
        )
        defer {
            for tab in restoredStore.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }

        XCTAssertEqual(restoredStore.tabs.count, 2)
        XCTAssertEqual(restoredStore.activeTabId, restoredStore.tabs[1].id)
        let restoredFirst = restoredStore.tabs[0]
        XCTAssertEqual(restoredFirst.panes.count, 2)
        XCTAssertTrue(restoredFirst.zoomed)
        XCTAssertTrue(restoredFirst.root.vertical)
        XCTAssertEqual(restoredFirst.root.ratio, 0.4, accuracy: 0.001)
        let restoredTitlePanes = restoredFirst.panes.values.filter { $0.titleOverride == "Main Pane" }
        XCTAssertEqual(restoredTitlePanes.count, 1)
        let restoredPane = try XCTUnwrap(restoredTitlePanes.first)
        XCTAssertTrue(restoredPane.restored)
        XCTAssertEqual(restoredPane.workingDirectory, "/tmp")
        XCTAssertTrue(restoredPane.session.copyScreen()?.contains("RESTORE_MARKER") == true)

        XCTAssertEqual(restoredStore.tabs[1].titleOverride, "Work")
        XCTAssertEqual(restoredStore.tabs[1].focusedPane?.workingDirectory, "/private/tmp")
    }

    @MainActor
    func testWindowStateNeverSkipsSaveAndRestore() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-state-never-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }
        let stateFile = tempRoot.appendingPathComponent("window-state.json")
        let sessionDir = tempRoot.appendingPathComponent("session", isDirectory: true)

        var config = GuiConfig()
        config.windowSaveState = "never"
        let store = WorkspaceStore(
            config: config,
            restoreSessionState: true,
            stateFile: stateFile,
            sessionDirectory: sessionDir
        )
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        store.saveWindowState()
        XCTAssertFalse(FileManager.default.fileExists(atPath: stateFile.path))
        XCTAssertEqual(store.tabs.count, 1)
    }

    @MainActor
    func testWaitAfterCommandHoldsPaneUntilNextKey() async throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-wait-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        var config = GuiConfig()
        config.waitAfterCommand = true
        config.abnormalCommandExitRuntime = 0
        let store = WorkspaceStore(
            config: config,
            stateFile: tempRoot.appendingPathComponent("window-state.json"),
            sessionDirectory: tempRoot.appendingPathComponent("session", isDirectory: true)
        )
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }

        let tab = store.newTab(command: "/bin/echo done", workingDirectory: "/tmp")
        let pane = try XCTUnwrap(tab.focusedPane)
        let deadline = Date().addingTimeInterval(5)
        while !pane.exited && Date() < deadline {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(pane.exited)
        XCTAssertTrue(pane.holdingAfterExit)
        XCTAssertTrue(store.tabs.contains(where: { $0.id == tab.id }))

        pane.requestCloseHeld?()
        XCTAssertFalse(store.tabs.contains(where: { $0.id == tab.id }))
    }

    @MainActor
    func testAbnormalExitHoldsPaneWithNotice() async throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-abnormal-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        var config = GuiConfig()
        config.waitAfterCommand = false
        config.abnormalCommandExitRuntime = 5000
        let store = WorkspaceStore(
            config: config,
            stateFile: tempRoot.appendingPathComponent("window-state.json"),
            sessionDirectory: tempRoot.appendingPathComponent("session", isDirectory: true)
        )
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }

        let tab = store.newTab(command: "/bin/sh -c 'exit 3'", workingDirectory: "/tmp")
        let pane = try XCTUnwrap(tab.focusedPane)
        let deadline = Date().addingTimeInterval(5)
        while !pane.exited && Date() < deadline {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(pane.exited)
        XCTAssertEqual(pane.session.exitCode, 3)
        XCTAssertTrue(pane.holdingAfterExit)
        XCTAssertTrue(store.tabs.contains(where: { $0.id == tab.id }))
    }

    func testClipboardSupportQuotingAndSafety() {
        XCTAssertEqual(ClipboardSupport.shellQuote("/tmp/a b"), "'/tmp/a b'")
        XCTAssertEqual(ClipboardSupport.shellQuote("/tmp/it's"), "'/tmp/it'\\''s'")
        XCTAssertEqual(
            ClipboardSupport.joinFilePaths(["/tmp/a", "/tmp/b c"]),
            "'/tmp/a' '/tmp/b c'"
        )
        XCTAssertTrue(ClipboardSupport.isUnsafePaste("echo a\necho b"))
        XCTAssertTrue(ClipboardSupport.isUnsafePaste("echo \u{1b}[31m"))
        XCTAssertFalse(ClipboardSupport.isUnsafePaste("echo\thello"))
        XCTAssertFalse(ClipboardSupport.isUnsafePaste("plain"))
    }

    func testRightClickAndSelectionClearConfigParsing() {
        var config = GuiConfig()
        XCTAssertTrue(config.selectionClearOnTyping)
        XCTAssertFalse(config.selectionClearOnCopy)
        XCTAssertEqual(config.rightClickAction, "context-menu")
        XCTAssertEqual(config.middleClickAction, "primary-paste")

        config.applyText("""
        selection-clear-on-typing = false
        selection-clear-on-copy = true
        right-click-action = copy-or-paste
        middle-click-action = ignore
        """)
        XCTAssertFalse(config.selectionClearOnTyping)
        XCTAssertTrue(config.selectionClearOnCopy)
        XCTAssertEqual(config.rightClickAction, "copy-or-paste")
        XCTAssertEqual(config.middleClickAction, "ignore")

        config.applyText("""
        right-click-action = nonsense
        middle-click-action = clipboard-paste
        """)
        XCTAssertEqual(config.rightClickAction, "context-menu")
        XCTAssertEqual(config.middleClickAction, "clipboard-paste")
    }

    @MainActor
    func testScreenSelectionSurvivesScrolling() {
        let session = GhosttySession(cols: 20, rows: 4, theme: .createDesign(light: false))
        var text = ""
        for index in 0..<20 {
            text += "line\(index)\r\n"
        }
        session.feedVT(text)

        session.scrollToTop()
        let offset = Int(session.scrollbarState()?.offset ?? 0)
        session.setSelectionScreen(startCol: 0, startRow: offset, endCol: 5, endRow: offset)
        let before = session.copySelection(trimTrailingSpaces: false)
        XCTAssertTrue(before?.hasPrefix("line") == true)

        session.scrollToBottom()
        XCTAssertTrue(session.hasSelection)
        XCTAssertEqual(session.copySelection(trimTrailingSpaces: false), before)
    }

    @MainActor
    func testSelectionClearOnCopyAction() {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-copy-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let pasteboard = NSPasteboard.general
        let previous = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            if let previous {
                pasteboard.setString(previous, forType: .string)
            }
        }

        var config = GuiConfig()
        config.selectionClearOnCopy = true
        let store = WorkspaceStore(
            config: config,
            stateFile: tempRoot.appendingPathComponent("window-state.json"),
            sessionDirectory: tempRoot.appendingPathComponent("session", isDirectory: true)
        )
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }

        let pane = store.focusedPane!
        pane.session.feedVT("abc\r\n")
        pane.session.setSelection(startCol: 0, startRow: 0, endCol: 2, endRow: 0)
        XCTAssertTrue(pane.session.hasSelection)
        store.performAction("copy_to_clipboard")
        XCTAssertEqual(NSPasteboard.general.string(forType: .string), "abc")
        XCTAssertFalse(pane.session.hasSelection)
    }

    func testColorParsingAndOverrides() {
        XCTAssertEqual(Rgb.parse("#abc"), Rgb(0xAA, 0xBB, 0xCC))
        XCTAssertEqual(Rgb.parse("1a1b26"), Rgb(0x1A, 0x1B, 0x26))
        XCTAssertEqual(Rgb.parse("red"), Rgb(255, 0, 0))

        var config = GuiConfig()
        config.themeDarkName = TerminalTheme.darkThemeName
        config.windowThemeMode = .dark
        config.applyText("""
        background = #102030
        foreground = #f0f0f0
        cursor-color = #ff0000
        cursor-opacity = 0.5
        cursor-text = #00ff00
        selection-background = #223344
        selection-foreground = #ffffff
        bold-color = #123456
        palette = 1=#aa0000
        palette = 200=#00aa00
        palette-generate = true
        palette-harmonious = true
        """)

        XCTAssertEqual(config.boldColor, Rgb(0x12, 0x34, 0x56))
        XCTAssertEqual(config.cursorTextColor, Rgb(0, 255, 0))
        XCTAssertEqual(config.cursorOpacity, 0.5, accuracy: 0.001)
        XCTAssertTrue(config.paletteGenerate)
        XCTAssertTrue(config.paletteHarmonious)
        XCTAssertEqual(config.paletteOverrides[1], Rgb(0xAA, 0, 0))

        let theme = config.resolvedTheme(systemIsLight: false)
        XCTAssertEqual(theme.background, Rgb(0x10, 0x20, 0x30))
        XCTAssertEqual(theme.foreground, Rgb(0xF0, 0xF0, 0xF0))
        XCTAssertEqual(theme.cursor, Rgb(255, 0, 0))
        XCTAssertEqual(theme.selectionBackground, Rgb(0x22, 0x33, 0x44))
        XCTAssertEqual(theme.selectionForeground, Rgb(255, 255, 255))
        XCTAssertEqual(theme.palette[1], Rgb(0xAA, 0, 0))
        XCTAssertEqual(theme.palette[200], Rgb(0, 0xAA, 0))
        XCTAssertTrue(theme.custom)
        XCTAssertFalse(theme.design)
    }

    func testFontFamilyFeatureAndMetricConfigParsing() {
        var config = GuiConfig()
        config.applyText("""
        font-family = JetBrains Mono
        font-family-bold = JetBrains Mono Bold
        font-family-italic = JetBrains Mono Italic
        font-family-bold-italic = JetBrains Mono Bold Italic
        font-feature = ss01, -calt
        font-feature = liga=0
        adjust-cell-width = 2
        adjust-cell-height = 10%
        adjust-font-baseline = -1.5
        adjust-underline-position = 20%
        adjust-cursor-thickness = 3
        """)
        XCTAssertEqual(config.fontFamilyBold, "JetBrains Mono Bold")
        XCTAssertEqual(config.fontFamilyItalic, "JetBrains Mono Italic")
        XCTAssertEqual(config.fontFamilyBoldItalic, "JetBrains Mono Bold Italic")
        XCTAssertEqual(config.fontFeatures, ["ss01", "-calt", "liga=0"])
        XCTAssertEqual(config.adjustCellWidth, MetricAdjust(isPercent: false, amount: 2))
        XCTAssertEqual(config.adjustCellHeight, MetricAdjust(isPercent: true, amount: 10))
        XCTAssertEqual(config.adjustFontBaseline, MetricAdjust(isPercent: false, amount: -1.5))
        XCTAssertEqual(config.adjustUnderlinePosition, MetricAdjust(isPercent: true, amount: 20))
        XCTAssertEqual(config.adjustCursorThickness, MetricAdjust(isPercent: false, amount: 3))

        XCTAssertEqual(config.adjustCellWidth.apply(10), 12)
        XCTAssertEqual(config.adjustCellHeight.apply(20), 22)
        XCTAssertEqual(MetricAdjust.parse("bogus"), nil)
    }

    @MainActor
    func testCellReportsExplicitForegroundForBoldColor() {
        let session = GhosttySession(cols: 30, rows: 4, theme: .createDesign(light: false))
        session.feedVT("\u{1b}[1mB\u{1b}[0m \u{1b}[1;31mR\u{1b}[0m")
        let cells = session.extractFrame().cellsByRow.first ?? []
        let boldDefault = cells.first(where: { $0.text == "B" })
        let boldRed = cells.first(where: { $0.text == "R" })
        XCTAssertEqual(boldDefault?.bold, true)
        XCTAssertEqual(boldDefault?.fgExplicit, false)
        XCTAssertEqual(boldRed?.bold, true)
        XCTAssertEqual(boldRed?.fgExplicit, true)
    }

    func testGlyphAtlasGrowPreservesExistingRegions() {
        let atlas = GlyphAtlas(format: .grayscale, initialSize: 16, maxSize: 64)
        let first = atlas.reserve(width: 8, height: 8)
        XCTAssertEqual(first, GlyphAtlasRegion(x: 0, y: 0, width: 8, height: 8))
        atlas.write(region: first!, bytes: [UInt8](repeating: 0xAB, count: 64), bytesPerRow: 8)

        XCTAssertNil(atlas.reserve(width: 8, height: 8), "second shelf should not fit in a 16px atlas")
        XCTAssertTrue(atlas.grow())
        XCTAssertEqual(atlas.size, 32)

        let second = atlas.reserve(width: 8, height: 8)
        XCTAssertNotNil(second)
        XCTAssertNotEqual(second, first)
        for row in 0..<8 {
            for col in 0..<8 {
                XCTAssertEqual(atlas.data[row * atlas.bytesPerRow + col], 0xAB)
            }
        }

        let generation = atlas.generation
        atlas.reset()
        XCTAssertEqual(atlas.generation, generation + 1)
        XCTAssertTrue(atlas.data.allSatisfy { $0 == 0 })
        XCTAssertEqual(atlas.reserve(width: 8, height: 8), first)
    }

    func testTerminalTextShaperShapesAndRasterizesGlyphs() throws {
        let config = GuiConfig()
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        XCTAssertGreaterThan(fonts.cellWidth, 0)
        XCTAssertGreaterThan(fonts.cellHeight, 0)
        XCTAssertGreaterThan(fonts.baselineFromTop, 0)
        XCTAssertLessThan(fonts.baselineFromTop, fonts.cellHeight)

        let shaper = TerminalTextShaper(fonts: fonts)
        let hi = [
            TerminalShapeCell(col: 0, text: "H", width: 1),
            TerminalShapeCell(col: 1, text: "i", width: 1),
        ]
        let ascii = shaper.shape(cells: hi, variant: .regular)
        XCTAssertEqual(ascii.map(\.col), [0, 1])
        XCTAssertEqual(ascii.map(\.xOffset), [0, 0])
        XCTAssertTrue(ascii.allSatisfy { $0.glyphID != 0 })

        let rasterH = try XCTUnwrap(shaper.rasterGlyph(fontID: ascii[0].fontID, glyphID: ascii[0].glyphID))
        XCTAssertFalse(rasterH.empty)
        XCTAssertGreaterThan(rasterH.width, 0)
        XCTAssertGreaterThan(rasterH.height, 0)
        XCTAssertEqual(rasterH.atlas, 0)

        // The cached shaping result reproduces the same placement.
        let again = shaper.shape(cells: hi, variant: .regular)
        XCTAssertEqual(again.map(\.glyphID), ascii.map(\.glyphID))

        // Wide CJK characters resolve through the collection's system fallback.
        let cjk = shaper.shape(cells: [TerminalShapeCell(col: 0, text: "中", width: 1)], variant: .regular)
        XCTAssertEqual(cjk.count, 1)
        let rasterCJK = try XCTUnwrap(shaper.rasterGlyph(fontID: cjk[0].fontID, glyphID: cjk[0].glyphID))
        XCTAssertFalse(rasterCJK.empty)
        XCTAssertEqual(rasterCJK.atlas, 0)

        // Color emoji must resolve to a color face and land in the RGBA atlas.
        let emoji = shaper.shape(cells: [TerminalShapeCell(col: 0, text: "😀", width: 2)], variant: .regular)
        XCTAssertEqual(emoji.count, 1)
        XCTAssertTrue(emoji[0].isColor)
        let rasterEmoji = try XCTUnwrap(shaper.rasterGlyph(fontID: emoji[0].fontID, glyphID: emoji[0].glyphID))
        XCTAssertFalse(rasterEmoji.empty)
        XCTAssertEqual(rasterEmoji.atlas, 1)
    }

    func testConfigParsesFallbackFontFamilies() {
        var config = GuiConfig()
        config.applyText("""
        font-family = Menlo
        font-family = PingFang SC
        font-family = Menlo
        """)
        XCTAssertEqual(config.fontFamily, "Menlo")
        XCTAssertEqual(config.fontFallbackFamilies, ["PingFang SC"])

        config.applyText("""
        font-family = ""
        font-family = JetBrains Mono
        """)
        XCTAssertEqual(config.fontFamily, "JetBrains Mono")
        XCTAssertEqual(config.fontFallbackFamilies, [])
    }

    func testSpriteFaceRendersCoreRanges() throws {
        let face = TerminalSpriteFace(cellWidth: 16, cellHeight: 32, boxThickness: 2)
        for cp: UInt32 in [0x2500, 0x250C, 0x2550, 0x256D, 0x2588, 0x2591, 0x2801, 0xE0B0, 0xE0D2, 0xF5D0, 0x1FB00, 0x1CD00] {
            let bitmap = try XCTUnwrap(face.render(codepoint: cp, widthCells: 1), "missing sprite U+${String(cp, radix: 16)}")
            XCTAssertEqual(bitmap.width, 16 + 2 * bitmap.paddingX)
            XCTAssertEqual(bitmap.height, 32 + 2 * bitmap.paddingY)
            XCTAssertTrue(bitmap.pixels.contains(where: { $0 != 0 }), "blank sprite U+${String(cp, radix: 16)}")
        }

        let full = try XCTUnwrap(face.render(codepoint: 0x2588, widthCells: 1))
        let fullCenter = full.pixels[(full.paddingY + 8) * full.width + full.paddingX + 8]
        XCTAssertEqual(fullCenter, 255)

        let upper = try XCTUnwrap(face.render(codepoint: 0x2580, widthCells: 1))
        let upperTop = upper.pixels[(upper.paddingY + 2) * upper.width + upper.paddingX + 8]
        let upperBottom = upper.pixels[(upper.paddingY + 30) * upper.width + upper.paddingX + 8]
        XCTAssertGreaterThan(upperTop, 200)
        XCTAssertEqual(upperBottom, 0)

        // U+2500 horizontal line is centered and does not touch the top edge.
        let hline = try XCTUnwrap(face.render(codepoint: 0x2500, widthCells: 1))
        let lineTop = hline.pixels[(hline.paddingY + 1) * hline.width + hline.paddingX + 8]
        let lineMid = hline.pixels[(hline.paddingY + 16) * hline.width + hline.paddingX + 8]
        XCTAssertEqual(lineTop, 0)
        XCTAssertGreaterThan(lineMid, 200)

        // U+250C top-left corner reaches right and down from the center only.
        let corner = try XCTUnwrap(face.render(codepoint: 0x250C, widthCells: 1))
        func pixel(_ bitmap: SpriteBitmap, _ x: Int, _ y: Int) -> UInt8 {
            bitmap.pixels[(bitmap.paddingY + y) * bitmap.width + bitmap.paddingX + x]
        }
        XCTAssertGreaterThan(pixel(corner, 13, 16), 200)
        XCTAssertGreaterThan(pixel(corner, 8, 28), 200)
        XCTAssertEqual(pixel(corner, 13, 2), 0)
        XCTAssertEqual(pixel(corner, 2, 16), 0)

        // U+E0B0 is a filled right-pointing triangle.
        let triangle = try XCTUnwrap(face.render(codepoint: 0xE0B0, widthCells: 1))
        XCTAssertGreaterThan(pixel(triangle, 2, 16), 200)
        XCTAssertEqual(pixel(triangle, 14, 2), 0)

        // U+2801 braille renders only the top-left dot.
        let braille = try XCTUnwrap(face.render(codepoint: 0x2801, widthCells: 1))
        let brailleTop = (0..<16).contains { y in (0..<8).contains { x in pixel(braille, x, y) > 0 } }
        let brailleBottom = (16..<32).contains { y in (0..<16).contains { x in pixel(braille, x, y) > 0 } }
        XCTAssertTrue(brailleTop)
        XCTAssertFalse(brailleBottom)
    }

    func testShaperUsesSpritesAndFontCollection() throws {
        let fonts = TerminalFontSet(config: GuiConfig(), fontSize: 13, scale: 2)
        let shaper = TerminalTextShaper(fonts: fonts)

        let mixed = shaper.shape(cells: [
            TerminalShapeCell(col: 0, text: "A", width: 1),
            TerminalShapeCell(col: 1, text: "─", width: 1),
            TerminalShapeCell(col: 2, text: "B", width: 1),
        ], variant: .regular)
        XCTAssertEqual(mixed.count, 3)
        XCTAssertNil(mixed[0].sprite)
        XCTAssertEqual(mixed[1].sprite, 0x2500)
        XCTAssertNil(mixed[2].sprite)
        XCTAssertEqual(mixed.map(\.col), [0, 1, 2])

        let sprite = try XCTUnwrap(shaper.rasterSprite(codepoint: 0x2500, widthCells: 1))
        XCTAssertFalse(sprite.empty)
        XCTAssertEqual(sprite.atlas, 0)
        // The sprite bitmap must be non-blank inside the grayscale atlas.
        XCTAssertTrue(shaper.grayAtlas.data.contains(where: { $0 != 0 }))

        // Primary regular face satisfies ASCII; configured fallback families
        // take over codepoints the primary face lacks.
        let primary = try XCTUnwrap(fonts.collection.resolve(text: "A", variant: .regular))
        XCTAssertTrue(primary.key.contains(CTFontCopyPostScriptName(fonts.regular) as String))

        let fallbackAvailable = TerminalFontSet.findFamilyFont(family: "Menlo", size: 26, bold: false, italic: false) != nil
            && TerminalFontSet.findFamilyFont(family: "PingFang SC", size: 26, bold: false, italic: false) != nil
        if fallbackAvailable {
            var config = GuiConfig()
            config.applyText("""
            font-family = Menlo
            font-family = PingFang SC
            """)
            let fallbackFonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
            let resolved = try XCTUnwrap(fallbackFonts.collection.resolve(text: "中", variant: .regular))
            XCTAssertTrue(resolved.key.contains("PingFang"), "expected a PingFang face, got \(resolved.key)")
        }
    }

    @MainActor
    func testKittyGraphicsPlacementsAndPixels() throws {
        let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
        defer { session.close() }
        session.resize(cols: 20, rows: 6, cellWidthPx: 10, cellHeightPx: 20)

        let payload = "/wAA/wD/AP8AAP///////w=="
        session.feedVT("\u{1b}_Ga=T,f=32,s=2,v=2,i=7,c=2,r=1;\(payload)\u{1b}\\")

        let storedImage = try XCTUnwrap(session.kittyImage(id: 7), "image was not stored by terminal")
        XCTAssertEqual(storedImage.width, 2)
        XCTAssertEqual(storedImage.height, 2)
        XCTAssertEqual(storedImage.format, 1)
        XCTAssertEqual(storedImage.pixels.count, 16)
        XCTAssertEqual(Array(storedImage.pixels.prefix(4)), [255, 0, 0, 255])
        let reader = TerminalRenderFrameReader(session: session)
        var placements: [TerminalImagePlacement] = []
        let meta = try XCTUnwrap(reader.readFrame { meta, _ in
            placements = meta.imagePlacements
        })
        XCTAssertFalse(meta.imagePlacements.isEmpty)
        let placement = try XCTUnwrap(placements.first)
        XCTAssertEqual(placement.imageID, 7)
        XCTAssertEqual(placement.viewportCol, 0)
        XCTAssertEqual(placement.viewportRow, 0)
        XCTAssertGreaterThan(placement.pixelWidth, 0)
        XCTAssertGreaterThan(placement.pixelHeight, 0)

        let image = try XCTUnwrap(session.kittyImage(id: 7))
        XCTAssertEqual(image.width, 2)
        XCTAssertEqual(image.height, 2)
        XCTAssertEqual(image.format, 1)
        XCTAssertEqual(image.pixels.count, 16)
        XCTAssertEqual(Array(image.pixels.prefix(4)), [255, 0, 0, 255])
        XCTAssertNil(session.kittyAnimationTick(nowMs: 1))
    }

    func testNerdFontIconIsConstrainedToCell() throws {
        guard TerminalFontSet.registeredNerdFont != nil else {
            throw XCTSkip("Bundled Symbols Nerd Font is not available")
        }
        let fonts = TerminalFontSet(config: GuiConfig(), fontSize: 13, scale: 2)
        let shaper = TerminalTextShaper(fonts: fonts)
        let shaped = shaper.shape(cells: [
            TerminalShapeCell(col: 0, text: "\u{F015}", width: 1)
        ], variant: .regular)
        XCTAssertEqual(shaped.count, 1)
        XCTAssertTrue(shaped[0].isIcon)
        let raster = try XCTUnwrap(shaper.rasterGlyph(fontID: shaped[0].fontID, glyphID: shaped[0].glyphID, icon: true))
        XCTAssertFalse(raster.empty)
        XCTAssertLessThanOrEqual(raster.width, Int(fonts.cellWidth) + 2)
        XCTAssertLessThanOrEqual(raster.height, Int(fonts.cellHeight) + 2)
    }

    @MainActor
    func testMetalRendererPipelinesCompile() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        XCTAssertNotNil(TerminalRenderer.make(), "runtime-compiled Metal shaders must build")
    }

    @MainActor
    func testPTYOutputParsesWhileMainThreadIsBlocked() {
        let session = GhosttySession(cols: 40, rows: 10, theme: .createDesign(light: false))
        defer { session.close() }

        let command = "/bin/sh -c 'printf \"\\033]0;OFFMAIN_TITLE\\007\"; sleep 0.4'"
        session.startShell(command: command, workingDirectory: "/tmp")

        // Hold the main thread so any VT work dispatched to the main queue
        // cannot run; the parser thread must update state on its own.
        let deadline = Date().addingTimeInterval(3.0)
        while session.title != "OFFMAIN_TITLE" && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.02)
        }
        XCTAssertEqual(session.title, "OFFMAIN_TITLE")
    }

    @MainActor
    func testSessionFrameDirtyNotificationArrivesOnMainThread() async {
        let session = GhosttySession(cols: 20, rows: 4, theme: .createDesign(light: false))
        var isMain = false
        let exp = expectation(description: "frame dirty on main")
        session.onFrameDirty = {
            isMain = Thread.isMainThread
            exp.fulfill()
        }
        DispatchQueue.global().async {
            session.feedVT("hello")
        }
        await fulfillment(of: [exp], timeout: 2.0)
        XCTAssertTrue(isMain)
    }

    func testRenderWorkerRunsFramesOffMainThread() {
        let worker = TerminalRenderWorker()
        let lock = NSLock()
        var ranOnMain = true
        let exp = expectation(description: "worker ran")
        worker.testRenderHook = {
            lock.lock()
            ranOnMain = Thread.isMainThread
            lock.unlock()
            exp.fulfill()
        }
        worker.requestFrame()
        wait(for: [exp], timeout: 2.0)
        worker.stop()
        lock.lock()
        let result = ranOnMain
        lock.unlock()
        XCTAssertFalse(result)
    }

    @MainActor
    func testRenderFrameReaderRunsOnBackgroundThread() async {
        let session = GhosttySession(cols: 24, rows: 4, theme: .createDesign(light: false))
        session.feedVT("background reader")
        defer { session.close() }

        let exp = expectation(description: "background frame read")
        DispatchQueue.global().async {
            let reader = TerminalRenderFrameReader(session: session)
            let meta = reader.readFrame { meta, row in
                if row.y == 0 {
                    let text = row.readCells().map(\.text).joined()
                    XCTAssertTrue(text.contains("background reader"))
                    XCTAssertGreaterThan(meta.cols, 0)
                }
            }
            XCTAssertNotNil(meta)
            exp.fulfill()
        }
        await fulfillment(of: [exp], timeout: 2.0)
    }

    func testLegacyComputingSpritesCoverRemainingRanges() throws {
        let face = TerminalSpriteFace(cellWidth: 16, cellHeight: 32, boxThickness: 2)
        func pixel(_ bitmap: SpriteBitmap, _ x: Int, _ y: Int) -> UInt8 {
            bitmap.pixels[(bitmap.paddingY + y) * bitmap.width + bitmap.paddingX + x]
        }
        func render(_ cp: UInt32) throws -> SpriteBitmap {
            try XCTUnwrap(face.render(codepoint: cp, widthCells: 1), "missing U+\(String(cp, radix: 16))")
        }

        let ranges: [ClosedRange<UInt32>] = [
            0x1FB3C...0x1FB67,
            0x1FB68...0x1FB6F,
            0x1FB70...0x1FB75,
            0x1FB76...0x1FB7B,
            0x1FB7C...0x1FB97,
            0x1FB98...0x1FB99,
            0x1FB9A...0x1FB9F,
            0x1FBA0...0x1FBAE,
            0x1FBAF...0x1FBAF,
            0x1FBBD...0x1FBBF,
            0x1FBCE...0x1FBCF,
            0x1FBD0...0x1FBDF,
            0x1FBE0...0x1FBEF,
            0x1CC1B...0x1CC1E,
            0x1CC21...0x1CC3F,
            0x1CE00...0x1CE01,
            0x1CE0B...0x1CE0C,
            0x1CE16...0x1CE19,
            0x1CE51...0x1CE8F,
            0x1CE90...0x1CEAF,
        ]
        for range in ranges {
            for cp in range {
                XCTAssertTrue(face.hasCodepoint(cp), "missing range membership U+\(String(cp, radix: 16))")
                let bitmap = try render(cp)
                // U+1FB93 is an unassigned hole inside the block range.
                if cp != 0x1FB93 {
                    XCTAssertTrue(bitmap.pixels.contains(where: { $0 != 0 }), "blank U+\(String(cp, radix: 16))")
                }
            }
        }
        for gap: UInt32 in [0x1FBB0, 0x1FBC0, 0x1FBF0, 0x1CC1A, 0x1CC1F, 0x1CC20, 0x1CE02, 0x1CE1A, 0x1CEF0] {
            XCTAssertFalse(face.hasCodepoint(gap), "unexpected sprite for U+\(String(gap, radix: 16))")
        }

        // Smooth mosaic U+1FB3C is the lower-left triangle bounded by the
        // lower third's left edge, bottom edge and the bottom center.
        let mosaic = try render(0x1FB3C)
        XCTAssertGreaterThan(pixel(mosaic, 2, 30), 200)
        XCTAssertEqual(pixel(mosaic, 4, 24), 0)
        XCTAssertEqual(pixel(mosaic, 12, 30), 0)
        XCTAssertEqual(pixel(mosaic, 12, 2), 0)

        // U+1FB68 and U+1FB6C are inverted/non-inverted left edge triangles.
        let invertedLeft = try render(0x1FB68)
        XCTAssertTrue(pixel(invertedLeft, 1, 16) < 64)
        XCTAssertGreaterThan(pixel(invertedLeft, 14, 30), 200)
        let leftTriangle = try render(0x1FB6C)
        XCTAssertGreaterThan(pixel(leftTriangle, 1, 16), 200)
        XCTAssertEqual(pixel(leftTriangle, 14, 30), 0)

        // U+1FB70 is the vertical one-eighth block from 1/8 to 1/4 width;
        // U+1FB76 is the horizontal one from 1/8 to 1/4 height.
        let vEighth = try render(0x1FB70)
        XCTAssertEqual(pixel(vEighth, 1, 16), 0)
        XCTAssertEqual(pixel(vEighth, 2, 16), 255)
        XCTAssertEqual(pixel(vEighth, 3, 16), 255)
        XCTAssertEqual(pixel(vEighth, 4, 16), 0)
        let hEighth = try render(0x1FB76)
        XCTAssertEqual(pixel(hEighth, 8, 3), 0)
        XCTAssertEqual(pixel(hEighth, 8, 4), 255)
        XCTAssertEqual(pixel(hEighth, 8, 7), 255)
        XCTAssertEqual(pixel(hEighth, 8, 8), 0)

        // U+1FB7C combines the left eighth column with the lower eighth row.
        let cornerBlock = try render(0x1FB7C)
        XCTAssertEqual(pixel(cornerBlock, 0, 2), 255)
        XCTAssertEqual(pixel(cornerBlock, 8, 2), 0)
        XCTAssertEqual(pixel(cornerBlock, 8, 30), 255)
        XCTAssertEqual(pixel(cornerBlock, 0, 30), 255)

        // Medium shaded blocks and checkerboards.
        let leftShade = try render(0x1FB8C)
        XCTAssertEqual(pixel(leftShade, 2, 16), 0x80)
        XCTAssertEqual(pixel(leftShade, 12, 16), 0)
        let checkerA = try render(0x1FB95)
        XCTAssertEqual(pixel(checkerA, 1, 1), 255)
        XCTAssertEqual(pixel(checkerA, 5, 1), 0)
        let checkerB = try render(0x1FB96)
        XCTAssertEqual(pixel(checkerB, 1, 1), 0)
        XCTAssertEqual(pixel(checkerB, 5, 1), 255)

        // U+1FB98 fills the cell with upper-left to lower-right diagonals.
        let diagFill = try render(0x1FB98)
        XCTAssertGreaterThan(pixel(diagFill, 8, 16), 0)

        // U+1FB9A is the top and bottom edge triangles; U+1FB9C is a medium
        // top-left corner triangle.
        let edgePair = try render(0x1FB9A)
        XCTAssertGreaterThan(pixel(edgePair, 8, 4), 200)
        XCTAssertEqual(pixel(edgePair, 1, 12), 0)
        XCTAssertGreaterThan(pixel(edgePair, 8, 28), 200)
        let cornerShade = try render(0x1FB9C)
        XCTAssertEqual(pixel(cornerShade, 1, 1), 0x80)
        XCTAssertEqual(pixel(cornerShade, 14, 30), 0)

        // U+1FBA0 draws the top-left corner diagonal from top center to left center.
        let cornerDiagonal = try render(0x1FBA0)
        XCTAssertGreaterThan(pixel(cornerDiagonal, 4, 8), 0)
        XCTAssertEqual(pixel(cornerDiagonal, 14, 30), 0)

        // U+1FBBD is the inverted light diagonal cross: the diagonals are
        // cleared and the quadrants between them are filled.
        let invertedCross = try render(0x1FBBD)
        XCTAssertEqual(pixel(invertedCross, 4, 2), 255)
        XCTAssertLessThan(pixel(invertedCross, 8, 16), 128)

        // U+1FBCE is the left two-thirds block.
        let twoThirds = try render(0x1FBCE)
        XCTAssertEqual(pixel(twoThirds, 10, 16), 255)
        XCTAssertEqual(pixel(twoThirds, 12, 16), 0)

        // U+1FBD0 is the middle-right to lower-left cell diagonal.
        let cellDiag = try render(0x1FBD0)
        XCTAssertGreaterThan(pixel(cellDiag, 8, 24), 0)
        XCTAssertEqual(pixel(cellDiag, 1, 1), 0)

        // U+1FBE0 is a top half circle outline; U+1FBE8 is the filled top circle.
        let topOutline = try render(0x1FBE0)
        XCTAssertGreaterThan(pixel(topOutline, 8, 7), 0)
        XCTAssertEqual(pixel(topOutline, 8, 1), 0)
        let topFilled = try render(0x1FBE8)
        XCTAssertEqual(pixel(topFilled, 8, 4), 255)
        XCTAssertEqual(pixel(topFilled, 1, 12), 0)
        let topRightFilled = try render(0x1FBEC)
        XCTAssertEqual(pixel(topRightFilled, 12, 4), 255)
        XCTAssertEqual(pixel(topRightFilled, 2, 12), 0)

        // Supplement separated quadrants: U+1CC21 is top-left only and
        // U+1CC2F has all four quadrants separated by a gap.
        let quadTL = try render(0x1CC21)
        XCTAssertEqual(pixel(quadTL, 2, 2), 255)
        XCTAssertEqual(pixel(quadTL, 10, 2), 0)
        XCTAssertEqual(pixel(quadTL, 2, 20), 0)
        let quadAll = try render(0x1CC2F)
        XCTAssertEqual(pixel(quadAll, 2, 2), 255)
        XCTAssertEqual(pixel(quadAll, 12, 2), 255)
        XCTAssertEqual(pixel(quadAll, 2, 20), 255)
        XCTAssertEqual(pixel(quadAll, 12, 20), 255)

        // Supplement box pieces and separated sextants.
        let boxUR = try render(0x1CC1B)
        XCTAssertEqual(pixel(boxUR, 14, 2), 255)
        XCTAssertEqual(pixel(boxUR, 14, 30), 0)
        let sextTL = try render(0x1CE51)
        XCTAssertEqual(pixel(sextTL, 2, 2), 255)
        XCTAssertEqual(pixel(sextTL, 10, 2), 0)
        XCTAssertEqual(pixel(sextTL, 2, 16), 0)

        // U+1CE90 is the upper-left sixteenth block; U+1CEAF is lower-right.
        let sixteenthTL = try render(0x1CE90)
        XCTAssertEqual(pixel(sixteenthTL, 1, 1), 255)
        XCTAssertEqual(pixel(sixteenthTL, 5, 1), 0)
        XCTAssertEqual(pixel(sixteenthTL, 1, 10), 0)
        let sixteenthBR = try render(0x1CEAF)
        XCTAssertEqual(pixel(sixteenthBR, 15, 31), 255)
        XCTAssertEqual(pixel(sixteenthBR, 1, 1), 0)
    }

    func testSpecialSpritesRenderDecorationsAndCursors() throws {
        let face = TerminalSpriteFace(
            cellWidth: 16,
            cellHeight: 32,
            boxThickness: 2,
            underlinePosition: 26,
            underlineThickness: 2,
            strikethroughPosition: 16,
            strikethroughThickness: 2,
            overlinePosition: 0,
            overlineThickness: 2,
            cursorThickness: 2,
            cursorHeight: 20
        )
        func pixel(_ bitmap: SpriteBitmap, _ x: Int, _ y: Int) -> UInt8 {
            bitmap.pixels[(bitmap.paddingY + y) * bitmap.width + bitmap.paddingX + x]
        }
        let specials: [UInt32] = [
            TerminalSpriteSpecial.underline,
            TerminalSpriteSpecial.underlineDouble,
            TerminalSpriteSpecial.underlineDotted,
            TerminalSpriteSpecial.underlineDashed,
            TerminalSpriteSpecial.underlineCurly,
            TerminalSpriteSpecial.strikethrough,
            TerminalSpriteSpecial.overline,
            TerminalSpriteSpecial.cursorRect,
            TerminalSpriteSpecial.cursorHollowRect,
            TerminalSpriteSpecial.cursorBar,
            TerminalSpriteSpecial.cursorUnderline,
        ]
        for cp in specials {
            XCTAssertTrue(face.hasCodepoint(cp))
            let bitmap = try XCTUnwrap(face.render(codepoint: cp, widthCells: 1))
            XCTAssertTrue(bitmap.pixels.contains(where: { $0 != 0 }), "blank special sprite \(cp)")
        }
        XCTAssertFalse(face.hasCodepoint(TerminalSpriteSpecial.cursorUnderline + 1))
        XCTAssertNil(face.spriteID(for: "\u{1F023}"))

        // Single underline sits at underlinePosition with underlineThickness.
        let underline = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.underline, widthCells: 1))
        XCTAssertEqual(pixel(underline, 8, 25), 0)
        XCTAssertEqual(pixel(underline, 8, 26), 255)
        XCTAssertEqual(pixel(underline, 8, 27), 255)
        XCTAssertEqual(pixel(underline, 8, 28), 0)

        // Double underline flanks the single underline position by one thickness.
        let double = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.underlineDouble, widthCells: 1))
        XCTAssertEqual(pixel(double, 8, 23), 0)
        XCTAssertEqual(pixel(double, 8, 24), 255)
        XCTAssertEqual(pixel(double, 8, 25), 255)
        XCTAssertEqual(pixel(double, 8, 26), 0)
        XCTAssertEqual(pixel(double, 8, 27), 0)
        XCTAssertEqual(pixel(double, 8, 28), 255)
        XCTAssertEqual(pixel(double, 8, 29), 255)
        XCTAssertEqual(pixel(double, 8, 30), 0)

        // Dotted underline places round dots; a 16px cell at 2px thickness gets 3 dots.
        let dotted = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.underlineDotted, widthCells: 1))
        XCTAssertGreaterThan(pixel(dotted, 8, 27), 200)
        XCTAssertEqual(pixel(dotted, 5, 27), 0)
        XCTAssertEqual(pixel(dotted, 8, 24), 0)

        // Dashed underline turns 6px on, 6px off, then on again in a 16px cell.
        let dashed = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.underlineDashed, widthCells: 1))
        XCTAssertEqual(pixel(dashed, 0, 26), 255)
        XCTAssertEqual(pixel(dashed, 5, 26), 255)
        XCTAssertEqual(pixel(dashed, 6, 26), 0)
        XCTAssertEqual(pixel(dashed, 11, 26), 0)
        XCTAssertEqual(pixel(dashed, 12, 26), 255)
        XCTAssertEqual(pixel(dashed, 15, 26), 255)
        XCTAssertEqual(pixel(dashed, 8, 25), 0)

        // Curly underline peaks in the cell center and dips at the edges.
        let curly = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.underlineCurly, widthCells: 1))
        XCTAssertGreaterThan(pixel(curly, 8, 26), 0)
        XCTAssertEqual(pixel(curly, 8, 31), 0)
        XCTAssertGreaterThan(pixel(curly, 1, 31), 0)
        XCTAssertEqual(pixel(curly, 1, 26), 0)

        let strike = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.strikethrough, widthCells: 1))
        XCTAssertEqual(pixel(strike, 8, 15), 0)
        XCTAssertEqual(pixel(strike, 8, 16), 255)
        XCTAssertEqual(pixel(strike, 8, 17), 255)
        XCTAssertEqual(pixel(strike, 8, 18), 0)

        let overline = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.overline, widthCells: 1))
        XCTAssertEqual(pixel(overline, 8, 0), 255)
        XCTAssertEqual(pixel(overline, 8, 1), 255)
        XCTAssertEqual(pixel(overline, 8, 2), 0)

        // Full-height cursors use cursorHeight while underline cursor uses cell height.
        let rect = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.cursorRect, widthCells: 1))
        XCTAssertEqual(rect.contentHeight, 20)
        XCTAssertEqual(rect.height, 20 + 2 * rect.paddingY)
        XCTAssertEqual(pixel(rect, 0, 0), 255)
        XCTAssertEqual(pixel(rect, 15, 19), 255)
        XCTAssertEqual(pixel(rect, 8, 20), 0)
        let wideRect = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.cursorRect, widthCells: 2))
        XCTAssertEqual(wideRect.width, 32 + 2 * wideRect.paddingX)
        XCTAssertEqual(pixel(wideRect, 31, 10), 255)

        let hollow = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.cursorHollowRect, widthCells: 1))
        XCTAssertEqual(hollow.contentHeight, 20)
        XCTAssertEqual(pixel(hollow, 0, 0), 255)
        XCTAssertEqual(pixel(hollow, 1, 1), 255)
        XCTAssertEqual(pixel(hollow, 2, 2), 0)
        XCTAssertEqual(pixel(hollow, 8, 10), 0)
        XCTAssertEqual(pixel(hollow, 13, 10), 0)
        XCTAssertEqual(pixel(hollow, 14, 10), 255)
        XCTAssertEqual(pixel(hollow, 15, 10), 255)
        XCTAssertEqual(pixel(hollow, 8, 18), 255)
        XCTAssertEqual(pixel(hollow, 8, 17), 0)

        let bar = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.cursorBar, widthCells: 1))
        XCTAssertEqual(bar.contentHeight, 20)
        XCTAssertEqual(pixel(bar, 0, 0), 255)
        XCTAssertEqual(pixel(bar, 0, 19), 255)
        XCTAssertEqual(pixel(bar, 0, 20), 0)
        XCTAssertEqual(pixel(bar, 1, 10), 0)

        let cursorUnderline = try XCTUnwrap(face.render(codepoint: TerminalSpriteSpecial.cursorUnderline, widthCells: 1))
        XCTAssertEqual(cursorUnderline.contentHeight, 32)
        XCTAssertEqual(pixel(cursorUnderline, 8, 25), 0)
        XCTAssertEqual(pixel(cursorUnderline, 8, 26), 255)
        XCTAssertEqual(pixel(cursorUnderline, 8, 27), 255)
        XCTAssertEqual(pixel(cursorUnderline, 8, 28), 0)
    }

    func testCursorStyleResolutionMatchesGhostty() {
        var cursor = TerminalCursorState()
        XCTAssertFalse(cursor.passwordInput)
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 1, isFocused: true, blinkOn: true, preeditActive: false),
            .block
        )
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 0, isFocused: true, blinkOn: true, preeditActive: false),
            .bar
        )
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 2, isFocused: true, blinkOn: true, preeditActive: false),
            .underline
        )
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 3, isFocused: true, blinkOn: true, preeditActive: false),
            .blockHollow
        )
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 1, isFocused: true, blinkOn: false, preeditActive: false),
            .hidden
        )
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 1, isFocused: false, blinkOn: false, preeditActive: false),
            .blockHollow
        )

        cursor.visible = false
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 1, isFocused: true, blinkOn: true, preeditActive: false),
            .hidden
        )
        cursor.passwordInput = true
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 1, isFocused: true, blinkOn: true, preeditActive: false),
            .lock
        )
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 0, isFocused: false, blinkOn: false, preeditActive: false),
            .lock
        )
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 0, isFocused: true, blinkOn: true, preeditActive: true),
            .hidden
        )
        cursor.inViewport = false
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 0, isFocused: true, blinkOn: true, preeditActive: false),
            .hidden
        )
    }

    @MainActor
    func testPasswordInputTermiosSetsLockCursorInRenderState() throws {
        let session = GhosttySession(cols: 20, rows: 4, theme: .createDesign(light: false))
        defer { session.close() }
        let reader = TerminalRenderFrameReader(session: session)
        let plain = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertFalse(plain.cursor.passwordInput)

        session.startShell(command: "/bin/sh -c 'stty -echo; sleep 2'", workingDirectory: "/tmp")
        var meta: TerminalRenderMeta?
        let deadline = Date().addingTimeInterval(2.0)
        while Date() < deadline {
            meta = reader.readFrame { _, _ in }
            if meta?.cursor.passwordInput == true { break }
            Thread.sleep(forTimeInterval: 0.02)
        }
        let cursor = try XCTUnwrap(meta?.cursor)
        XCTAssertTrue(cursor.passwordInput)
        XCTAssertEqual(
            TerminalRenderer.resolveCursorStyle(cursor: cursor, terminalStyle: 1, isFocused: true, blinkOn: true, preeditActive: false),
            .lock
        )
    }
    func testHighlightStateChangedRowsSelectionAndSearch() {
        let base = TerminalHighlightState(
            selectionHash: 1,
            selectionRows: [2, 3],
            searchMatchCells: [1 * 65536 + 0, 2 * 65536 + 4],
            activeSearchCells: [2 * 65536 + 4]
        )
        XCTAssertEqual(TerminalHighlightState.changedRows(from: base, to: base), [])

        var moved = base
        moved.selectionHash = 2
        moved.selectionRows = [5, 6]
        XCTAssertEqual(TerminalHighlightState.changedRows(from: base, to: moved), [2, 3, 5, 6])

        var cleared = base
        cleared.selectionHash = 0
        cleared.selectionRows = []
        XCTAssertEqual(TerminalHighlightState.changedRows(from: base, to: cleared), [2, 3])

        var sameRowSelection = base
        sameRowSelection.selectionHash = 9
        sameRowSelection.selectionRows = [2, 3]
        XCTAssertEqual(TerminalHighlightState.changedRows(from: base, to: sameRowSelection), [2, 3])

        var searchMoved = base
        searchMoved.searchMatchCells = [1 * 65536 + 0, 7 * 65536 + 1]
        searchMoved.activeSearchCells = [7 * 65536 + 1]
        XCTAssertEqual(TerminalHighlightState.changedRows(from: base, to: searchMoved), [2, 7])

        var activeMoved = base
        activeMoved.activeSearchCells = [1 * 65536 + 0]
        XCTAssertEqual(TerminalHighlightState.changedRows(from: base, to: activeMoved), [1, 2])
    }

    @MainActor
    func testRenderMetaSelectionRowsTracksViewportAndScrollback() throws {
        let session = GhosttySession(cols: 20, rows: 4, theme: .createDesign(light: false))
        defer { session.close() }
        let reader = TerminalRenderFrameReader(session: session)
        session.feedVT("alpha\r\nbeta\r\ngamma\r\ndelta\r\n")

        session.setSelection(startCol: 0, startRow: 0, endCol: 2, endRow: 1)
        var meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertEqual(meta.selectionRows, [0, 1])

        session.setSelection(startCol: 0, startRow: 2, endCol: 2, endRow: 2)
        meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertEqual(meta.selectionRows, [2])

        session.clearSelection()
        meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertEqual(meta.selectionRows, [])

        var text = ""
        for index in 0..<20 {
            text += "line\(index)\r\n"
        }
        session.feedVT(text)
        session.scrollToTop()
        let offset = Int(session.scrollbarState()?.offset ?? 0)
        session.setSelectionScreen(startCol: 0, startRow: offset, endCol: 5, endRow: offset)
        meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertEqual(meta.selectionRows, [0])

        session.scrollToBottom()
        meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertEqual(meta.selectionRows, [])
        XCTAssertTrue(session.hasSelection)
    }
    func testBackgroundImageConfigParsing() {
        var config = GuiConfig()
        XCTAssertEqual(config.backgroundImageFit, "contain")
        XCTAssertEqual(config.backgroundImagePosition, "center")
        XCTAssertFalse(config.backgroundImageRepeat)

        config.applyText("""
        background-image = ~/Pictures/bg.png
        background-image-fit = cover
        background-image-position = bottom-right
        background-image-repeat = true
        """)
        XCTAssertEqual(config.backgroundImageFit, "cover")
        XCTAssertEqual(config.backgroundImagePosition, "bottom-right")
        XCTAssertTrue(config.backgroundImageRepeat)

        config.applyText("background-image-position = center-left\nbackground-image-repeat = false\n")
        XCTAssertEqual(config.backgroundImagePosition, "center-left")
        XCTAssertFalse(config.backgroundImageRepeat)

        config.applyText("background-image-position = nowhere\nbackground-image-repeat = maybe\n")
        XCTAssertEqual(config.backgroundImagePosition, "center")
        XCTAssertFalse(config.backgroundImageRepeat)

        for position in [
            "top-left", "top-center", "top-right",
            "center-left", "center", "center-right",
            "bottom-left", "bottom-center", "bottom-right"
        ] {
            config.applyText("background-image-position = \(position)\n")
            XCTAssertEqual(config.backgroundImagePosition, position)
        }
    }

    func testBackgroundImageLayoutMatchesGhosttyFitAndPosition() throws {
        let viewport = CGSize(width: 200, height: 200)
        let image = CGSize(width: 100, height: 50)

        let contain = try XCTUnwrap(TerminalBackgroundLayout.make(
            viewport: viewport, image: image, fit: "contain", position: "center"
        ))
        XCTAssertEqual(contain.offsetX, 0, accuracy: 0.001)
        XCTAssertEqual(contain.offsetY, 50, accuracy: 0.001)
        XCTAssertEqual(contain.scaleX, 0.5, accuracy: 0.001)
        XCTAssertEqual(contain.scaleY, 0.5, accuracy: 0.001)

        let cover = try XCTUnwrap(TerminalBackgroundLayout.make(
            viewport: viewport, image: image, fit: "cover", position: "center"
        ))
        XCTAssertEqual(cover.offsetX, -100, accuracy: 0.001)
        XCTAssertEqual(cover.offsetY, 0, accuracy: 0.001)
        XCTAssertEqual(cover.scaleX, 0.25, accuracy: 0.001)
        XCTAssertEqual(cover.scaleY, 0.25, accuracy: 0.001)

        let stretch = try XCTUnwrap(TerminalBackgroundLayout.make(
            viewport: viewport, image: image, fit: "stretch", position: "center"
        ))
        XCTAssertEqual(stretch.offsetX, 0, accuracy: 0.001)
        XCTAssertEqual(stretch.offsetY, 0, accuracy: 0.001)
        XCTAssertEqual(stretch.scaleX, 0.5, accuracy: 0.001)
        XCTAssertEqual(stretch.scaleY, 0.25, accuracy: 0.001)

        let none = try XCTUnwrap(TerminalBackgroundLayout.make(
            viewport: viewport, image: image, fit: "none", position: "center"
        ))
        XCTAssertEqual(none.offsetX, 50, accuracy: 0.001)
        XCTAssertEqual(none.offsetY, 75, accuracy: 0.001)
        XCTAssertEqual(none.scaleX, 1, accuracy: 0.001)
        XCTAssertEqual(none.scaleY, 1, accuracy: 0.001)

        let square = CGSize(width: 50, height: 50)
        let cases: [(String, Float, Float)] = [
            ("top-left", 0, 0),
            ("top-center", 75, 0),
            ("top-right", 150, 0),
            ("center-left", 0, 75),
            ("center", 75, 75),
            ("center-right", 150, 75),
            ("bottom-left", 0, 150),
            ("bottom-center", 75, 150),
            ("bottom-right", 150, 150)
        ]
        for (position, x, y) in cases {
            let layout = try XCTUnwrap(TerminalBackgroundLayout.make(
                viewport: viewport, image: square, fit: "none", position: position
            ))
            XCTAssertEqual(layout.offsetX, x, accuracy: 0.001, position)
            XCTAssertEqual(layout.offsetY, y, accuracy: 0.001, position)
        }

        XCTAssertNil(TerminalBackgroundLayout.make(
            viewport: .zero, image: image, fit: "contain", position: "center"
        ))
        XCTAssertNil(TerminalBackgroundLayout.make(
            viewport: viewport, image: .zero, fit: "contain", position: "center"
        ))
    }

    func testBackgroundImageDecoderPreservesTopDownPixels() throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-bg-image-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: temp) }

        // 2x2 PNG: red green on the top row, blue white on the bottom row.
        let raw: [UInt8] = [
            255, 0, 0, 255, 0, 255, 0, 255,
            0, 0, 255, 255, 255, 255, 255, 255
        ]
        let provider = try XCTUnwrap(CGDataProvider(data: Data(raw) as CFData))
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
        let cgImage = try XCTUnwrap(CGImage(
            width: 2,
            height: 2,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: 8,
            space: space,
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        ))
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(
            temp as CFURL, "public.png" as CFString, 1, nil
        ))
        CGImageDestinationAddImage(destination, cgImage, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))

        let decoded = try XCTUnwrap(TerminalBackgroundImageLoader.decode(atPath: temp.path))
        XCTAssertEqual(decoded.width, 2)
        XCTAssertEqual(decoded.height, 2)
        XCTAssertEqual(decoded.key, temp.path)
        let bytes = [UInt8](decoded.pixels)
        XCTAssertEqual(Array(bytes[0..<4]), [255, 0, 0, 255])
        XCTAssertEqual(Array(bytes[4..<8]), [0, 255, 0, 255])
        XCTAssertEqual(Array(bytes[8..<12]), [0, 0, 255, 255])
        XCTAssertEqual(Array(bytes[12..<16]), [255, 255, 255, 255])

        XCTAssertNil(TerminalBackgroundImageLoader.decode(atPath: "/nonexistent/gui-bg.png"))
        XCTAssertEqual(TerminalBackgroundImageLoader.resolvePath("   "), "")
        XCTAssertEqual(
            TerminalBackgroundImageLoader.resolvePath("~/bg.png"),
            (NSString(string: "~/bg.png")).expandingTildeInPath
        )
        XCTAssertEqual(
            TerminalBackgroundImageLoader.resolvePath("bg.png"),
            GuiConfig.configFileURL.deletingLastPathComponent().appendingPathComponent("bg.png").path
        )
    }

    func testAccessibilityTextLineStringAndSelectionRanges() {
        let content = "abc\ndef\nghi"
        XCTAssertEqual(TerminalAccessibilityText.line(for: 0, in: content), 0)
        XCTAssertEqual(TerminalAccessibilityText.line(for: 3, in: content), 0)
        XCTAssertEqual(TerminalAccessibilityText.line(for: 4, in: content), 1)
        XCTAssertEqual(TerminalAccessibilityText.line(for: 8, in: content), 2)
        XCTAssertEqual(TerminalAccessibilityText.line(for: 999, in: content), 2)
        XCTAssertEqual(TerminalAccessibilityText.line(for: -5, in: content), 0)

        XCTAssertEqual(
            TerminalAccessibilityText.string(for: NSRange(location: 4, length: 3), in: content),
            "def"
        )
        XCTAssertEqual(
            TerminalAccessibilityText.string(for: NSRange(location: 0, length: 3), in: content),
            "abc"
        )
        XCTAssertNil(TerminalAccessibilityText.string(for: NSRange(location: 100, length: 1), in: content))
        XCTAssertNil(TerminalAccessibilityText.string(for: NSRange(location: 0, length: 100), in: content))
        XCTAssertNil(TerminalAccessibilityText.string(for: NSRange(location: NSNotFound, length: 0), in: content))

        let screen = "hello world\nsecond line\n"
        XCTAssertEqual(
            TerminalAccessibilityText.selectedRange(in: screen, selectedText: "world"),
            NSRange(location: 6, length: 5)
        )
        XCTAssertEqual(
            TerminalAccessibilityText.selectedRange(in: screen, selectedText: "world\nsecond"),
            NSRange(location: 6, length: 12)
        )
        XCTAssertEqual(
            TerminalAccessibilityText.selectedRange(in: screen, selectedText: nil),
            NSRange(location: 0, length: 0)
        )
        XCTAssertEqual(
            TerminalAccessibilityText.selectedRange(in: screen, selectedText: ""),
            NSRange(location: 0, length: 0)
        )
        XCTAssertEqual(
            TerminalAccessibilityText.selectedRange(in: screen, selectedText: "not here"),
            NSRange(location: 0, length: 0)
        )
        XCTAssertEqual(
            TerminalAccessibilityText.selectedRange(in: screen, selectedText: "world\n"),
            NSRange(location: 6, length: 6)
        )
    }

    @MainActor
    func testTerminalViewAccessibilityExposesScreenAndSelection() throws {
        let config = GuiConfig()
        let theme = TerminalTheme.createDesign(light: false)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: theme)
        let pane = TerminalPaneModel(config: config, theme: theme, command: "/bin/cat", workingDirectory: "/tmp")
        defer { pane.close() }
        let view = TerminalNSView(pane: pane, config: config, tokens: tokens)
        pane.session.feedVT("hello world\r\nsecond line\r\n")

        XCTAssertTrue(view.isAccessibilityElement())
        XCTAssertEqual(view.accessibilityRole(), .textArea)
        XCTAssertEqual(view.accessibilityRoleDescription(), "terminal")
        XCTAssertEqual(view.accessibilityHelp(), "Terminal content area")
        XCTAssertEqual(view.accessibilityTitle(), pane.title)

        let screen = try XCTUnwrap(view.accessibilityValue() as? String)
        XCTAssertTrue(screen.contains("hello world"))
        XCTAssertTrue(screen.contains("second line"))
        XCTAssertEqual(view.accessibilityNumberOfCharacters(), screen.count)
        XCTAssertEqual(view.accessibilityVisibleCharacterRange(), NSRange(location: 0, length: screen.count))
        XCTAssertEqual(view.accessibilityLine(for: 0), 0)

        let textRange = try XCTUnwrap(screen.range(of: "second line"))
        let location = screen.distance(from: screen.startIndex, to: textRange.lowerBound)
        let range = NSRange(location: location, length: "second line".utf16.count)
        XCTAssertEqual(view.accessibilityString(for: range), "second line")
        let attributed = try XCTUnwrap(view.accessibilityAttributedString(for: range))
        XCTAssertEqual(attributed.string, "second line")
        XCTAssertNotNil(attributed.attribute(.font, at: 0, effectiveRange: nil))

        pane.session.setSelection(startCol: 0, startRow: 0, endCol: 4, endRow: 0)
        XCTAssertEqual(view.accessibilitySelectedText(), "hello")
        let selected = view.accessibilitySelectedTextRange()
        XCTAssertEqual(selected, NSRange(location: 0, length: 5))
        XCTAssertEqual(view.accessibilityString(for: selected), "hello")
        let substring = try XCTUnwrap(view.attributedSubstring(
            forProposedRange: NSRange(location: 0, length: 5),
            actualRange: nil
        ))
        XCTAssertEqual(substring.string, "hello")
        XCTAssertNotNil(substring.attribute(.font, at: 0, effectiveRange: nil))
        XCTAssertNil(view.attributedSubstring(
            forProposedRange: NSRange(location: 0, length: 0),
            actualRange: nil
        ))

        pane.session.clearSelection()
        XCTAssertNil(view.accessibilitySelectedText())
        XCTAssertEqual(view.accessibilitySelectedTextRange(), NSRange(location: 0, length: 0))
        XCTAssertNil(view.attributedSubstring(
            forProposedRange: NSRange(location: 0, length: 5),
            actualRange: nil
        ))
    }

    func testFontThickenAndCodepointMapConfigParsing() {
        var config = GuiConfig()
        config.applyText("""
        font-thicken = true
        font-thicken-strength = 128
        font-codepoint-map = U+2500=Menlo
        font-codepoint-map = U+0001 - U+0005=Verdana
        font-codepoint-map = U+0006-U+0009, U+ABCD = "Courier New"
        font-codepoint-map = U+0041-U+005A=Menlo
        font-codepoint-map = U+0041=PingFang SC
        font-codepoint-map = no equals sign
        font-codepoint-map = U+0020-U+0010=Bad
        font-codepoint-map = 0041=Menlo
        """)
        XCTAssertTrue(config.fontThicken)
        XCTAssertEqual(config.fontThickenStrength, 128)
        XCTAssertEqual(config.fontCodepointMap, [
            FontCodepointMapEntry(lower: 0x2500, upper: 0x2500, family: "Menlo"),
            FontCodepointMapEntry(lower: 0x0001, upper: 0x0005, family: "Verdana"),
            FontCodepointMapEntry(lower: 0x0006, upper: 0x0009, family: "Courier New"),
            FontCodepointMapEntry(lower: 0xABCD, upper: 0xABCD, family: "Courier New"),
            FontCodepointMapEntry(lower: 0x0041, upper: 0x005A, family: "Menlo"),
            FontCodepointMapEntry(lower: 0x0041, upper: 0x0041, family: "PingFang SC"),
        ])
        XCTAssertEqual(FontCodepointMapParser.family(for: 0x0041, in: config.fontCodepointMap), "PingFang SC")
        XCTAssertEqual(FontCodepointMapParser.family(for: 0x0042, in: config.fontCodepointMap), "Menlo")
        XCTAssertEqual(FontCodepointMapParser.family(for: 0x0005, in: config.fontCodepointMap), "Verdana")
        XCTAssertEqual(FontCodepointMapParser.family(for: 0xABCD, in: config.fontCodepointMap), "Courier New")
        XCTAssertNil(FontCodepointMapParser.family(for: 0x0099, in: config.fontCodepointMap))

        var strength = GuiConfig()
        strength.applyText("font-thicken-strength = 300\nfont-thicken-strength = -1\nfont-thicken-strength = 0")
        XCTAssertEqual(strength.fontThickenStrength, 0)
        XCTAssertFalse(strength.fontThicken)

        var invalidStrength = GuiConfig()
        invalidStrength.applyText("font-thicken-strength = 42\nfont-thicken-strength = 999")
        XCTAssertEqual(invalidStrength.fontThickenStrength, 42)
    }

    func testFontSetSignatureTracksThickenAndCodepointMap() {
        var base = GuiConfig()
        base.applyText("font-family = Menlo")
        let baseKey = TerminalFontSet.signature(config: base, fontSize: 13, scale: 2)

        var thick = base
        thick.fontThicken = true
        let thickKey = TerminalFontSet.signature(config: thick, fontSize: 13, scale: 2)
        XCTAssertNotEqual(baseKey, thickKey)

        var strong = thick
        strong.fontThickenStrength = 200
        XCTAssertNotEqual(thickKey, TerminalFontSet.signature(config: strong, fontSize: 13, scale: 2))

        var mapped = base
        mapped.fontCodepointMap = [FontCodepointMapEntry(lower: 0x41, upper: 0x41, family: "Menlo")]
        let mappedKey = TerminalFontSet.signature(config: mapped, fontSize: 13, scale: 2)
        XCTAssertNotEqual(baseKey, mappedKey)

        var otherFamily = mapped
        otherFamily.fontCodepointMap = [FontCodepointMapEntry(lower: 0x41, upper: 0x41, family: "PingFang SC")]
        XCTAssertNotEqual(mappedKey, TerminalFontSet.signature(config: otherFamily, fontSize: 13, scale: 2))

        var range = mapped
        range.fontCodepointMap = [FontCodepointMapEntry(lower: 0x41, upper: 0x5A, family: "Menlo")]
        XCTAssertNotEqual(mappedKey, TerminalFontSet.signature(config: range, fontSize: 13, scale: 2))

        var first = base
        first.fontCodepointMap = [
            FontCodepointMapEntry(lower: 0x41, upper: 0x41, family: "Menlo"),
            FontCodepointMapEntry(lower: 0x41, upper: 0x41, family: "PingFang SC"),
        ]
        var second = base
        second.fontCodepointMap = Array(first.fontCodepointMap.reversed())
        XCTAssertNotEqual(
            TerminalFontSet.signature(config: first, fontSize: 13, scale: 2),
            TerminalFontSet.signature(config: second, fontSize: 13, scale: 2)
        )
    }

    func testFontThickenStrengthChangesRasterizedGlyphs() throws {
        var plain = GuiConfig()
        plain.applyText("font-family = Menlo")
        var thick = plain
        thick.applyText("font-thicken = true")
        var light = thick
        light.fontThickenStrength = 64

        func raster(_ config: GuiConfig) throws -> (TerminalTextShaper, RasterGlyph) {
            let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
            let shaper = TerminalTextShaper(fonts: fonts)
            let shaped = shaper.shape(cells: [
                TerminalShapeCell(col: 0, text: "H", width: 1),
            ], variant: .regular)
            let glyph = try XCTUnwrap(shaped.first)
            let raster = try XCTUnwrap(shaper.rasterGlyph(fontID: glyph.fontID, glyphID: glyph.glyphID))
            return (shaper, raster)
        }
        func maxAlpha(_ shaper: TerminalTextShaper, _ raster: RasterGlyph) -> UInt8 {
            let atlas = shaper.grayAtlas
            var result: UInt8 = 0
            for row in 0..<raster.height {
                let base = (raster.y + row) * atlas.bytesPerRow + raster.x
                for col in 0..<raster.width {
                    result = max(result, atlas.data[base + col])
                }
            }
            return result
        }

        let (plainShaper, plainRaster) = try raster(plain)
        let (thickShaper, thickRaster) = try raster(thick)
        let (lightShaper, lightRaster) = try raster(light)
        XCTAssertFalse(plainRaster.empty)
        XCTAssertFalse(thickRaster.empty)
        XCTAssertFalse(lightRaster.empty)
        XCTAssertEqual(thickRaster.width, plainRaster.width + 2)
        XCTAssertEqual(thickRaster.height, plainRaster.height + 2)
        XCTAssertEqual(thickRaster.left, plainRaster.left - 1)
        XCTAssertEqual(thickRaster.top, plainRaster.top - 1)

        let plainMax = maxAlpha(plainShaper, plainRaster)
        let thickMax = maxAlpha(thickShaper, thickRaster)
        let lightMax = maxAlpha(lightShaper, lightRaster)
        XCTAssertGreaterThan(plainMax, 0)
        XCTAssertGreaterThan(thickMax, 0)
        XCTAssertGreaterThan(thickMax, lightMax)
        XCTAssertLessThanOrEqual(lightMax, 65)
    }

    func testCodepointMapSelectsMappedFamilyAndOverridesSprites() throws {
        guard TerminalFontSet.findFamilyFont(family: "Menlo", size: 26, bold: false, italic: false) != nil,
              TerminalFontSet.findFamilyFont(family: "PingFang SC", size: 26, bold: false, italic: false) != nil
        else {
            throw XCTSkip("Menlo or PingFang SC is not available")
        }

        var config = GuiConfig()
        config.applyText("""
        font-family = Menlo
        font-codepoint-map = U+0041=PingFang SC
        """)
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let primary = try XCTUnwrap(fonts.collection.resolve(text: "A", variant: .regular))
        XCTAssertTrue(primary.key.contains("Menlo"), "expected primary Menlo, got \(primary.key)")
        let override = try XCTUnwrap(fonts.collection.resolveCodepointOverride(text: "A"))
        XCTAssertTrue(override.key.contains("PingFang"), "expected mapped PingFang, got \(override.key)")
        let cached = try XCTUnwrap(fonts.collection.resolveCodepointOverride(text: "A"))
        XCTAssertEqual(override.key, cached.key)
        XCTAssertNil(fonts.collection.resolveCodepointOverride(text: "B"))

        let shaper = TerminalTextShaper(fonts: fonts)
        let shaped = shaper.shape(cells: [
            TerminalShapeCell(col: 0, text: "A", width: 1),
            TerminalShapeCell(col: 1, text: "B", width: 1),
        ], variant: .regular)
        XCTAssertEqual(shaped.count, 2)
        XCTAssertNotEqual(shaped[0].fontID, shaped[1].fontID)

        // Later entries win for overlapping ranges.
        var laterWins = GuiConfig()
        laterWins.applyText("""
        font-family = Menlo
        font-codepoint-map = U+0041=PingFang SC
        font-codepoint-map = U+0041=Menlo
        """)
        let laterFonts = TerminalFontSet(config: laterWins, fontSize: 13, scale: 2)
        let later = try XCTUnwrap(laterFonts.collection.resolveCodepointOverride(text: "A"))
        XCTAssertTrue(later.key.contains("Menlo"), "expected last entry Menlo, got \(later.key)")

        // Missing families fall through to the normal face.
        var missing = GuiConfig()
        missing.applyText("""
        font-family = Menlo
        font-codepoint-map = U+0041=No Such Terminal Family 999
        """)
        let missingFonts = TerminalFontSet(config: missing, fontSize: 13, scale: 2)
        XCTAssertNil(missingFonts.collection.resolveCodepointOverride(text: "A"))
        let missingResolved = try XCTUnwrap(missingFonts.collection.resolve(text: "A", variant: .regular))
        XCTAssertTrue(missingResolved.key.contains("Menlo"))

        // A mapped codepoint beats the built-in sprite face when the mapped
        // family covers it (box drawing is a sprite by default).
        let box = TerminalShapeCell(col: 0, text: "─", width: 1)
        let spriteShape = TerminalTextShaper(fonts: fonts).shape(cells: [box], variant: .regular)
        XCTAssertNotNil(spriteShape.first?.sprite)
        if let boxFace = fonts.collection.resolve(text: "─", variant: .regular), boxFace.key.contains("Menlo") {
            var mapped = config
            mapped.fontCodepointMap.append(FontCodepointMapEntry(lower: 0x2500, upper: 0x2500, family: "Menlo"))
            let mappedFonts = TerminalFontSet(config: mapped, fontSize: 13, scale: 2)
            let mappedShape = TerminalTextShaper(fonts: mappedFonts).shape(cells: [box], variant: .regular)
            XCTAssertEqual(mappedShape.count, 1)
            XCTAssertNil(mappedShape[0].sprite)
            XCTAssertGreaterThanOrEqual(mappedShape[0].fontID, 0)
            XCTAssertNotEqual(mappedShape[0].glyphID, 0)
        }
    }

    func testWindowPaddingColorConfigParsing() {
        var config = GuiConfig()
        XCTAssertEqual(config.windowPaddingColor, .background)

        config.applyText("window-padding-color = extend")
        XCTAssertEqual(config.windowPaddingColor, .extend)
        XCTAssertEqual(config.rawValues["window-padding-color"], "extend")

        config.applyText("window-padding-color = extend-always")
        XCTAssertEqual(config.windowPaddingColor, .extendAlways)

        config.applyText("window-padding-color = bogus")
        XCTAssertEqual(config.windowPaddingColor, .extendAlways)

        config.applyText("window-padding-color = background")
        XCTAssertEqual(config.windowPaddingColor, .background)
    }

    func testPaddingExtensionRowNeverExtendBgHeuristics() {
        let defaultBg = Rgb(1, 2, 3)
        let coloredBg = Rgb(200, 30, 40)
        func cell(_ text: String, _ col: Int, bg: Rgb?) -> TerminalCell {
            TerminalCell(
                text: text,
                col: col,
                width: 1,
                fg: Rgb(255, 255, 255),
                bg: bg,
                underlineColor: nil,
                bold: false,
                italic: false,
                faint: false,
                strikethrough: false,
                overline: false,
                invisible: false,
                underlineStyle: 0,
                selected: false,
                fgExplicit: false
            )
        }

        let full = (0..<4).map { cell("x", $0, bg: coloredBg) }
        XCTAssertFalse(TerminalPaddingExtension.rowNeverExtendBg(cells: full, cols: 4, defaultBg: defaultBg))

        // An omitted cell is a default-background cell.
        XCTAssertTrue(TerminalPaddingExtension.rowNeverExtendBg(
            cells: Array(full.prefix(3)),
            cols: 4,
            defaultBg: defaultBg
        ))

        var missingBg = full
        missingBg[2].bg = nil
        XCTAssertTrue(TerminalPaddingExtension.rowNeverExtendBg(cells: missingBg, cols: 4, defaultBg: defaultBg))

        var matchesDefault = full
        matchesDefault[2].bg = defaultBg
        XCTAssertTrue(TerminalPaddingExtension.rowNeverExtendBg(
            cells: matchesDefault,
            cols: 4,
            defaultBg: defaultBg
        ))

        for codepoint: UInt32 in [0xE0B0, 0xE0C8, 0xE0CA, 0xE0CC, 0xE0D2, 0xE0D4] {
            var powerline = full
            powerline[1].text = String(UnicodeScalar(codepoint)!)
            XCTAssertTrue(
                TerminalPaddingExtension.rowNeverExtendBg(cells: powerline, cols: 4, defaultBg: defaultBg),
                "U+\(String(codepoint, radix: 16)) should disable vertical extension"
            )
        }
        for codepoint: UInt32 in [0xE0AF, 0xE0C9, 0xE0CB, 0xE0D3, 0xE0D5] {
            var other = full
            other[1].text = String(UnicodeScalar(codepoint)!)
            XCTAssertFalse(
                TerminalPaddingExtension.rowNeverExtendBg(cells: other, cols: 4, defaultBg: defaultBg),
                "U+\(String(codepoint, radix: 16)) is not a powerline glyph"
            )
        }
    }

    func testPaddingExtensionGeometryHonorsModeAndHeuristics() {
        let allColor: (Int, Int) -> UInt32? = { row, col in
            0x01000000 | UInt32(row * 16 + col)
        }
        func make(
            mode: WindowPaddingColorMode,
            topNever: Bool = false,
            bottomNever: Bool = false,
            colorAt: @escaping (Int, Int) -> UInt32? = { row, col in
                0x01000000 | UInt32(row * 16 + col)
            }
        ) -> [TerminalPaddingRect] {
            TerminalPaddingExtension.makeRects(
                viewportWidth: 100,
                viewportHeight: 80,
                originX: 10,
                originY: 6,
                cols: 4,
                rows: 3,
                cellW: 20,
                cellH: 20,
                mode: mode,
                topNeverExtend: topNever,
                bottomNeverExtend: bottomNever,
                colorAt: colorAt
            )
        }

        XCTAssertTrue(make(mode: .background).isEmpty)

        let extend = make(mode: .extend, topNever: false, bottomNever: true)
        XCTAssertEqual(extend.count, 12)
        XCTAssertTrue(extend.contains(TerminalPaddingRect(x: 0, y: 6, width: 10, height: 20, color: 0x01000000)))
        XCTAssertTrue(extend.contains(TerminalPaddingRect(x: 90, y: 6, width: 10, height: 20, color: 0x01000003)))
        XCTAssertTrue(extend.contains(TerminalPaddingRect(x: 30, y: 0, width: 20, height: 6, color: 0x01000001)))
        XCTAssertTrue(extend.contains(TerminalPaddingRect(x: 0, y: 0, width: 10, height: 6, color: 0x01000000)))
        XCTAssertTrue(extend.contains(TerminalPaddingRect(x: 90, y: 0, width: 10, height: 6, color: 0x01000003)))
        XCTAssertFalse(extend.contains { $0.y >= 66 })

        let extendBottom = make(mode: .extend, topNever: true, bottomNever: false)
        XCTAssertEqual(extendBottom.count, 12)
        XCTAssertFalse(extendBottom.contains { $0.y < 6 })
        XCTAssertTrue(extendBottom.contains(TerminalPaddingRect(x: 30, y: 66, width: 20, height: 14, color: 0x01000021)))
        XCTAssertTrue(extendBottom.contains(TerminalPaddingRect(x: 0, y: 66, width: 10, height: 14, color: 0x01000020)))

        let always = make(mode: .extendAlways, topNever: true, bottomNever: true)
        XCTAssertEqual(always.count, 18)
        XCTAssertTrue(always.contains(TerminalPaddingRect(x: 10, y: 0, width: 20, height: 6, color: 0x01000000)))
        XCTAssertTrue(always.contains(TerminalPaddingRect(x: 90, y: 66, width: 10, height: 14, color: 0x01000023)))

        let sparse = make(mode: .extend, topNever: false, bottomNever: true) { row, col in
            if row == 0 && col == 0 { return nil }
            return allColor(row, col)
        }
        XCTAssertEqual(sparse.count, 9)
        XCTAssertFalse(sparse.contains(TerminalPaddingRect(x: 0, y: 6, width: 10, height: 20, color: 0x01000000)))
        XCTAssertFalse(sparse.contains(TerminalPaddingRect(x: 10, y: 0, width: 20, height: 6, color: 0x01000000)))
        XCTAssertFalse(sparse.contains(TerminalPaddingRect(x: 0, y: 0, width: 10, height: 6, color: 0x01000000)))
        XCTAssertTrue(sparse.contains(TerminalPaddingRect(x: 90, y: 0, width: 10, height: 6, color: 0x01000003)))
    }

    func testAlphaBlendingAndColorspaceConfigParsing() {
        var config = GuiConfig()
        XCTAssertEqual(config.alphaBlending, .native)
        XCTAssertEqual(config.windowColorspace, .srgb)
        XCTAssertFalse(config.alphaBlending.isLinear)
        XCTAssertFalse(config.alphaBlending.isCorrected)

        config.applyText("""
        alpha-blending = linear
        window-colorspace = display-p3
        """)
        XCTAssertEqual(config.alphaBlending, .linear)
        XCTAssertTrue(config.alphaBlending.isLinear)
        XCTAssertFalse(config.alphaBlending.isCorrected)
        XCTAssertEqual(config.windowColorspace, .displayP3)

        config.applyText("""
        alpha-blending = linear-corrected
        window-colorspace = srgb
        """)
        XCTAssertEqual(config.alphaBlending, .linearCorrected)
        XCTAssertTrue(config.alphaBlending.isLinear)
        XCTAssertTrue(config.alphaBlending.isCorrected)
        XCTAssertEqual(config.windowColorspace, .srgb)

        config.applyText("""
        alpha-blending = bogus
        window-colorspace = nonsense
        """)
        XCTAssertEqual(config.alphaBlending, .linearCorrected)
        XCTAssertEqual(config.windowColorspace, .srgb)
        XCTAssertEqual(config.rawValues["alpha-blending"], "bogus")
    }

    func testRendererColorFlagsAndPixelFormats() {
        XCTAssertEqual(TerminalRenderer.colorFlags(alphaBlending: .native, colorspace: .srgb), 0)
        XCTAssertEqual(TerminalRenderer.colorFlags(alphaBlending: .native, colorspace: .displayP3), 1)
        XCTAssertEqual(TerminalRenderer.colorFlags(alphaBlending: .linear, colorspace: .srgb), 2)
        XCTAssertEqual(TerminalRenderer.colorFlags(alphaBlending: .linearCorrected, colorspace: .srgb), 6)
        XCTAssertEqual(TerminalRenderer.colorFlags(alphaBlending: .linearCorrected, colorspace: .displayP3), 7)
        XCTAssertEqual(TerminalRenderer.outputPixelFormat(for: .native), .bgra8Unorm)
        XCTAssertEqual(TerminalRenderer.outputPixelFormat(for: .linear), .bgra8Unorm_srgb)
        XCTAssertEqual(TerminalRenderer.outputPixelFormat(for: .linearCorrected), .bgra8Unorm_srgb)
    }

    func testColorManagementMatchesGhosttyConversions() {
        // Apple-style native blending converts sRGB colors to Display P3.
        let white = TerminalColorManagement.srgbToDisplayP3Linear(.init(r: 1, g: 1, b: 1))
        XCTAssertEqual(white.r, 1.0, accuracy: 0.001)
        XCTAssertEqual(white.g, 1.0, accuracy: 0.001)
        XCTAssertEqual(white.b, 1.0, accuracy: 0.001)

        let red = TerminalColorManagement.srgbToDisplayP3Linear(.init(r: 1, g: 0, b: 0))
        XCTAssertEqual(red.r, 0.8225454, accuracy: 1e-5)
        XCTAssertEqual(red.g, 0.03317595, accuracy: 1e-5)
        XCTAssertEqual(red.b, 0.01714950, accuracy: 1e-5)

        // sRGB #FF0000 encoded in Display P3 is approximately (234, 51, 35).
        let native = TerminalColorManagement.loadColor(
            r: 255, g: 0, b: 0, a: 255, displayP3: false, linearBlending: false
        )
        XCTAssertEqual(native.r, 234.0 / 255.0, accuracy: 0.6 / 255.0)
        XCTAssertEqual(native.g, 51.0 / 255.0, accuracy: 0.6 / 255.0)
        XCTAssertEqual(native.b, 35.4 / 255.0, accuracy: 0.8 / 255.0)

        // A Display P3 color is passed through unchanged in native blending.
        let p3 = TerminalColorManagement.loadColor(
            r: 255, g: 0, b: 0, a: 255, displayP3: true, linearBlending: false
        )
        XCTAssertEqual(p3.r, 1.0, accuracy: 1e-9)
        XCTAssertEqual(p3.g, 0.0, accuracy: 1e-9)
        XCTAssertEqual(p3.b, 0.0, accuracy: 1e-9)

        // Linear blending returns linear premultiplied colors.
        let linear = TerminalColorManagement.loadColor(
            r: 255, g: 0, b: 0, a: 128, displayP3: false, linearBlending: true
        )
        XCTAssertEqual(linear.r, 0.82254540 * 128.0 / 255.0, accuracy: 1e-5)
        XCTAssertEqual(linear.g, 0.03317595 * 128.0 / 255.0, accuracy: 1e-5)
        XCTAssertEqual(linear.a, 128.0 / 255.0, accuracy: 1e-9)

        // Native blending keeps gamma encoding and premultiplies alpha.
        let encoded = TerminalColorManagement.loadColor(
            r: 255, g: 0, b: 0, a: 128, displayP3: false, linearBlending: false
        )
        XCTAssertEqual(encoded.r, native.r * 128.0 / 255.0, accuracy: 1e-6)
        XCTAssertEqual(encoded.a, 128.0 / 255.0, accuracy: 1e-9)
    }

    func testLinearBlendingGrayscaleCorrectionMatchesGammaBlend() {
        // Mid coverage white-on-black under gamma blending is 50% gray,
        // which is linearize(0.5) in linear light.
        let correction = TerminalColorManagement.correctedCoverage(
            fgLinear: 1.0, bgLinear: 0.0, coverage: 0.5
        )
        XCTAssertEqual(correction, TerminalColorManagement.linearize(0.5), accuracy: 1e-6)
        XCTAssertEqual(
            TerminalColorManagement.correctedCoverage(fgLinear: 0.9, bgLinear: 0.1, coverage: 0.0),
            0.0,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            TerminalColorManagement.correctedCoverage(fgLinear: 0.9, bgLinear: 0.1, coverage: 1.0),
            1.0,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            TerminalColorManagement.correctedCoverage(fgLinear: 0.5, bgLinear: 0.5, coverage: 0.3),
            0.3,
            accuracy: 1e-9
        )
    }

    @MainActor
    func testMetalRendererPipelinesCompileForAllBlendingModes() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        for blending in AlphaBlending.allCases {
            XCTAssertNotNil(
                TerminalRenderer.make(initialBlending: blending),
                "runtime-compiled Metal shaders must build for \(blending.rawValue)"
            )
        }
    }

    func testLinkDetectorMapsUrlToCells() throws {
        let line = "see https://example.com now"
        let cells = line.map { String($0) }
        let match = try XCTUnwrap(TerminalLinkDetector.urlMatch(cells: cells, row: 2, hoverCol: 10))
        XCTAssertTrue(match.url.contains("example.com"))
        let expected = Set((4...22).map { 2 * 65536 + $0 })
        XCTAssertEqual(match.cells, expected)
        XCTAssertNil(TerminalLinkDetector.urlMatch(cells: cells, row: 2, hoverCol: 0))
        XCTAssertNil(TerminalLinkDetector.urlMatch(cells: cells, row: 2, hoverCol: 25))

        // A wide grapheme cell occupies multiple UTF-16 units; the mapping
        // still lands on cell columns.
        let wideLine = ["a", "中", " ", "h", "t", "t", "p", "s", ":", "/", "/", "x", ".", "c", "o"]
        let wideMatch = try XCTUnwrap(TerminalLinkDetector.urlMatch(cells: wideLine, row: 0, hoverCol: 12))
        XCTAssertTrue(wideMatch.url.contains("x.co"))
        XCTAssertTrue(wideMatch.cells.contains(0 * 65536 + 3))
        XCTAssertFalse(wideMatch.cells.contains(0 * 65536 + 0))
    }

    @MainActor
    func testHyperlinkRangeReturnsLinkedCellsAcrossRows() throws {
        let session = GhosttySession(cols: 8, rows: 4, theme: .createDesign(light: false))
        defer { session.close() }
        session.feedVT("\u{1b}]8;;https://example.com\u{1b}\\0123456789\u{1b}]8;;\u{1b}\\")
        let range = try XCTUnwrap(session.hyperlinkRange(col: 3, row: 0))
        XCTAssertEqual(range.uri, "https://example.com")
        var expected = Set((0..<8).map { $0 })
        expected.insert(65536 + 0)
        expected.insert(65536 + 1)
        XCTAssertEqual(range.cells, expected)
        XCTAssertNil(session.hyperlinkRange(col: 7, row: 2))

        // A second link keeps its own cell set.
        session.feedVT("\r\n\u{1b}]8;;https://other.test\u{1b}\\/x\u{1b}]8;;\u{1b}\\")
        let other = try XCTUnwrap(session.hyperlinkRange(col: 0, row: 2))
        XCTAssertEqual(other.uri, "https://other.test")
        XCTAssertEqual(other.cells, Set([2 * 65536 + 0, 2 * 65536 + 1]))
    }

    func testHighlightStateChangedRowsIncludesLinkCells() {
        var base = TerminalHighlightState()
        base.linkCells = [2 * 65536 + 1, 2 * 65536 + 4]
        var moved = base
        moved.linkCells = [5 * 65536 + 0]
        XCTAssertEqual(TerminalHighlightState.changedRows(from: base, to: moved), [2, 5])
        XCTAssertEqual(TerminalHighlightState.changedRows(from: base, to: base), [])
    }

    func testLinkUnderlineStyleMatchesGhostty() {
        XCTAssertEqual(TerminalRenderer.linkUnderlineStyle(existing: 0), 1)
        XCTAssertEqual(TerminalRenderer.linkUnderlineStyle(existing: 1), 2)
        XCTAssertEqual(TerminalRenderer.linkUnderlineStyle(existing: 2), 1)
        XCTAssertEqual(TerminalRenderer.linkUnderlineStyle(existing: 3), 1)
        XCTAssertEqual(TerminalRenderer.linkUnderlineStyle(existing: 4), 1)
        XCTAssertEqual(TerminalRenderer.linkUnderlineStyle(existing: 5), 1)
    }

    func testWidePasswordLockCursorUsesTwoCellSpanAndConstraint() throws {
        func cell(col: Int, width: Int) -> TerminalCell {
            TerminalCell(
                text: width == 2 ? "中" : "x",
                col: col,
                width: width,
                fg: Rgb(255, 255, 255),
                bg: nil,
                underlineColor: nil,
                bold: false,
                italic: false,
                faint: false,
                strikethrough: false,
                overline: false,
                invisible: false,
                underlineStyle: 0,
                selected: false,
                fgExplicit: false
            )
        }
        let wideCells = [cell(col: 0, width: 2), cell(col: 2, width: 1)]
        var cursor = TerminalCursorState(col: 1, row: 0, wideTail: true)
        XCTAssertEqual(TerminalRenderer.cursorSpan(cursor: cursor, cells: wideCells), 0...1)
        cursor = TerminalCursorState(col: 0, row: 0, wideTail: false)
        XCTAssertEqual(TerminalRenderer.cursorSpan(cursor: cursor, cells: wideCells), 0...1)
        XCTAssertEqual(
            TerminalRenderer.cursorSpan(cursor: cursor, cells: [cell(col: 0, width: 1)]),
            0...0
        )

        guard TerminalFontSet.registeredNerdFont != nil else {
            throw XCTSkip("Bundled Symbols Nerd Font is not available")
        }
        let fonts = TerminalFontSet(config: GuiConfig(), fontSize: 13, scale: 2)
        let shaper = TerminalTextShaper(fonts: fonts)
        let shaped = shaper.shape(cells: [
            TerminalShapeCell(col: 0, text: "\u{F023}", width: 2)
        ], variant: .regular)
        XCTAssertEqual(shaped.count, 1)
        XCTAssertTrue(shaped[0].isIcon)
        let single = try XCTUnwrap(shaper.rasterGlyph(
            fontID: shaped[0].fontID, glyphID: shaped[0].glyphID, icon: true, widthCells: 1
        ))
        let double = try XCTUnwrap(shaper.rasterGlyph(
            fontID: shaped[0].fontID, glyphID: shaped[0].glyphID, icon: true, widthCells: 2
        ))
        XCTAssertFalse(double.empty)
        XCTAssertLessThanOrEqual(double.width, Int(fonts.cellWidth * 2) + 4)
        XCTAssertLessThanOrEqual(double.height, Int(fonts.cellHeight) + 4)
        XCTAssertNotNil(single)
        // Centered across the two-cell span: left + width/2 approximates the
        // middle of the two cells (cellWidth).
        XCTAssertEqual(CGFloat(double.left) + CGFloat(double.width) / 2.0, fonts.cellWidth, accuracy: 2.0)
        // Still centered in one cell when the cursor is not wide.
        XCTAssertEqual(CGFloat(single.left) + CGFloat(single.width) / 2.0, fonts.cellWidth / 2.0, accuracy: 2.0)
    }

    func testSemanticPromptRowHeuristicMarksPromptRows() throws {
        let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
        defer { session.close() }
        let reader = TerminalRenderFrameReader(session: session)

        session.feedVT("\u{1b}]133;A\u{07}$ ")
        var meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertTrue(meta.promptRows.contains(0))
        // The row stays marked on later frames via its row identity.
        meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertTrue(meta.promptRows.contains(0))

        session.feedVT("\u{1b}]133;C\u{07}echo hi\r\nhello\r\n")
        meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertTrue(meta.promptRows.contains(0))
        XCTAssertFalse(meta.promptRows.contains(2))

        session.feedVT("\u{1b}]133;A\u{07}$ ")
        meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertTrue(meta.promptRows.contains(2))
        XCTAssertFalse(meta.promptRows.contains(1))

        let defaultBg = Rgb(1, 2, 3)
        let colored = Rgb(200, 30, 40)
        let full = (0..<4).map { col in
            TerminalCell(
                text: "x",
                col: col,
                width: 1,
                fg: Rgb(255, 255, 255),
                bg: colored,
                underlineColor: nil,
                bold: false,
                italic: false,
                faint: false,
                strikethrough: false,
                overline: false,
                invisible: false,
                underlineStyle: 0,
                selected: false,
                fgExplicit: false
            )
        }
        XCTAssertFalse(TerminalPaddingExtension.rowNeverExtendBg(
            cells: full, cols: 4, defaultBg: defaultBg
        ))
        XCTAssertTrue(TerminalPaddingExtension.rowNeverExtendBg(
            cells: full, cols: 4, defaultBg: defaultBg, semanticPrompt: true
        ))
    }

    func testFontStyleSyntheticAndShapingBreakConfigParsing() {
        var config = GuiConfig()
        XCTAssertEqual(config.fontStyle, .default)
        XCTAssertEqual(config.fontSyntheticStyle, FontSyntheticStyle())
        XCTAssertTrue(config.fontShapingBreakCursor)

        config.applyText("""
        font-style = false
        font-style-bold = Heavy
        font-style-italic = default
        font-style-bold-italic = Bold Italic
        font-synthetic-style = no-bold,no-italic
        font-shaping-break = no-cursor
        """)
        XCTAssertEqual(config.fontStyle, .disabled)
        XCTAssertEqual(config.fontStyleBold, .name("Heavy"))
        XCTAssertEqual(config.fontStyleItalic, .default)
        XCTAssertEqual(config.fontStyleBoldItalic, .name("Bold Italic"))
        XCTAssertFalse(config.fontSyntheticStyle.bold)
        XCTAssertFalse(config.fontSyntheticStyle.italic)
        XCTAssertTrue(config.fontSyntheticStyle.boldItalic)
        XCTAssertFalse(config.fontShapingBreakCursor)

        config.applyText("""
        font-synthetic-style = false
        font-shaping-break = cursor
        """)
        XCTAssertEqual(
            config.fontSyntheticStyle,
            FontSyntheticStyle(bold: false, italic: false, boldItalic: false)
        )
        XCTAssertTrue(config.fontShapingBreakCursor)

        config.applyText("""
        font-synthetic-style = true
        font-shaping-break = no-cursor
        """)
        XCTAssertEqual(config.fontSyntheticStyle, FontSyntheticStyle())
        XCTAssertFalse(config.fontShapingBreakCursor)
    }

    func testFontStyleDisabledFallsBackToRegularFont() throws {
        guard TerminalFontSet.hasFamily("Menlo") else {
            throw XCTSkip("Menlo is not available")
        }
        var config = GuiConfig()
        config.applyText("font-family = Menlo\n")
        let defaults = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let regularName = CTFontCopyPostScriptName(defaults.regular) as String
        let boldName = CTFontCopyPostScriptName(defaults.bold) as String
        let italicName = CTFontCopyPostScriptName(defaults.italic) as String
        let boldItalicName = CTFontCopyPostScriptName(defaults.boldItalic) as String
        XCTAssertTrue(regularName.contains("Menlo"))
        XCTAssertNotEqual(boldName, regularName)
        XCTAssertNotEqual(italicName, regularName)
        XCTAssertNotEqual(boldItalicName, regularName)

        config.applyText("""
        font-style-bold = false
        font-style-italic = false
        font-style-bold-italic = false
        """)
        let disabled = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        XCTAssertEqual(CTFontCopyPostScriptName(disabled.bold) as String, regularName)
        XCTAssertEqual(CTFontCopyPostScriptName(disabled.italic) as String, regularName)
        XCTAssertEqual(CTFontCopyPostScriptName(disabled.boldItalic) as String, regularName)
    }

    func testFontStyleNamedFaceLookup() throws {
        guard TerminalFontSet.hasFamily("Avenir Next") else {
            throw XCTSkip("Avenir Next is not available")
        }
        var config = GuiConfig()
        config.applyText("""
        font-family = Avenir Next
        font-style-bold = Heavy
        """)
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        XCTAssertEqual(CTFontCopyPostScriptName(fonts.bold) as String, "AvenirNext-Heavy")
        // The regular face keeps the default discovery when no font-style is set.
        XCTAssertEqual(
            CTFontCopyPostScriptName(fonts.regular) as String,
            "AvenirNext-Regular"
        )

        // Named styles are ignored without a configured family.
        var ignored = GuiConfig()
        ignored.applyText("font-style-bold = Heavy\n")
        let defaultFonts = TerminalFontSet(config: ignored, fontSize: 13, scale: 2)
        XCTAssertNotEqual(
            CTFontCopyPostScriptName(defaultFonts.bold) as String,
            "AvenirNext-Heavy"
        )
    }

    func testFontSyntheticStyleControlsFallbackToRegular() throws {
        var config = GuiConfig()
        let base = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let regularName = CTFontCopyPostScriptName(base.regular) as String
        let boldName = CTFontCopyPostScriptName(base.bold) as String
        let italicName = CTFontCopyPostScriptName(base.italic) as String
        XCTAssertNotEqual(boldName, regularName)
        XCTAssertNotEqual(italicName, regularName)

        config.applyText("font-synthetic-style = no-italic\n")
        let noItalic = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        XCTAssertEqual(CTFontCopyPostScriptName(noItalic.italic) as String, regularName)
        XCTAssertNotEqual(CTFontCopyPostScriptName(noItalic.bold) as String, regularName)

        config.applyText("font-synthetic-style = false\n")
        let none = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        XCTAssertEqual(CTFontCopyPostScriptName(none.italic) as String, regularName)
        XCTAssertEqual(CTFontCopyPostScriptName(none.boldItalic) as String, regularName)

        // Native faces are still used when synthetic styles are disabled.
        guard TerminalFontSet.hasFamily("Menlo") else { return }
        var menlo = GuiConfig()
        menlo.applyText("""
        font-family = Menlo
        font-synthetic-style = false
        """)
        let menloFonts = TerminalFontSet(config: menlo, fontSize: 13, scale: 2)
        XCTAssertTrue((CTFontCopyPostScriptName(menloFonts.bold) as String).contains("Bold"))
        XCTAssertTrue((CTFontCopyPostScriptName(menloFonts.italic) as String).contains("Italic"))
    }

    func testShapingRunBreaksAroundCursorCell() {
        XCTAssertFalse(TerminalRenderer.cellContainsCursor(col: 3, width: 1, cursorCol: nil))
        XCTAssertTrue(TerminalRenderer.cellContainsCursor(col: 3, width: 1, cursorCol: 3))
        XCTAssertFalse(TerminalRenderer.cellContainsCursor(col: 4, width: 1, cursorCol: 3))
        XCTAssertTrue(TerminalRenderer.cellContainsCursor(col: 5, width: 2, cursorCol: 5))
        XCTAssertTrue(TerminalRenderer.cellContainsCursor(col: 5, width: 2, cursorCol: 6))
        XCTAssertFalse(TerminalRenderer.cellContainsCursor(col: 5, width: 2, cursorCol: 7))
    }

    func testNerdFontIconConstraintUsesSingleAndWideIconHeights() throws {
        guard TerminalFontSet.registeredNerdFont != nil else {
            throw XCTSkip("Bundled Symbols Nerd Font is not available")
        }
        let fonts = TerminalFontSet(config: GuiConfig(), fontSize: 13, scale: 2)
        XCTAssertGreaterThan(fonts.iconHeight, fonts.iconHeightSingle)
        let shaper = TerminalTextShaper(fonts: fonts)
        let shaped = shaper.shape(cells: [
            TerminalShapeCell(col: 0, text: "\u{F015}", width: 1)
        ], variant: .regular)
        XCTAssertEqual(shaped.count, 1)
        let single = try XCTUnwrap(shaper.rasterGlyph(
            fontID: shaped[0].fontID, glyphID: shaped[0].glyphID, icon: true, widthCells: 1
        ))
        let wide = try XCTUnwrap(shaper.rasterGlyph(
            fontID: shaped[0].fontID, glyphID: shaped[0].glyphID, icon: true, widthCells: 2
        ))
        XCTAssertLessThanOrEqual(single.height, Int(ceil(fonts.iconHeightSingle)) + 6)
        XCTAssertLessThanOrEqual(single.width, Int(ceil(fonts.cellWidth)) + 6)
        XCTAssertLessThanOrEqual(wide.height, Int(ceil(fonts.iconHeight)) + 6)
        XCTAssertLessThanOrEqual(wide.width, Int(ceil(fonts.cellWidth * 2)) + 6)
    }
    func testNerdFontConstraintTableAndLookupMatchesGhostty() throws {
        XCTAssertEqual(NerdFontConstraintTable.stage1.count, 8192)
        XCTAssertEqual(NerdFontConstraintTable.stage2.count, 6400)
        XCTAssertEqual(NerdFontConstraintTable.stage3.count, 277)

        XCTAssertNil(NerdFontConstraint.lookup(codepoint: 0x41))
        XCTAssertNil(NerdFontConstraint.lookup(codepoint: 0x30A2))
        XCTAssertNil(NerdFontConstraint.lookup(codepoint: 0xFF66))
        XCTAssertNil(NerdFontConstraint.lookup(codepoint: 0x110000))
        XCTAssertNil(NerdFontConstraint.lookup(codepoint: 0x1FFFFF))
        XCTAssertNotNil(NerdFontConstraint.lookup(codepoint: 0x2630))

        let ea61 = try XCTUnwrap(NerdFontConstraint.lookup(codepoint: 0xEA61))
        XCTAssertEqual(ea61.size, .fitCover1)
        XCTAssertEqual(ea61.height, .icon)
        XCTAssertEqual(ea61.alignHorizontal, .center1)
        XCTAssertEqual(ea61.alignVertical, .center1)

        let e0c0 = try XCTUnwrap(NerdFontConstraint.lookup(codepoint: 0xE0C0))
        XCTAssertEqual(e0c0.size, .stretch)
        XCTAssertEqual(e0c0.height, .cell)
        XCTAssertEqual(e0c0.alignHorizontal, .start)
        XCTAssertEqual(e0c0.alignVertical, .center1)
        XCTAssertEqual(e0c0.maxConstraintWidth, 2)
        XCTAssertEqual(e0c0.padLeft, -0.025, accuracy: 1e-9)
        XCTAssertEqual(e0c0.padTop, -0.005, accuracy: 1e-9)

        let e0a0 = try XCTUnwrap(NerdFontConstraint.lookup(codepoint: 0xE0A0))
        XCTAssertEqual(e0a0.size, .fitCover1)
        XCTAssertEqual(e0a0.height, .cell)
        XCTAssertEqual(e0a0.alignHorizontal, .center1)
        XCTAssertEqual(e0a0.alignVertical, .center1)

        let t2630 = try XCTUnwrap(NerdFontConstraint.lookup(codepoint: 0x2630))
        XCTAssertEqual(t2630.size, .cover)
        XCTAssertEqual(t2630.height, .icon)
        XCTAssertEqual(t2630.maxConstraintWidth, 1)
        XCTAssertEqual(t2630.padTop, 0.05, accuracy: 1e-9)
        XCTAssertEqual(t2630.padLeft, 0.05, accuracy: 1e-9)

        // Every constrained codepoint is reachable through the fast page gate.
        var constrained = 0
        for cp in UInt32(0)...UInt32(0x3FFFF) {
            if NerdFontConstraint.lookup(codepoint: cp) != nil { constrained += 1 }
        }
        XCTAssertGreaterThan(constrained, 3000)
    }

    func testNerdFontConstraintMathMatchesGhostty() throws {
        // Metrics and expected sizes are taken from Ghostty's Glyph.zig tests.
        let metrics = NerdFontConstraint.Metrics(
            cellWidth: 10,
            cellHeight: 22,
            iconHeight: 21.12,
            iconHeightSingle: 44.48 / 3.0,
            faceWidth: 9.6,
            faceHeight: 21.12,
            faceY: 0.2
        )
        func check(
            _ actual: NerdFontConstraint.GlyphBox,
            _ expected: NerdFontConstraint.GlyphBox,
            accuracy: Double = 1e-6,
            line: UInt = #line
        ) {
            XCTAssertEqual(actual.width, expected.width, accuracy: accuracy, line: line)
            XCTAssertEqual(actual.height, expected.height, accuracy: accuracy, line: line)
            XCTAssertEqual(actual.x, expected.x, accuracy: accuracy, line: line)
            XCTAssertEqual(actual.y, expected.y, accuracy: accuracy, line: line)
        }

        let glyphX = NerdFontConstraint.GlyphBox(width: 6.784, height: 15.28, x: 1.408, y: 4.84)
        for width in [1, 2] {
            let result = NerdFontConstraint().constrain(glyphX, metrics: metrics, constraintWidth: width)
            check(result, glyphX, line: #line)
        }

        let symbol = NerdFontConstraint.GlyphBox(width: 10.272, height: 10.272, x: 2.864, y: 5.304)
        let fit = NerdFontConstraint(size: .fit)
        check(
            fit.constrain(symbol, metrics: metrics, constraintWidth: 1),
            NerdFontConstraint.GlyphBox(width: 9.6, height: 9.6, x: 0, y: 5.64)
        )
        check(
            fit.constrain(symbol, metrics: metrics, constraintWidth: 2),
            symbol
        )

        let emoji = NerdFontConstraint.GlyphBox(width: 20, height: 20, x: 0.46, y: 1)
        let emojiConstraint = NerdFontConstraint(
            size: .cover,
            alignVertical: .center,
            alignHorizontal: .center,
            padLeft: 0.025,
            padRight: 0.025
        )
        check(
            emojiConstraint.constrain(emoji, metrics: metrics, constraintWidth: 2),
            NerdFontConstraint.GlyphBox(width: 18.72, height: 18.72, x: 0.44, y: 1.4)
        )

        let ea61Constraint = try XCTUnwrap(NerdFontConstraint.lookup(codepoint: 0xEA61))
        let ea61 = NerdFontConstraint.GlyphBox(
            width: 9.015625,
            height: 13.015625,
            x: 3.015625,
            y: 3.76525
        )
        check(
            ea61Constraint.constrain(ea61, metrics: metrics, constraintWidth: 1),
            NerdFontConstraint.GlyphBox(
                width: 7.2125,
                height: 10.4125,
                x: 0.8125,
                y: 5.950695224719102
            )
        )
        check(
            ea61Constraint.constrain(ea61, metrics: metrics, constraintWidth: 2),
            NerdFontConstraint.GlyphBox(
                width: 9.015625,
                height: 13.015625,
                x: 1.015625,
                y: 4.7483690308988775
            )
        )

        let e0c0Constraint = try XCTUnwrap(NerdFontConstraint.lookup(codepoint: 0xE0C0))
        let e0c0 = NerdFontConstraint.GlyphBox(
            width: 16.796875,
            height: 16.46875,
            x: -0.796875,
            y: 1.7109375
        )
        check(
            e0c0Constraint.constrain(e0c0, metrics: metrics, constraintWidth: 1),
            NerdFontConstraint.GlyphBox(width: 10, height: 22, x: 0, y: 0)
        )
        check(
            e0c0Constraint.constrain(e0c0, metrics: metrics, constraintWidth: 2),
            NerdFontConstraint.GlyphBox(width: 20, height: 22, x: 0, y: 0)
        )
    }

    func testNerdFontConstraintAlignmentAndPaddingGeometry() {
        let metrics = NerdFontConstraint.Metrics(
            cellWidth: 10,
            cellHeight: 22,
            iconHeight: 21.12,
            iconHeightSingle: 44.48 / 3.0,
            faceWidth: 9.6,
            faceHeight: 21.12,
            faceY: 0.2
        )
        let glyph = NerdFontConstraint.GlyphBox(width: 6, height: 8, x: 1, y: 4)

        let start = NerdFontConstraint(size: .none, alignVertical: .start)
        XCTAssertEqual(
            start.constrain(glyph, metrics: metrics, constraintWidth: 1).y,
            metrics.faceY,
            accuracy: 1e-9
        )
        let end = NerdFontConstraint(size: .none, alignVertical: .end)
        XCTAssertEqual(
            end.constrain(glyph, metrics: metrics, constraintWidth: 1).y,
            metrics.faceY + metrics.faceHeight - 8,
            accuracy: 1e-9
        )
        let center = NerdFontConstraint(size: .none, alignVertical: .center)
        XCTAssertEqual(
            center.constrain(glyph, metrics: metrics, constraintWidth: 1).y,
            metrics.faceY + (metrics.faceHeight - 8) / 2,
            accuracy: 1e-9
        )

        let hStart = NerdFontConstraint(size: .none, alignHorizontal: .start)
        XCTAssertEqual(hStart.constrain(glyph, metrics: metrics, constraintWidth: 1).x, 0, accuracy: 1e-9)
        let hEnd = NerdFontConstraint(size: .none, alignHorizontal: .end)
        XCTAssertEqual(
            hEnd.constrain(glyph, metrics: metrics, constraintWidth: 1).x,
            metrics.faceWidth - 6,
            accuracy: 1e-9
        )
        let hCenter1 = NerdFontConstraint(size: .none, alignHorizontal: .center1)
        XCTAssertEqual(
            hCenter1.constrain(glyph, metrics: metrics, constraintWidth: 2).x,
            (metrics.faceWidth - 6) / 2,
            accuracy: 1e-9
        )
        let hCenter = NerdFontConstraint(size: .none, alignHorizontal: .center)
        XCTAssertEqual(
            hCenter.constrain(glyph, metrics: metrics, constraintWidth: 2).x,
            (metrics.faceWidth + metrics.cellWidth - 6) / 2,
            accuracy: 1e-9
        )

        let padded = NerdFontConstraint(
            size: .stretch,
            padTop: 0.1,
            padLeft: 0.25,
            padRight: 0.25,
            padBottom: 0.1
        )
        let paddedBox = padded.constrain(
            NerdFontConstraint.GlyphBox(width: 20, height: 20, x: 0, y: 0),
            metrics: metrics,
            constraintWidth: 1
        )
        XCTAssertEqual(paddedBox.width, 0.5 * metrics.cellWidth, accuracy: 1e-9)
        XCTAssertEqual(paddedBox.height, 0.8 * metrics.cellHeight, accuracy: 1e-9)

        let fit = NerdFontConstraint(size: .fit)
        let small = NerdFontConstraint.GlyphBox(width: 2, height: 2, x: 0, y: 0)
        let smallBox = fit.constrain(small, metrics: metrics, constraintWidth: 1)
        XCTAssertEqual(smallBox.width, 2, accuracy: 1e-9)
        XCTAssertEqual(smallBox.height, 2, accuracy: 1e-9)

        let stretch = NerdFontConstraint(
            size: .stretch,
            padTop: -0.2,
            padLeft: -0.05,
            padRight: -0.05,
            padBottom: -0.1
        )
        let stretched = stretch.constrain(
            NerdFontConstraint.GlyphBox(width: 30, height: 30, x: 1, y: 2),
            metrics: metrics,
            constraintWidth: 2
        )
        XCTAssertEqual(stretched.width, 2 * metrics.cellWidth, accuracy: 1e-9)
        XCTAssertEqual(stretched.height, metrics.cellHeight, accuracy: 1e-9)
        XCTAssertEqual(stretched.x, 0, accuracy: 1e-9)
        XCTAssertEqual(stretched.y, 0, accuracy: 1e-9)

        let ratio = NerdFontConstraint(
            size: .cover,
            alignVertical: .center,
            alignHorizontal: .center,
            maxXYRatio: 0.5
        )
        let wide = NerdFontConstraint.GlyphBox(width: 20, height: 10, x: 0, y: 0)
        let ratioBox = ratio.constrain(wide, metrics: metrics, constraintWidth: 1)
        XCTAssertEqual(ratioBox.width / ratioBox.height, 0.5, accuracy: 1e-9)
    }

    func testNerdFontIconRasterFollowsGhosttyConstraints() throws {
        guard TerminalFontSet.registeredNerdFont != nil else {
            throw XCTSkip("Bundled Symbols Nerd Font is not available")
        }
        let fonts = TerminalFontSet(config: GuiConfig(), fontSize: 13, scale: 2)
        let shaper = TerminalTextShaper(fonts: fonts)
        let faceCenterFromTop = fonts.cellHeight - (fonts.cellBaseline - (fonts.descent + fonts.leading / 2) + fonts.faceHeight / 2)

        // 0xEA61 (nf-cod-lightbulb): fit_cover1, icon height, center1 on both axes.
        let eaShaped = shaper.shape(cells: [
            TerminalShapeCell(col: 0, text: "\u{EA61}", width: 1)
        ], variant: .regular)
        XCTAssertEqual(eaShaped.count, 1)
        XCTAssertEqual(eaShaped[0].codepoint, 0xEA61)
        let eaSingle = try XCTUnwrap(shaper.rasterGlyph(
            fontID: eaShaped[0].fontID,
            glyphID: eaShaped[0].glyphID,
            icon: true,
            codepoint: eaShaped[0].codepoint,
            widthCells: 1
        ))
        let eaWide = try XCTUnwrap(shaper.rasterGlyph(
            fontID: eaShaped[0].fontID,
            glyphID: eaShaped[0].glyphID,
            icon: true,
            codepoint: eaShaped[0].codepoint,
            widthCells: 2
        ))
        XCTAssertLessThanOrEqual(CGFloat(eaSingle.width), ceil(fonts.faceWidth) + 2)
        XCTAssertLessThanOrEqual(CGFloat(eaSingle.height), ceil(fonts.iconHeightSingle) + 2)
        XCTAssertGreaterThan(eaWide.width, eaSingle.width)
        XCTAssertLessThanOrEqual(CGFloat(eaWide.width), ceil(fonts.faceWidth) + 2)
        XCTAssertEqual(CGFloat(eaSingle.left) + CGFloat(eaSingle.width) / 2, fonts.cellWidth / 2, accuracy: 2)
        XCTAssertEqual(CGFloat(eaWide.left) + CGFloat(eaWide.width) / 2, fonts.cellWidth / 2, accuracy: 2)
        XCTAssertEqual(
            fonts.baselineFromTop + CGFloat(eaSingle.top) + CGFloat(eaSingle.height) / 2,
            faceCenterFromTop,
            accuracy: 2
        )

        // 0x2630: cover with 5% padding on every side, icon height and
        // max constraint width 1 (so a 2-cell request is still single-cell).
        let t2630Shaped = shaper.shape(cells: [
            TerminalShapeCell(col: 0, text: "\u{2630}", width: 1)
        ], variant: .regular)
        XCTAssertEqual(t2630Shaped.count, 1)
        XCTAssertEqual(t2630Shaped[0].codepoint, 0x2630)
        let t2630 = try XCTUnwrap(shaper.rasterGlyph(
            fontID: t2630Shaped[0].fontID,
            glyphID: t2630Shaped[0].glyphID,
            icon: true,
            codepoint: t2630Shaped[0].codepoint,
            widthCells: 2
        ))
        XCTAssertEqual(CGFloat(t2630.width), 0.9 * fonts.faceWidth, accuracy: 2)
        XCTAssertLessThanOrEqual(CGFloat(t2630.height), ceil(0.9 * fonts.iconHeightSingle) + 2)
        XCTAssertEqual(CGFloat(t2630.left) + CGFloat(t2630.width) / 2, fonts.cellWidth / 2, accuracy: 2)
        XCTAssertEqual(
            fonts.baselineFromTop + CGFloat(t2630.top) + CGFloat(t2630.height) / 2,
            faceCenterFromTop,
            accuracy: 2
        )

        // 0xF015 has no table constraint but is PUA/symbol -> size fit.
        let f015Shaped = shaper.shape(cells: [
            TerminalShapeCell(col: 0, text: "\u{F015}", width: 1)
        ], variant: .regular)
        let f015Codepoint = f015Shaped[0].codepoint
        let constrained = try XCTUnwrap(shaper.rasterGlyph(
            fontID: f015Shaped[0].fontID,
            glyphID: f015Shaped[0].glyphID,
            icon: true,
            codepoint: f015Codepoint,
            widthCells: 1
        ))
        let raw = try XCTUnwrap(shaper.rasterGlyph(
            fontID: f015Shaped[0].fontID,
            glyphID: f015Shaped[0].glyphID,
            icon: true,
            codepoint: nil,
            widthCells: 1,
            constraint: NerdFontConstraint()
        ))
        XCTAssertLessThanOrEqual(CGFloat(constrained.width), ceil(fonts.faceWidth) + 2)
        XCTAssertLessThanOrEqual(CGFloat(constrained.height), ceil(fonts.faceHeight) + 2)
        XCTAssertLessThan(constrained.width, raw.width)
    }

    func testNerdFontConstraintWidthMatchesGhosttyRules() {
        func cell(_ col: Int, _ text: String, width: Int = 1) -> TerminalCell {
            TerminalCell(
                text: text,
                col: col,
                width: width,
                fg: Rgb(255, 255, 255),
                bg: nil,
                underlineColor: nil,
                bold: false,
                italic: false,
                faint: false,
                strikethrough: false,
                overline: false,
                invisible: false,
                underlineStyle: 0,
                selected: false,
                fgExplicit: false
            )
        }
        // Wide cell always gets the full grid width.
        XCTAssertEqual(
            TerminalTextShaper.constraintWidth(cells: [cell(0, "中", width: 2)], col: 0, cols: 4),
            2
        )
        // A symbol followed by whitespace may use two cells.
        XCTAssertEqual(
            TerminalTextShaper.constraintWidth(
                cells: [cell(0, "\u{EA61}"), cell(1, " ")],
                col: 0,
                cols: 4
            ),
            2
        )
        // A symbol followed by text stays single-cell.
        XCTAssertEqual(
            TerminalTextShaper.constraintWidth(
                cells: [cell(0, "\u{EA61}"), cell(1, "a")],
                col: 0,
                cols: 4
            ),
            1
        )
        // Last column is always single-cell.
        XCTAssertEqual(
            TerminalTextShaper.constraintWidth(
                cells: [cell(3, "\u{EA61}")],
                col: 3,
                cols: 4
            ),
            1
        )
        // Adjacent non-graphics symbols constrain each other.
        XCTAssertEqual(
            TerminalTextShaper.constraintWidth(
                cells: [cell(0, "\u{EA61}"), cell(1, "\u{EA61}"), cell(2, " ")],
                col: 1,
                cols: 4
            ),
            1
        )
        // Graphics elements do not constrain the following symbol.
        XCTAssertEqual(
            TerminalTextShaper.constraintWidth(
                cells: [cell(0, "\u{E0B0}"), cell(1, "\u{EA61}"), cell(2, " ")],
                col: 1,
                cols: 4
            ),
            2
        )
        // Non-symbol narrow cells stay single-cell even before whitespace.
        XCTAssertEqual(
            TerminalTextShaper.constraintWidth(
                cells: [cell(0, "a"), cell(1, " ")],
                col: 0,
                cols: 4
            ),
            1
        )
    }

    func testFontVariationConfigParsingSignatureAndIconHeight() {
        var config = GuiConfig()
        config.applyText("""
        font-variation = wght=600
        font-variation = slnt = -15
        font-variation = bad
        font-variation = wght=nope
        font-variation = wght=nan
        font-variation-bold = wght=800
        font-variation-italic = wght = 300
        font-variation-bold-italic = wght=900
        adjust-icon-height = 75%
        """)
        XCTAssertEqual(config.fontVariations, [
            FontVariation(id: "wght", value: 600),
            FontVariation(id: "slnt", value: -15),
        ])
        XCTAssertEqual(config.fontVariationsBold, [FontVariation(id: "wght", value: 800)])
        XCTAssertEqual(config.fontVariationsItalic, [FontVariation(id: "wght", value: 300)])
        XCTAssertEqual(config.fontVariationsBoldItalic, [FontVariation(id: "wght", value: 900)])
        XCTAssertEqual(config.adjustIconHeight, MetricAdjust(isPercent: true, amount: 75))
        XCTAssertEqual(TerminalFontSet.variationIdentifier("wght"), 2003265652)

        var base = GuiConfig()
        base.applyText("font-family = Skia\n")
        let baseKey = TerminalFontSet.signature(config: base, fontSize: 13, scale: 2)
        var varied = base
        varied.fontVariations = [FontVariation(id: "wght", value: 800)]
        let variedKey = TerminalFontSet.signature(config: varied, fontSize: 13, scale: 2)
        XCTAssertNotEqual(baseKey, variedKey)
        var boldVaried = base
        boldVaried.fontVariationsBold = [FontVariation(id: "wght", value: 800)]
        XCTAssertNotEqual(baseKey, TerminalFontSet.signature(config: boldVaried, fontSize: 13, scale: 2))
        var iconHeight = base
        iconHeight.adjustIconHeight = MetricAdjust(isPercent: true, amount: 50)
        XCTAssertNotEqual(baseKey, TerminalFontSet.signature(config: iconHeight, fontSize: 13, scale: 2))
    }

    func testFontVariationAppliesThroughCoreText() throws {
        guard TerminalFontSet.hasFamily("Skia") else {
            throw XCTSkip("Skia variable font is not available")
        }
        var base = GuiConfig()
        base.applyText("font-family = Skia\n")
        let plain = TerminalFontSet(config: base, fontSize: 13, scale: 2)

        var light = base
        light.fontVariations = [FontVariation(id: "wght", value: 0.6)]
        let lightFonts = TerminalFontSet(config: light, fontSize: 13, scale: 2)

        var heavy = base
        heavy.fontVariations = [FontVariation(id: "wght", value: 3.0)]
        let heavyFonts = TerminalFontSet(config: heavy, fontSize: 13, scale: 2)

        let plainShaper = TerminalTextShaper(fonts: plain)
        let lightShaper = TerminalTextShaper(fonts: lightFonts)
        let heavyShaper = TerminalTextShaper(fonts: heavyFonts)
        let sample = "HAMBURGEFONTS"
        let plainAdvance = plainShaper.measureAdvance(text: sample, variant: .regular)
        let lightAdvance = lightShaper.measureAdvance(text: sample, variant: .regular)
        let heavyAdvance = heavyShaper.measureAdvance(text: sample, variant: .regular)
        XCTAssertGreaterThan(abs(plainAdvance - heavyAdvance), 1.0)
        XCTAssertGreaterThan(abs(lightAdvance - heavyAdvance), 1.0)

        var boldVariation = base
        boldVariation.applyText("""
        font-variation-bold = wght=3.0
        font-variation-italic = wght=3.0
        font-synthetic-style = false
        """)
        let boldFonts = TerminalFontSet(config: boldVariation, fontSize: 13, scale: 2)
        let boldShaper = TerminalTextShaper(fonts: boldFonts)
        let plainBoldAdvance = TerminalTextShaper(fonts: plain).measureAdvance(text: sample, variant: .bold)
        let boldAdvance = boldShaper.measureAdvance(text: sample, variant: .bold)
        XCTAssertGreaterThan(abs(boldAdvance - plainBoldAdvance), 1.0)
        // Skia has no native italic face; the italic style falls back to the
        // variable regular face and takes its own variation axis.
        XCTAssertFalse(CTFontGetSymbolicTraits(boldFonts.italic).contains(.traitItalic))
        let regularAdvance = plainShaper.measureAdvance(text: sample, variant: .regular)
        let italicAdvance = boldShaper.measureAdvance(text: sample, variant: .italic)
        XCTAssertGreaterThan(abs(italicAdvance - regularAdvance), 1.0)

        guard TerminalFontSet.hasFamily("Menlo") else { return }
        var menloBase = GuiConfig()
        menloBase.applyText("font-family = Menlo\n")
        let menloPlain = TerminalFontSet(config: menloBase, fontSize: 13, scale: 2)
        var menloVaried = menloBase
        menloVaried.fontVariations = [FontVariation(id: "wght", value: 800)]
        let menloFonts = TerminalFontSet(config: menloVaried, fontSize: 13, scale: 2)
        XCTAssertEqual(
            CTFontGetCapHeight(menloFonts.regular),
            CTFontGetCapHeight(menloPlain.regular),
            accuracy: 1e-6
        )

        var iconConfig = base
        iconConfig.applyText("adjust-icon-height = -25%\n")
        let iconFonts = TerminalFontSet(config: iconConfig, fontSize: 13, scale: 2)
        XCTAssertEqual(iconFonts.iconHeight, plain.iconHeight * 0.75, accuracy: 0.5)
        XCTAssertEqual(iconFonts.iconHeightSingle, plain.iconHeightSingle * 0.75, accuracy: 0.5)
    }

    func testMouseShapeMappingMatchesGhostty() {
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_DEFAULT), .arrow)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_TEXT), .iBeam)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_VERTICAL_TEXT), .verticalIBeam)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_POINTER), .pointingHand)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_GRAB), .openHand)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_GRABBING), .closedHand)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_CROSSHAIR), .crosshair)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_CONTEXT_MENU), .contextMenu)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_NOT_ALLOWED), .notAllowed)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_NO_DROP), .notAllowed)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_W_RESIZE), .columnResizeLeft)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_E_RESIZE), .columnResizeRight)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_EW_RESIZE), .columnResizeBoth)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_COL_RESIZE), .columnResizeBoth)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_N_RESIZE), .rowResizeUp)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_S_RESIZE), .rowResizeDown)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_NS_RESIZE), .rowResizeBoth)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_ROW_RESIZE), .rowResizeBoth)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_NW_RESIZE), .frameResizeTopLeft)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_NE_RESIZE), .frameResizeTopRight)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_SW_RESIZE), .frameResizeBottomLeft)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_SE_RESIZE), .frameResizeBottomRight)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_NESW_RESIZE), .frameResizeNESW)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_NWSE_RESIZE), .frameResizeNWSE)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_ZOOM_IN), .zoomIn)
        XCTAssertEqual(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_ZOOM_OUT), .zoomOut)
        // Ghostty ignores shapes without a macOS cursor equivalent.
        XCTAssertNil(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_HELP))
        XCTAssertNil(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_PROGRESS))
        XCTAssertNil(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_WAIT))
        XCTAssertNil(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_CELL))
        XCTAssertNil(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_ALIAS))
        XCTAssertNil(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_COPY))
        XCTAssertNil(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_MOVE))
        XCTAssertNil(TerminalMouseCursor.kind(for: GHOSTTY_MOUSE_SHAPE_ALL_SCROLL))

        // Link hover wins over the terminal shape; selection drag stays text;
        // ignored shapes keep the previous pointer.
        XCTAssertEqual(
            TerminalMouseCursor.resolve(
                shape: GHOSTTY_MOUSE_SHAPE_POINTER,
                linkHover: true,
                draggingSelection: false,
                current: .arrow
            ),
            .pointingHand
        )
        XCTAssertEqual(
            TerminalMouseCursor.resolve(
                shape: GHOSTTY_MOUSE_SHAPE_POINTER,
                linkHover: false,
                draggingSelection: true,
                current: .arrow
            ),
            .iBeam
        )
        XCTAssertEqual(
            TerminalMouseCursor.resolve(
                shape: GHOSTTY_MOUSE_SHAPE_WAIT,
                linkHover: false,
                draggingSelection: false,
                current: .closedHand
            ),
            .closedHand
        )
        XCTAssertEqual(
            TerminalMouseCursor.resolve(
                shape: GHOSTTY_MOUSE_SHAPE_GRABBING,
                linkHover: false,
                draggingSelection: false,
                current: .arrow
            ),
            .closedHand
        )

        XCTAssertTrue(TerminalMouseCursor.cursor(for: .arrow) === NSCursor.arrow)
        XCTAssertTrue(TerminalMouseCursor.cursor(for: .iBeam) === NSCursor.iBeam)
        XCTAssertTrue(TerminalMouseCursor.cursor(for: .verticalIBeam) === NSCursor.iBeamCursorForVerticalLayout)
        XCTAssertTrue(TerminalMouseCursor.cursor(for: .pointingHand) === NSCursor.pointingHand)
        XCTAssertTrue(TerminalMouseCursor.cursor(for: .openHand) === NSCursor.openHand)
        XCTAssertTrue(TerminalMouseCursor.cursor(for: .closedHand) === NSCursor.closedHand)
        XCTAssertTrue(TerminalMouseCursor.cursor(for: .crosshair) === NSCursor.crosshair)
        XCTAssertTrue(TerminalMouseCursor.cursor(for: .contextMenu) === NSCursor.contextualMenu)
        XCTAssertTrue(TerminalMouseCursor.cursor(for: .notAllowed) === NSCursor.operationNotAllowed)
    }

    @MainActor
    func testSessionMouseShapeTracksOSC22() {
        let session = GhosttySession(cols: 20, rows: 4, theme: .createDesign(light: false))
        defer { session.close() }
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .iBeam)

        session.feedVT("\u{1b}]22;pointer\u{7}")
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .pointingHand)
        session.feedVT("\u{1b}]22;hand1\u{7}")
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .openHand)
        session.feedVT("\u{1b}]22;w-resize\u{7}")
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .columnResizeLeft)
        session.feedVT("\u{1b}]22;nwse-resize\u{7}")
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .frameResizeNWSE)
        session.feedVT("\u{1b}]22;xterm\u{7}")
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .iBeam)
        // Unknown names are ignored and leave the previous shape active.
        session.feedVT("\u{1b}]22;bogus-shape\u{7}")
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .iBeam)
        session.feedVT("\u{1b}]22;pointer\u{7}")
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .pointingHand)
        // Empty value resets to text.
        session.feedVT("\u{1b}]22;\u{7}")
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .iBeam)
        // Default W3C shape.
        session.feedVT("\u{1b}]22;default\u{7}")
        XCTAssertEqual(TerminalMouseCursor.kind(for: session.mouseShape), .arrow)
    }

    func testAccessibilityTextCacheTTLAndInvalidate() {
        var fetches = 0
        var text = "one"
        let cache = TerminalAccessibilityTextCache(duration: 0.5) {
            fetches += 1
            return text
        }
        XCTAssertEqual(cache.get(now: 0), "one")
        XCTAssertEqual(fetches, 1)
        text = "two"
        XCTAssertEqual(cache.get(now: 0.25), "one")
        XCTAssertEqual(fetches, 1)
        XCTAssertEqual(cache.get(now: 0.5), "two")
        XCTAssertEqual(fetches, 2)
        XCTAssertEqual(cache.get(now: 0.75), "two")
        XCTAssertEqual(fetches, 2)
        cache.invalidate()
        text = "three"
        XCTAssertEqual(cache.get(now: 0.76), "three")
        XCTAssertEqual(fetches, 3)
    }

    func testAccessibilitySelectionRangeGeometry() {
        XCTAssertEqual(
            TerminalAccessibilityText.selectionRange(start: 0, end: 0),
            NSRange(location: 0, length: 1)
        )
        XCTAssertEqual(
            TerminalAccessibilityText.selectionRange(start: 0, end: 4),
            NSRange(location: 0, length: 5)
        )
        XCTAssertEqual(
            TerminalAccessibilityText.selectionRange(start: 2, end: 13),
            NSRange(location: 2, length: 12)
        )
        XCTAssertEqual(
            TerminalAccessibilityText.selectionRange(start: 5, end: 4),
            NSRange(location: 5, length: 0)
        )
    }

    @MainActor
    func testSessionSelectionViewportRangeAndGeneration() {
        let session = GhosttySession(cols: 10, rows: 4, theme: .createDesign(light: false))
        defer { session.close() }
        session.feedVT("0123456789\r\nabcdefghij\r\nklmnopqrst\r\nvwxyz01234")
        XCTAssertEqual(session.selectionViewportRange(), NSRange(location: 0, length: 0))
        XCTAssertNil(session.selectionTopLeftViewportCell())
        let initialGeneration = session.selectionGeneration

        session.setSelection(startCol: 0, startRow: 0, endCol: 4, endRow: 0)
        XCTAssertEqual(session.selectionViewportRange(), NSRange(location: 0, length: 5))
        XCTAssertEqual(session.selectionTopLeftViewportCell()?.col, 0)
        XCTAssertEqual(session.selectionTopLeftViewportCell()?.row, 0)
        XCTAssertGreaterThan(session.selectionGeneration, initialGeneration)
        let firstGeneration = session.selectionGeneration

        // Reverse drag is ordered top-left to bottom-right.
        session.setSelection(startCol: 4, startRow: 0, endCol: 1, endRow: 0)
        XCTAssertEqual(session.selectionViewportRange(), NSRange(location: 1, length: 4))
        XCTAssertEqual(session.selectionTopLeftViewportCell()?.col, 1)
        XCTAssertGreaterThan(session.selectionGeneration, firstGeneration)

        // Selection spanning rows maps to flattened viewport cells.
        session.setSelection(startCol: 2, startRow: 0, endCol: 3, endRow: 1)
        XCTAssertEqual(session.selectionViewportRange(), NSRange(location: 2, length: 12))
        XCTAssertEqual(session.selectionTopLeftViewportCell()?.col, 2)
        XCTAssertEqual(session.selectionTopLeftViewportCell()?.row, 0)

        // Last cell of the viewport is inclusive.
        session.setSelection(startCol: 8, startRow: 3, endCol: 9, endRow: 3)
        XCTAssertEqual(session.selectionViewportRange(), NSRange(location: 38, length: 2))

        let beforeClear = session.selectionGeneration
        session.clearSelection()
        XCTAssertEqual(session.selectionViewportRange(), NSRange(location: 0, length: 0))
        XCTAssertNil(session.selectionTopLeftViewportCell())
        XCTAssertGreaterThan(session.selectionGeneration, beforeClear)
    }

    @MainActor
    func testKittyAnimationTickAdvancesFramesAndGenerations() throws {
        let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
        defer { session.close() }
        session.resize(cols: 20, rows: 6, cellWidthPx: 10, cellHeightPx: 20)
        let red = [UInt8]([255, 0, 0, 255])
        let blue = [UInt8]([0, 0, 255, 255])
        let commands = "\u{1b}_Ga=T,f=32,i=1,s=1,v=1,c=1,r=1;/wAA/w==\u{1b}\\"
            + "\u{1b}_Ga=f,f=32,i=1,s=1,v=1,z=40;AAD//w==\u{1b}\\"
            + "\u{1b}_Ga=a,i=1,r=1,z=30\u{1b}\\"
            + "\u{1b}_Ga=a,i=1,s=3\u{1b}\\"
        session.feedVT(commands)

        let initial = try XCTUnwrap(session.kittyImage(id: 1))
        XCTAssertEqual(initial.format, 1)
        XCTAssertEqual(Array(initial.pixels.prefix(4)), red)
        let firstGeneration = initial.generation
        let reader = TerminalRenderFrameReader(session: session)
        var meta = try XCTUnwrap(reader.readFrame { _, _ in })
        let firstPlacement = try XCTUnwrap(meta.imagePlacements.first(where: { $0.imageID == 1 }))
        XCTAssertEqual(firstPlacement.generation, firstGeneration)

        XCTAssertEqual(session.kittyAnimationTick(nowMs: 1000), 1030)
        XCTAssertEqual(session.kittyImage(id: 1)?.generation, firstGeneration)
        XCTAssertEqual(session.kittyAnimationTick(nowMs: 1010), 1030)
        XCTAssertEqual(session.kittyImage(id: 1)?.generation, firstGeneration)

        XCTAssertEqual(session.kittyAnimationTick(nowMs: 1030), 1070)
        let second = try XCTUnwrap(session.kittyImage(id: 1))
        XCTAssertEqual(Array(second.pixels.prefix(4)), blue)
        XCTAssertGreaterThan(second.generation, firstGeneration)
        meta = try XCTUnwrap(reader.readFrame { _, _ in })
        let secondPlacement = try XCTUnwrap(meta.imagePlacements.first(where: { $0.imageID == 1 }))
        XCTAssertEqual(secondPlacement.generation, second.generation)
        XCTAssertGreaterThan(secondPlacement.generation, firstPlacement.generation)

        XCTAssertEqual(session.kittyAnimationTick(nowMs: 1070), 1100)
        let third = try XCTUnwrap(session.kittyImage(id: 1))
        XCTAssertEqual(Array(third.pixels.prefix(4)), red)
        XCTAssertGreaterThan(third.generation, second.generation)
        meta = try XCTUnwrap(reader.readFrame { _, _ in })
        let thirdPlacement = try XCTUnwrap(meta.imagePlacements.first(where: { $0.imageID == 1 }))
        XCTAssertEqual(thirdPlacement.generation, third.generation)

        session.feedVT("\u{1b}_Ga=a,i=1,s=1\u{1b}\\")
        XCTAssertNil(session.kittyAnimationTick(nowMs: 1100))
        let stopped = try XCTUnwrap(session.kittyImage(id: 1))
        XCTAssertEqual(stopped.generation, third.generation)
        XCTAssertEqual(Array(stopped.pixels.prefix(4)), red)
    }

    func testRenderWorkerSchedulesKittyAnimationFrames() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
        defer { session.close() }
        let commands = "\u{1b}_Ga=T,f=32,i=1,s=1,v=1,c=1,r=1;/wAA/w==\u{1b}\\"
            + "\u{1b}_Ga=f,f=32,i=1,s=1,v=1,z=40;AAD//w==\u{1b}\\"
            + "\u{1b}_Ga=a,i=1,r=1,z=30\u{1b}\\"
            + "\u{1b}_Ga=a,i=1,s=3\u{1b}\\"
        session.feedVT(commands)

        let fonts = TerminalFontSet(config: GuiConfig(), fontSize: 13, scale: 2)
        let config = GuiConfig()
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        let worker = TerminalRenderWorker()
        let lock = NSLock()
        var calls = 0
        let scheduled = expectation(description: "animation scheduled a follow-up frame")
        worker.update(
            session: session,
            layer: nil,
            fontSet: fonts,
            config: config,
            tokens: tokens,
            viewportPx: CGSize(width: 640, height: 400),
            scale: 2,
            isFocused: true,
            cursorBlinkOn: true,
            preedit: nil,
            backgroundImage: nil,
            onNeedsMainRender: {
                lock.lock()
                calls += 1
                let count = calls
                lock.unlock()
                if count == 2 {
                    scheduled.fulfill()
                }
            }
        )
        worker.requestFrame()
        wait(for: [scheduled], timeout: 2.0)
        worker.stop()
    }

    func testWindowPaddingBalanceMatchesGhostty() {
        var config = GuiConfig()
        XCTAssertEqual(config.windowPaddingBalance, .disabled)
        config.applyText("""
        window-padding-balance = true
        window-padding-x = 4,4
        """)
        XCTAssertEqual(config.windowPaddingBalance, .enabled)
        config.applyText("window-padding-balance = equal\n")
        XCTAssertEqual(config.windowPaddingBalance, .equal)
        config.applyText("window-padding-balance = nonsense\n")
        XCTAssertEqual(config.windowPaddingBalance, .disabled)

        // Ghostty renderer/size.zig tests.
        let equal = TerminalPaddingBalancer.balanced(
            viewportWidth: 1050,
            viewportHeight: 850,
            cols: 104,
            rows: 42,
            cellWidth: 10,
            cellHeight: 20,
            explicit: TerminalPaddingBalance(top: 4, bottom: 4, left: 4, right: 4),
            mode: .equal
        )
        XCTAssertEqual(equal, TerminalPaddingBalance(top: 5, bottom: 5, left: 5, right: 5))

        let capped = TerminalPaddingBalancer.balanced(
            viewportWidth: 1090,
            viewportHeight: 1070,
            cols: 54,
            rows: 26,
            cellWidth: 20,
            cellHeight: 40,
            explicit: TerminalPaddingBalance(top: 0, bottom: 0, left: 0, right: 0),
            mode: .enabled
        )
        XCTAssertEqual(capped, TerminalPaddingBalance(top: 10, bottom: 20, left: 5, right: 5))

        let disabled = TerminalPaddingBalancer.balanced(
            viewportWidth: 1090,
            viewportHeight: 1070,
            cols: 54,
            rows: 26,
            cellWidth: 20,
            cellHeight: 40,
            explicit: TerminalPaddingBalance(top: 3, bottom: 4, left: 5, right: 6),
            mode: .disabled
        )
        XCTAssertEqual(disabled, TerminalPaddingBalance(top: 3, bottom: 4, left: 5, right: 6))

        let zero = TerminalPaddingBalancer.balanced(
            viewportWidth: 0,
            viewportHeight: 0,
            cols: 100,
            rows: 37,
            cellWidth: 10,
            cellHeight: 20,
            explicit: TerminalPaddingBalance(top: 0, bottom: 0, left: 0, right: 0),
            mode: .equal
        )
        XCTAssertEqual(zero, TerminalPaddingBalance(top: 0, bottom: 0, left: 0, right: 0))
    }

    func testRenderWorkerDrivesMetalDisplayLinkOffMainThread() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
        defer { session.close() }
        session.feedVT("display link")
        let config = GuiConfig()
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))

        let layer = CAMetalLayer()
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.displayP3)
        layer.framebufferOnly = true
        layer.drawableSize = CGSize(width: 400, height: 200)

        let worker = TerminalRenderWorker()
        worker.update(
            session: session,
            layer: layer,
            fontSet: fonts,
            config: config,
            tokens: tokens,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            isFocused: true,
            cursorBlinkOn: true,
            preedit: nil,
            backgroundImage: nil,
            isVisible: true,
            onNeedsMainRender: {}
        )
        worker.requestFrame()
        let deadline = Date().addingTimeInterval(2.0)
        var rendered = false
        while Date() < deadline {
            if worker.snapshot().paddingLeftPx > 0 {
                rendered = true
                break
            }
            Thread.sleep(forTimeInterval: 0.01)
        }
        worker.stop()
        XCTAssertTrue(rendered, "CAMetalDisplayLink should render a frame on the render thread")
        let snap = worker.snapshot()
        XCTAssertEqual(snap.paddingLeftPx, 20)
        XCTAssertGreaterThan(snap.cols, 0)
        XCTAssertNotEqual(snap.cols, 20)
    }

    func testRenderWorkerSkipsHiddenWindows() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let session = GhosttySession(cols: 20, rows: 6, theme: .createDesign(light: false))
        defer { session.close() }
        let config = GuiConfig()
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        let worker = TerminalRenderWorker()
        let lock = NSLock()
        var calls = 0
        let readCalls = { () -> Int in
            lock.lock()
            defer { lock.unlock() }
            return calls
        }
        let onNeedsMainRender: () -> Void = {
            lock.lock()
            calls += 1
            lock.unlock()
        }
        worker.update(
            session: session,
            layer: nil,
            fontSet: fonts,
            config: config,
            tokens: tokens,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            isFocused: true,
            cursorBlinkOn: true,
            preedit: nil,
            backgroundImage: nil,
            isVisible: false,
            onNeedsMainRender: onNeedsMainRender
        )
        worker.requestFrame()
        Thread.sleep(forTimeInterval: 0.1)
        XCTAssertEqual(readCalls(), 0)

        let shown = expectation(description: "visible window renders")
        worker.update(
            session: session,
            layer: nil,
            fontSet: fonts,
            config: config,
            tokens: tokens,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            isFocused: true,
            cursorBlinkOn: true,
            preedit: nil,
            backgroundImage: nil,
            isVisible: true,
            onNeedsMainRender: {
                lock.lock()
                calls += 1
                let count = calls
                lock.unlock()
                if count >= 1 {
                    shown.fulfill()
                }
            }
        )
        worker.requestFrame()
        wait(for: [shown], timeout: 2.0)
        worker.stop()
    }

    func testFontVariationAppliesToFallbackFamily() throws {
        guard TerminalFontSet.hasFamily("Skia"), TerminalFontSet.hasFamily("STIX Two Text") else {
            throw XCTSkip("Variable fallback fonts are not available")
        }
        var base = GuiConfig()
        base.applyText("""
        font-family = Skia
        font-family = STIX Two Text
        """)
        var varied = base
        varied.fontVariations = [FontVariation(id: "wght", value: 800)]
        let plain = TerminalFontSet(config: base, fontSize: 13, scale: 2)
        let variedFonts = TerminalFontSet(config: varied, fontSize: 13, scale: 2)
        let plainSelection = try XCTUnwrap(plain.collection.resolve(text: "α", variant: .regular))
        let variedSelection = try XCTUnwrap(variedFonts.collection.resolve(text: "α", variant: .regular))
        func advance(_ font: CTFont) -> CGFloat {
            let attr = NSAttributedString(
                string: "ααα",
                attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]
            )
            return CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attr), nil, nil, nil))
        }
        XCTAssertEqual(
            CTFontCopyFamilyName(plainSelection.font) as String,
            CTFontCopyFamilyName(variedSelection.font) as String
        )
        XCTAssertGreaterThan(
            abs(advance(plainSelection.font) - advance(variedSelection.font)),
            0.1
        )
    }

}
