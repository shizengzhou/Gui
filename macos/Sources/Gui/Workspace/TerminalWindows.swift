import AppKit
import SwiftUI
import UserNotifications

@MainActor
public final class TerminalWindowManager: NSObject, WorkspaceWindowManaging {
    public static let shared = TerminalWindowManager()
    public static let tabbingIdentifier = "GuiTerminalTabs"

    public var isTerminating = false
    private var store: WorkspaceStore?
    private var controllers: [UUID: TerminalWindowController] = [:]

    override init() {
        super.init()
    }

    var windowControllers: [TerminalWindowController] {
        Array(controllers.values)
    }

    public func showInitialWindowIfNeeded() {
        if store != nil, controllers.isEmpty {
            store?.windowManager = nil
            store = nil
        }

        if let store, let tab = store.activeTab ?? store.tabs.first {
            activateTabWindow(tab.id)
            return
        }

        let loaded = GuiConfig.parseWithDiagnostics()
        let fresh = WorkspaceStore(
            config: loaded.config,
            configDiagnostics: loaded.diagnostics,
            restoreSessionState: true,
            notificationPresenter: UserNotificationPresenter.shared
        )
        fresh.windowManager = self
        store = fresh
        let activeId = fresh.activeTabId
        for (index, tab) in fresh.tabs.enumerated() {
            openTabWindow(for: tab, atIndex: index, select: tab.id == activeId)
        }
        if let active = fresh.tabs.first(where: { $0.id == activeId }) {
            fresh.selectTab(active.id)
        }
    }

    public func hasVisibleWindow() -> Bool {
        controllers.values.contains { $0.window?.isVisible == true }
    }

    // MARK: - WorkspaceWindowManaging

    public func openTabWindow(for tab: TabModel, atIndex index: Int, select: Bool) {
        guard let store, controllers[tab.id] == nil else { return }

        let controller = TerminalWindowController(store: store, tab: tab, manager: self)
        controllers[tab.id] = controller
        guard let window = controller.window as? TerminalTabWindow else { return }

        if let anchor = anchorController(excluding: tab.id), let anchorWindow = anchor.window {
            window.setFrame(anchorWindow.frame, display: false)
            if let group = anchorWindow.tabGroup {
                if let existing = window.tabGroup, existing.windows.contains(window) {
                    existing.removeWindow(window)
                }
                let insertAt = max(0, min(index, group.windows.count))
                group.insertWindow(window, at: insertAt)
                if select {
                    group.selectedWindow = window
                }
            }
            controller.showWindow(nil)
            if select {
                window.makeKeyAndOrderFront(nil)
                store.windowDidBecomeKey(for: tab.id)
            }
            window.ensureTabBarVisible()
        } else {
            if !window.setFrameUsingName("GuiTerminalWindow") {
                window.center()
            }
            window.setFrameAutosaveName("GuiTerminalWindow")
            controller.showWindow(nil)
            window.makeKeyAndOrderFront(nil)
            store.windowDidBecomeKey(for: tab.id)
            window.ensureTabBarVisible()
        }
        store.updateWindowStepResize(for: tab)
    }

    public func activateTabWindow(_ id: UUID) {
        guard let window = controllers[id]?.window else { return }
        if let group = window.tabGroup, group.windows.contains(window), group.selectedWindow !== window {
            group.selectedWindow = window
        }
        window.makeKeyAndOrderFront(nil)
        (window as? TerminalTabWindow)?.ensureTabBarVisible()
        store?.windowDidBecomeKey(for: id)
    }

    public func closeTabWindow(_ id: UUID) {
        guard let window = controllers[id]?.window else { return }
        window.close()
    }

    public func windowForTab(_ id: UUID) -> NSWindow? {
        controllers[id]?.window
    }

    public func detachTabToNewWindow(_ id: UUID) {
        guard let window = controllers[id]?.window else { return }
        if let group = window.tabGroup, group.windows.count > 1 {
            group.removeWindow(window)
        }
        window.makeKeyAndOrderFront(nil)
        store?.windowDidBecomeKey(for: id)
    }

    public func reorderTabWindows() {
        guard let store else { return }
        let desired = store.tabs.compactMap { controllers[$0.id]?.window }
        guard desired.count > 1, let anchor = desired.first, let group = anchor.tabGroup else { return }
        let inGroup = desired.filter { window in
            group.windows.contains(where: { $0 === window })
        }
        guard inGroup.count > 1 else { return }
        let selected = group.selectedWindow

        for window in inGroup.dropFirst() {
            group.removeWindow(window)
        }
        for window in inGroup.dropFirst() {
            group.addWindow(window)
        }
        if let selected, group.windows.contains(where: { $0 === selected }) {
            group.selectedWindow = selected
        }
    }

    public func applyTabBarPolicy() {
        for controller in controllers.values {
            controller.applyWindowAppearance()
        }
    }

    // MARK: - Controller callbacks

    func tabDidBecomeKey(_ id: UUID) {
        if let window = controllers[id]?.window,
           let group = window.tabGroup,
           group.windows.count > 1 {
            let ordered = group.windows.compactMap {
                ($0.windowController as? TerminalWindowController)?.tabId
            }
            if ordered.count > 1 {
                store?.syncTabOrder(ordered)
            }
        }
        store?.windowDidBecomeKey(for: id)
    }

    func tabWindowWillClose(_ id: UUID) {
        controllers.removeValue(forKey: id)
        guard let store else { return }
        store.windowDidClose(id)
        if !isTerminating && !controllers.isEmpty {
            store.saveWindowState()
        }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            for controller in self.controllers.values {
                (controller.window as? TerminalTabWindow)?.ensureTabBarVisible()
            }
        }

        if controllers.isEmpty {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.controllers.isEmpty else { return }
                self.store?.windowManager = nil
                self.store = nil
            }
        }
    }

    private func anchorController(excluding id: UUID) -> TerminalWindowController? {
        if let key = NSApp.keyWindow?.windowController as? TerminalWindowController,
           key.tabId != id, controllers[key.tabId] != nil, key.window?.isVisible == true {
            return key
        }
        if let active = store?.activeTab, active.id != id,
           let controller = controllers[active.id], controller.window?.isVisible == true {
            return controller
        }
        return controllers.values.first { $0.tabId != id && $0.window?.isVisible == true }
    }

    // MARK: - User notifications

    private func locateNotificationTarget(
        userInfo: [AnyHashable: Any]
    ) -> (store: WorkspaceStore, tab: TabModel, pane: TerminalPaneModel)? {
        guard let store else { return nil }
        let tabID = (userInfo["tab"] as? String).flatMap(UUID.init(uuidString:))
        let paneID = (userInfo["pane"] as? String).flatMap(UUID.init(uuidString:))
        let surfaceID = (userInfo["surface"] as? String).flatMap(UUID.init(uuidString:))
        guard let located = store.locatePane(
            paneID: paneID,
            surfaceID: surfaceID,
            tabID: tabID
        ) else { return nil }
        return (store, located.tab, located.pane)
    }

    /// Mirrors Ghostty's `shouldPresentNotification`: `requireFocus == false`
    /// always presents; otherwise the banner is suppressed while the app is
    /// active with this pane focused in its key window.
    func shouldPresentNotification(_ notification: UNNotification) -> Bool {
        let userInfo = notification.request.content.userInfo
        guard let target = locateNotificationTarget(userInfo: userInfo) else { return false }
        let requireFocus = userInfo["requireFocus"] as? Bool ?? true
        if !requireFocus { return true }
        let window = windowForTab(target.tab.id)
        let focused = NSApp.isActive
            && (window?.isKeyWindow ?? false)
            && target.pane.isFocused
        return !focused
    }

    func handleUserNotification(response: UNNotificationResponse) {
        let userInfo = response.notification.request.content.userInfo
        let identifier = response.notification.request.identifier
        guard let target = locateNotificationTarget(userInfo: userInfo) else { return }
        guard target.pane.consumeNotification(identifier: identifier) else { return }

        switch response.actionIdentifier {
        case UNNotificationDefaultActionIdentifier, TerminalNotificationCategory.showAction:
            if target.store.activeTabId != target.tab.id {
                target.store.selectTab(target.tab.id)
            }
            windowForTab(target.tab.id)?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            target.store.focusPane(target.pane.id, in: target.tab)
        case UNNotificationDismissActionIdentifier:
            target.pane.dismissNotification(identifier: identifier)
        default:
            break
        }
    }

    // MARK: - Menu actions

    public var currentStore: WorkspaceStore? {
        store
    }

    @objc public func newTabAction(_ sender: Any?) {
        if store == nil || controllers.isEmpty {
            showInitialWindowIfNeeded()
            return
        }
        _ = store?.newTab()
    }

    @objc public func closeTabAction(_ sender: Any?) {
        currentStore?.performAction("close_tab:this")
    }

    @objc public func performStoreAction(_ sender: Any?) {
        guard let id = (sender as? NSMenuItem)?.representedObject as? String else { return }
        currentStore?.performAction(id)
    }

    @objc public func toggleCommandPaletteAction(_ sender: Any?) {
        currentStore?.toggleCommandPalette()
    }

    @objc public func goToTabAction(_ sender: Any?) {
        guard let slot = (sender as? NSMenuItem)?.tag, slot > 0 else { return }
        currentStore?.selectTab(at: slot - 1)
    }

    @objc public func selectLastTabAction(_ sender: Any?) {
        guard let store = currentStore, let last = store.tabs.last else { return }
        store.selectTab(last.id)
    }

    @objc public func toggleQuickTerminalAction(_ sender: Any?) {
        NotificationCenter.default.post(name: .guiToggleQuickTerminal, object: nil)
    }
}

extension TerminalWindowManager: NSMenuItemValidation {
    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(newTabAction(_:)) { return true }
        if menuItem.action == #selector(toggleQuickTerminalAction(_:)) { return true }
        return NSApp.keyWindow?.windowController is TerminalWindowController && store != nil
    }
}

@MainActor
final class TerminalWindowController: NSWindowController, NSWindowDelegate {
    let tabId: UUID
    let store: WorkspaceStore
    private weak var manager: TerminalWindowManager?

    init(store: WorkspaceStore, tab: TabModel, manager: TerminalWindowManager) {
        self.tabId = tab.id
        self.store = store
        self.manager = manager

        let window = TerminalTabWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1080, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingIdentifier = TerminalWindowManager.tabbingIdentifier
        window.tabbingMode = store.config.tabBarVisibility == .always ? .preferred : .automatic
        window.keepsTabBarVisible = store.config.tabBarVisibility == .always
        window.isMovableByWindowBackground = true
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.minSize = NSSize(width: 420, height: 260)
        window.title = store.windowTitle(for: tab)
        window.displayTitle = store.windowTitle(for: tab)

        let hosting = NSHostingView(rootView: WorkspaceView(store: store, tab: tab))
        hosting.frame = window.contentLayoutRect
        hosting.autoresizingMask = [.width, .height]
        window.contentView = hosting

        super.init(window: window)
        window.delegate = self
        applyWindowAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func newWindowForTab(_ sender: Any?) {
        _ = store.newTab()
    }

    func applyWindowAppearance() {
        guard let window else { return }
        let tokens = store.tokens
        let background = tokens.contentBg().withAlpha(store.config.windowBackgroundOpacity)
        window.backgroundColor = NSColor(background)
        window.isOpaque = store.config.windowBackgroundOpacity >= 0.999
        window.appearance = NSAppearance(named: tokens.windowLight ? .aqua : .darkAqua)
        if let tab = store.tabs.first(where: { $0.id == tabId }) {
            let title = store.windowTitle(for: tab)
            window.title = title
            (window as? TerminalTabWindow)?.displayTitle = title
        }
        let mode: NSWindow.TabbingMode = store.config.tabBarVisibility == .always ? .preferred : .automatic
        if let tabWindow = window as? TerminalTabWindow {
            tabWindow.keepsTabBarVisible = store.config.tabBarVisibility == .always
            if store.config.tabBarVisibility == .always {
                tabWindow.ensureTabBarVisible()
            } else if store.config.tabBarVisibility == .never,
                      let group = window.tabGroup,
                      group.windows.count == 1,
                      group.isTabBarVisible
            {
                tabWindow.toggleTabBar(nil)
            }
        }
        if window.tabbingMode != mode {
            window.tabbingMode = mode
        }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        manager?.tabDidBecomeKey(tabId)
        (window as? TerminalTabWindow)?.ensureTabBarVisible()
    }

    func windowDidBecomeMain(_ notification: Notification) {
        manager?.tabDidBecomeKey(tabId)
        (window as? TerminalTabWindow)?.ensureTabBarVisible()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard let tab = store.tabs.first(where: { $0.id == tabId }) else { return true }
        guard store.confirmCloseIfNeeded([tab]) else { return false }
        if manager?.windowControllers.count == 1 {
            store.saveWindowState()
        }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        manager?.tabWindowWillClose(tabId)
    }
}
