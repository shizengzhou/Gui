import AppKit
import SwiftUI
@preconcurrency import UserNotifications

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, @preconcurrency UNUserNotificationCenterDelegate {
    private var quickObserver: NSObjectProtocol?
    private var settingsObserver: NSObjectProtocol?
    private var keybindingsObserver: NSObjectProtocol?
    private var settingsWindowController: SettingsWindowController?
    private let menuShortcutSync = MenuShortcutSync()

    static func main() {
        // CLI actions (`Gui +ssh`, `Gui +ssh-cache`) must work without
        // starting AppKit; only launch the app for normal invocations.
        let cliArguments = Array(CommandLine.arguments.dropFirst())
        if let first = cliArguments.first, first == "+ssh" || first == "+ssh-cache" {
            exit(GuiCLI.run(cliArguments))
        }

        // Process-global libghostty-vt hooks (PNG decoding) must be installed
        // before any other use of the library.
        GhosttySystemInterface.ensureInstalled()
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        if let icon = Self.loadAppIcon() {
            NSApp.applicationIconImage = icon
        }

        buildMainMenu()
        UserNotificationPresenter.configureNotifications(delegate: self)

        keybindingsObserver = NotificationCenter.default.addObserver(
            forName: .guiKeybindingsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.syncMainMenu()
            }
        }

        quickObserver = NotificationCenter.default.addObserver(
            forName: .guiToggleQuickTerminal,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                QuickTerminalController.shared.toggle()
            }
        }
        settingsObserver = NotificationCenter.default.addObserver(
            forName: .guiOpenSettings,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.showSettingsWindow()
            }
        }

        ConfigDiagnosticsCenter.shared.reloadHandler = {
            TerminalWindowManager.shared.currentStore?.reloadConfigFromDisk()
        }
        TerminalWindowManager.shared.showInitialWindowIfNeeded()
        if let store = TerminalWindowManager.shared.currentStore {
            ConfigDiagnosticsCenter.shared.update(store.configDiagnostics)
            menuShortcutSync.sync(keybinds: store.config.keybinds)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let manager = TerminalWindowManager.shared
        let store = manager.currentStore
        if let store, !store.bypassCloseConfirmation, store.shouldConfirmClosing(store.tabs) {
            guard store.askCloseConfirmation() else { return .terminateCancel }
            store.bypassCloseConfirmation = true
        }
        manager.isTerminating = true
        store?.saveWindowState()
        UserNotificationPresenter.shared.removeAllDelivered()
        return .terminateNow
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let shouldPresent = TerminalWindowManager.shared.shouldPresentNotification(notification)
        completionHandler(shouldPresent ? [.banner, .sound] : [])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        TerminalWindowManager.shared.handleUserNotification(response: response)
        completionHandler()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag && !TerminalWindowManager.shared.hasVisibleWindow() {
            TerminalWindowManager.shared.showInitialWindowIfNeeded()
        }
        return true
    }

    @objc private func showSettings(_ sender: Any?) {
        showSettingsWindow()
    }

    private func showSettingsWindow() {
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController()
        }
        settingsWindowController?.showWindow(nil)
        settingsWindowController?.window?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Menu

    /// Keeps the main menu shortcuts aligned with the active keybind table.
    func syncMainMenu() {
        let keybinds = TerminalWindowManager.shared.currentStore?.config.keybinds ?? GuiConfig.load().keybinds
        menuShortcutSync.sync(keybinds: keybinds)
    }

    func buildMainMenu() {
        let mainMenu = NSMenu()
        let manager = TerminalWindowManager.shared
        let appName = "Gui"
        menuShortcutSync.reset()
        menuShortcutSync.attach(rootMenu: mainMenu)

        func add(_ menu: NSMenu, _ item: NSMenuItem, action: String? = nil) {
            menu.addItem(item)
            if let action {
                menuShortcutSync.register(item, action: action)
            }
        }

        // App menu
        let appMenu = NSMenu()
        let about = NSMenuItem(
            title: "About \(appName)",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        about.target = NSApp
        add(appMenu, about)
        appMenu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(showSettings(_:)), keyEquivalent: ",")
        settings.target = self
        add(appMenu, settings, action: "open_config")
        add(appMenu, menuItem(
            "Open Config File",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "",
            target: manager,
            represented: "open_config_file"
        ), action: "open_config_file")
        appMenu.addItem(.separator())
        add(appMenu, NSMenuItem(title: "Hide \(appName)", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        let hideOthers = NSMenuItem(
            title: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        add(appMenu, hideOthers)
        add(appMenu, NSMenuItem(title: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: ""))
        appMenu.addItem(.separator())
        add(appMenu, NSMenuItem(title: "Quit \(appName)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"), action: "quit")
        let appItem = NSMenuItem(title: appName, action: nil, keyEquivalent: "")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // File menu
        let fileMenu = NSMenu(title: "File")
        add(fileMenu, menuItem("New Window", #selector(TerminalWindowManager.performStoreAction(_:)), "n", target: manager, represented: "new_window"), action: "new_window")
        add(fileMenu, menuItem("New Tab", #selector(TerminalWindowManager.newTabAction(_:)), "t", target: manager), action: "new_tab")
        add(fileMenu, menuItem(
            "Split Right",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "d",
            target: manager,
            represented: "new_split:right"
        ), action: "new_split:right")
        add(fileMenu, menuItem(
            "Split Down",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "d",
            modifiers: [.command, .shift],
            target: manager,
            represented: "new_split:down"
        ), action: "new_split:down")
        add(fileMenu, menuItem(
            "Split Left",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "",
            target: manager,
            represented: "new_split:left"
        ), action: "new_split:left")
        add(fileMenu, menuItem(
            "Split Up",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "",
            target: manager,
            represented: "new_split:up"
        ), action: "new_split:up")
        fileMenu.addItem(.separator())
        add(fileMenu, menuItem(
            "Close Pane",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "w",
            target: manager,
            represented: "close_surface"
        ), action: "close_surface")
        add(fileMenu, menuItem(
            "Close Tab",
            #selector(TerminalWindowManager.closeTabAction(_:)),
            "w",
            modifiers: [.command, .shift],
            target: manager
        ), action: "close_tab:this")
        add(fileMenu, menuItem(
            "Close Window",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "",
            target: manager,
            represented: "close_window"
        ), action: "close_window")
        let fileItem = NSMenuItem(title: "File", action: nil, keyEquivalent: "")
        fileItem.submenu = fileMenu
        mainMenu.addItem(fileItem)

        // Edit menu
        let editMenu = NSMenu(title: "Edit")
        add(editMenu, menuItem("Undo", NSSelectorFromString("undo:"), "z", target: nil))
        add(editMenu, menuItem("Redo", NSSelectorFromString("redo:"), "z", modifiers: [.command, .shift], target: nil))
        editMenu.addItem(.separator())
        add(editMenu, menuItem("Cut", NSSelectorFromString("cut:"), "x", target: nil))
        add(editMenu, menuItem("Copy", NSSelectorFromString("copy:"), "c", target: nil), action: "copy_to_clipboard")
        add(editMenu, menuItem("Paste", NSSelectorFromString("paste:"), "v", target: nil), action: "paste_from_clipboard")
        add(editMenu, menuItem(
            "Paste Selection",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "",
            target: manager,
            represented: "paste_from_selection"
        ), action: "paste_from_selection")
        add(editMenu, menuItem("Delete", NSSelectorFromString("delete:"), "", target: nil))
        add(editMenu, menuItem("Select All", NSSelectorFromString("selectAll:"), "a", target: nil), action: "select_all")
        editMenu.addItem(.separator())
        add(editMenu, menuItem(
            "Find…",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "f",
            target: manager,
            represented: "start_search"
        ), action: "start_search")
        add(editMenu, menuItem(
            "Find Next",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "g",
            target: manager,
            represented: "navigate_search:next"
        ), action: "navigate_search:next")
        add(editMenu, menuItem(
            "Find Previous",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "g",
            modifiers: [.command, .shift],
            target: manager,
            represented: "navigate_search:previous"
        ), action: "navigate_search:previous")
        add(editMenu, menuItem(
            "Use Selection for Find",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "e",
            target: manager,
            represented: "search_selection"
        ), action: "search_selection")
        add(editMenu, menuItem(
            "Hide Find Bar",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "",
            target: manager,
            represented: "end_search"
        ), action: "end_search")
        editMenu.addItem(.separator())
        add(editMenu, menuItem(
            "Clear Screen",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "k",
            target: manager,
            represented: "clear_screen"
        ), action: "clear_screen")
        let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        // View menu
        let viewMenu = NSMenu(title: "View")
        add(viewMenu, menuItem(
            "Command Palette…",
            #selector(TerminalWindowManager.toggleCommandPaletteAction(_:)),
            "p",
            modifiers: [.command, .shift],
            target: manager
        ), action: "toggle_command_palette")
        add(viewMenu, menuItem(
            "Change Theme…",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "",
            target: manager,
            represented: "change_theme"
        ), action: "change_theme")
        viewMenu.addItem(.separator())
        add(viewMenu, menuItem(
            "Toggle Split Zoom",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "\r",
            modifiers: [.command, .shift],
            target: manager,
            represented: "toggle_split_zoom"
        ), action: "toggle_split_zoom")
        add(viewMenu, menuItem(
            "Equalize Splits",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "=",
            modifiers: [.command, .control],
            target: manager,
            represented: "equalize_splits"
        ), action: "equalize_splits")
        viewMenu.addItem(.separator())
        add(viewMenu, menuItem(
            "Focus Previous Split",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "[",
            target: manager,
            represented: "goto_split:previous"
        ), action: "goto_split:previous")
        add(viewMenu, menuItem(
            "Focus Next Split",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "]",
            target: manager,
            represented: "goto_split:next"
        ), action: "goto_split:next")
        for (title, direction) in [
            ("Focus Split Left", "left"), ("Focus Split Right", "right"),
            ("Focus Split Up", "up"), ("Focus Split Down", "down"),
        ] {
            add(viewMenu, menuItem(
                title,
                #selector(TerminalWindowManager.performStoreAction(_:)),
                "",
                target: manager,
                represented: "goto_split:\(direction)"
            ), action: "goto_split:\(direction)")
        }
        for (title, direction) in [
            ("Resize Split Left", "left"), ("Resize Split Right", "right"),
            ("Resize Split Up", "up"), ("Resize Split Down", "down"),
        ] {
            add(viewMenu, menuItem(
                title,
                #selector(TerminalWindowManager.performStoreAction(_:)),
                "",
                target: manager,
                represented: "resize_split:\(direction)"
            ), action: "resize_split:\(direction)")
        }
        viewMenu.addItem(.separator())
        add(viewMenu, menuItem(
            "Previous Tab",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "[",
            modifiers: [.command, .shift],
            target: manager,
            represented: "previous_tab"
        ), action: "previous_tab")
        add(viewMenu, menuItem(
            "Next Tab",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "]",
            modifiers: [.command, .shift],
            target: manager,
            represented: "next_tab"
        ), action: "next_tab")
        for slot in 1...8 {
            add(viewMenu, menuItem(
                "Go to Tab \(slot)",
                #selector(TerminalWindowManager.goToTabAction(_:)),
                String(slot),
                target: manager,
                tag: slot
            ), action: "goto_tab:\(slot)")
        }
        viewMenu.addItem(.separator())
        add(viewMenu, menuItem(
            "Increase Font Size",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "+",
            target: manager,
            represented: "increase_font_size:1"
        ), action: "increase_font_size:1")
        add(viewMenu, menuItem(
            "Decrease Font Size",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "-",
            target: manager,
            represented: "decrease_font_size:1"
        ), action: "decrease_font_size:1")
        add(viewMenu, menuItem(
            "Reset Font Size",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "0",
            target: manager,
            represented: "reset_font_size"
        ), action: "reset_font_size")
        viewMenu.addItem(.separator())
        add(viewMenu, menuItem(
            "Scroll to Selection",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "",
            target: manager,
            represented: "scroll_to_selection"
        ), action: "scroll_to_selection")
        add(viewMenu, menuItem(
            "Toggle Fullscreen",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            "f",
            modifiers: [.command, .control],
            target: manager,
            represented: "toggle_fullscreen"
        ), action: "toggle_fullscreen")
        add(viewMenu, menuItem(
            "Toggle Quick Terminal",
            #selector(TerminalWindowManager.toggleQuickTerminalAction(_:)),
            " ",
            modifiers: [.command, .shift],
            target: manager
        ), action: "toggle_quick_terminal")
        add(viewMenu, menuItem(
            "Reload Configuration",
            #selector(TerminalWindowManager.performStoreAction(_:)),
            ",",
            modifiers: [.command, .shift],
            target: manager,
            represented: "reload_config"
        ), action: "reload_config")
        let viewItem = NSMenuItem(title: "View", action: nil, keyEquivalent: "")
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        // Window menu
        let windowMenu = NSMenu(title: "Window")
        add(windowMenu, menuItem("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m", target: nil))
        add(windowMenu, menuItem("Zoom", #selector(NSWindow.performZoom(_:)), "", target: nil))
        windowMenu.addItem(.separator())
        add(windowMenu, menuItem("Show Tab Bar", #selector(NSWindow.toggleTabBar(_:)), "", target: nil))
        add(windowMenu, menuItem("Show All Tabs", #selector(NSWindow.toggleTabOverview(_:)), "", target: nil))
        windowMenu.addItem(.separator())
        add(windowMenu, menuItem("Select Next Tab", #selector(NSWindow.selectNextTab(_:)), "", target: nil))
        add(windowMenu, menuItem("Select Previous Tab", #selector(NSWindow.selectPreviousTab(_:)), "", target: nil))
        add(windowMenu, menuItem("Next Window", #selector(TerminalWindowManager.performStoreAction(_:)), "", target: manager, represented: "goto_window:next"), action: "goto_window:next")
        add(windowMenu, menuItem("Previous Window", #selector(TerminalWindowManager.performStoreAction(_:)), "", target: manager, represented: "goto_window:previous"), action: "goto_window:previous")
        add(windowMenu, menuItem("Toggle Window Visibility", #selector(TerminalWindowManager.performStoreAction(_:)), "", target: manager, represented: "toggle_visibility"), action: "toggle_visibility")
        add(windowMenu, menuItem("Move Tab to New Window", #selector(NSWindow.moveTabToNewWindow(_:)), "", target: nil))
        add(windowMenu, menuItem("Merge All Windows", #selector(NSWindow.mergeAllWindows(_:)), "", target: nil))
        windowMenu.addItem(.separator())
        add(windowMenu, menuItem("Bring All to Front", #selector(NSApplication.arrangeInFront(_:)), "", target: nil))
        let windowItem = NSMenuItem(title: "Window", action: nil, keyEquivalent: "")
        windowItem.submenu = windowMenu
        mainMenu.addItem(windowItem)
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
        menuShortcutSync.sync(keybinds: GuiConfig.defaultKeybinds)
    }

    private func menuItem(
        _ title: String,
        _ action: Selector?,
        _ key: String,
        modifiers: NSEvent.ModifierFlags = [.command],
        target: AnyObject?,
        represented: Any? = nil,
        tag: Int = 0
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = target
        item.representedObject = represented
        item.tag = tag
        return item
    }

    private static func loadAppIcon() -> NSImage? {
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let img = NSImage(contentsOf: url)
        {
            return img
        }
        let fm = FileManager.default
        var cur = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
        for _ in 0..<6 {
            let icns = cur.appendingPathComponent("src/Gui.macOS/Resources/AppIcon.icns")
            if let img = NSImage(contentsOf: icns) { return img }
            let localIcns = cur.appendingPathComponent("Resources/AppIcon.icns")
            if let img = NSImage(contentsOf: localIcns) { return img }
            let parent = cur.deletingLastPathComponent()
            if parent.path == cur.path { break }
            cur = parent
        }
        return nil
    }
}

@MainActor
final class SettingsWindowController: NSWindowController {
    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 860, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        window.minSize = NSSize(width: 640, height: 440)
        window.toolbarStyle = .unified

        let hosting = NSHostingView(rootView: SettingsView())
        hosting.frame = window.contentLayoutRect
        hosting.autoresizingMask = [.width, .height]
        window.contentView = hosting
        window.center()

        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
