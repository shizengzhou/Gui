import AppKit
import Foundation
import GuiCoreFFI
import Observation

public extension Notification.Name {
    static let guiConfigDidChange = Notification.Name("com.gui.mac.configDidChange")
    static let guiOpenSettings = Notification.Name("com.gui.mac.openSettings")
    static let guiToggleQuickTerminal = Notification.Name("com.gui.mac.toggleQuickTerminal")
    static let guiKeybindingsDidChange = Notification.Name("com.gui.mac.keybindingsDidChange")
}

public enum WorkingDirectoryInheritance: Equatable, Sendable {
    case tab
    case window
}

public enum PaletteMode: Equatable, Sendable {
    case commands
    case themes
}

@MainActor
public protocol WorkspaceWindowManaging: AnyObject {
    func openTabWindow(for tab: TabModel, atIndex index: Int, select: Bool)
    func activateTabWindow(_ id: UUID)
    func closeTabWindow(_ id: UUID)
    func windowForTab(_ id: UUID) -> NSWindow?
    func detachTabToNewWindow(_ id: UUID)
    func reorderTabWindows()
    func applyTabBarPolicy()
}

public extension WorkspaceWindowManaging {
    func windowForTab(_ id: UUID) -> NSWindow? { nil }
    func detachTabToNewWindow(_ id: UUID) {}
    func reorderTabWindows() {}
    func applyTabBarPolicy() {}
}

@Observable
@MainActor
public final class TabModel: Identifiable {
    public let id: UUID
    public var titleOverride: String?
    public var windowTitleOverride: String?
    public var root: SplitNode
    public var panes: [UUID: TerminalPaneModel]
    public var focusedPaneId: UUID
    public var zoomed: Bool = false
    public var layoutRevision: UInt64 = 0

    // Per-window transient UI state (one native window per tab).
    public var paletteVisible: Bool = false
    public var paletteMode: PaletteMode = .commands
    public var renaming: Bool = false
    public var renameDraft: String = ""
    public var pendingPasteText: String? = nil
    public var draggingPaneId: UUID? = nil
    public var dropTargetPaneId: UUID? = nil
    public var dropZone: DropZone? = nil

    public init(id: UUID = UUID(), initialPane: TerminalPaneModel) {
        self.id = id
        self.root = SplitNode(paneId: initialPane.id)
        self.panes = [initialPane.id: initialPane]
        self.focusedPaneId = initialPane.id
        initialPane.tabID = id
    }

    public init(
        id: UUID = UUID(),
        root: SplitNode,
        panes: [UUID: TerminalPaneModel],
        focusedPaneId: UUID,
        zoomed: Bool = false,
        titleOverride: String? = nil,
        windowTitleOverride: String? = nil
    ) {
        self.id = id
        self.root = root
        self.panes = panes
        self.focusedPaneId = focusedPaneId
        self.zoomed = zoomed
        self.titleOverride = titleOverride
        self.windowTitleOverride = windowTitleOverride
        for pane in panes.values {
            pane.tabID = id
        }
    }

    public var focusedPane: TerminalPaneModel? {
        panes[focusedPaneId] ?? panes.values.first
    }

    public var displayTitle: String {
        if let override = titleOverride, !override.isEmpty {
            return override
        }
        return focusedPane?.headerTitle ?? "Terminal"
    }

    public var highestPriorityStatus: ProgramStatusInfo? {
        var best: ProgramStatusInfo?
        func rank(_ s: ProgramState) -> Int {
            switch s {
            case .blocked: return 4
            case .error: return 3
            case .working: return 2
            case .done: return 1
            case .idle: return 0
            }
        }
        for pane in panes.values {
            guard let status = pane.programStatus, status.isVisibleBadge else { continue }
            if let existing = best {
                if rank(status.state) > rank(existing.state) {
                    best = status
                }
            } else {
                best = status
            }
        }
        return best
    }

    public var paneCount: Int { panes.count }

    /// True when any pane in this window/tab has an active bell. Mirrors
    /// Ghostty's per-controller aggregate `bell` published property.
    public var hasActiveBell: Bool {
        panes.values.contains { $0.bellActive }
    }
}

@Observable
@MainActor
public final class WorkspaceStore {
    public var config: GuiConfig
    public private(set) var configDiagnostics: [ConfigDiagnostic]
    public var systemIsLight: Bool
    public var previewTheme: TerminalTheme?

    public var tabs: [TabModel] = []
    public var activeTabId: UUID = UUID()
    public var isQuickMode: Bool
    public var bypassCloseConfirmation = false
    /// Test seam for `write_*_file:open` so tests never launch a real app.
    var openFileURLHandler: ((URL) -> Void)?
    /// Injectable notification presenter shared by every pane in this store.
    @ObservationIgnored public var notificationPresenter: UserNotificationPresenting
    /// Injectable Dock badge writer; nil uses `NSApp.dockTile`.
    @ObservationIgnored public var dockBadgeUpdater: ((String?) -> Void)?
    /// Optional bell hooks propagated to newly created panes (used by tests).
    @ObservationIgnored public var bellHooks: TerminalBellHooks?

    public weak var windowManager: WorkspaceWindowManaging?

    private let stateFile: URL
    private let sessionDirectory: URL

    private nonisolated var configObserverStorage: NSObjectProtocol? {
        get { observerBox.configObserver }
        set { observerBox.configObserver = newValue }
    }
    private let observerBox = ObserverBox()

    private final class ObserverBox: @unchecked Sendable {
        var configObserver: NSObjectProtocol?
        var appearanceObservation: NSKeyValueObservation?
    }

    public init(
        config: GuiConfig = GuiConfig.load(),
        configDiagnostics: [ConfigDiagnostic] = [],
        isQuickMode: Bool = false,
        restoreSessionState: Bool = false,
        stateFile: URL = WindowStateStore.stateFileURL,
        sessionDirectory: URL = WindowStateStore.sessionDirectoryURL,
        notificationPresenter: UserNotificationPresenting? = nil
    ) {
        self.config = config
        self.configDiagnostics = configDiagnostics
        self.isQuickMode = isQuickMode
        self.notificationPresenter = notificationPresenter ?? NoopUserNotificationPresenter.shared
        self.stateFile = stateFile
        self.sessionDirectory = sessionDirectory
        self.systemIsLight = Self.detectSystemIsLight()

        if restoreSessionState,
           !isQuickMode,
           config.windowSaveState != "never",
           let saved = WindowStateStore.load(from: stateFile)
        {
            let restored = restoreTabs(from: saved)
            if !restored.isEmpty {
                self.tabs = restored
                let index = max(0, min(saved.activeTab, restored.count - 1))
                self.activeTabId = restored[index].id
                observeSystemAppearance()
                observeConfigChanges()
                ConfigDiagnosticsCenter.shared.update(configDiagnostics)
                return
            }
        }

        let initialTab = makeTab(command: nil, workingDirectory: nil)
        self.tabs = [initialTab]
        self.activeTabId = initialTab.id

        observeSystemAppearance()
        observeConfigChanges()
        ConfigDiagnosticsCenter.shared.update(configDiagnostics)
    }

    deinit {
        if let obs = observerBox.configObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        observerBox.appearanceObservation?.invalidate()
    }

    public var tokens: ThemeTokens {
        config.resolvedTokens(systemIsLight: systemIsLight, previewTheme: previewTheme)
    }

    public var strings: Strings {
        Strings(language: config.language)
    }

    /// The current menu-style shortcut label for an action id, derived from
    /// the active keybind table.
    public func shortcutLabel(forActionID actionID: String) -> String? {
        config.keybinds.menuShortcutLabel(forActionID: actionID)
    }

    public var effectiveCompact: Bool {
        isQuickMode ? true : config.compact
    }

    public var windowTitle: String {
        guard let tab = activeTab else { return config.windowTitle.isEmpty ? "Gui" : config.windowTitle }
        return windowTitle(for: tab)
    }

    public func windowTitle(for tab: TabModel) -> String {
        let base: String
        if let override = tab.windowTitleOverride, !override.isEmpty {
            base = override
        } else {
            base = config.windowTitle.isEmpty ? tab.displayTitle : config.windowTitle
        }
        // Ghostty's computeTitle: prefix the bell once a surface in this
        // window/tab has an active bell and bell-features includes title.
        if config.bellFeatures.title && tab.hasActiveBell {
            return "🔔 \(base)"
        }
        return base
    }

    public var activeTab: TabModel? {
        tabs.first(where: { $0.id == activeTabId }) ?? tabs.first
    }

    public var focusedPane: TerminalPaneModel? {
        activeTab?.focusedPane
    }

    // MARK: - Tabs

    public static func inheritedWorkingDirectory(
        kind: WorkingDirectoryInheritance,
        source: String?,
        config: GuiConfig
    ) -> String? {
        let enabled: Bool
        switch kind {
        case .tab: enabled = config.tabInheritWorkingDirectory
        case .window: enabled = config.windowInheritWorkingDirectory
        }
        guard enabled, let cwd = source, !cwd.isEmpty else { return nil }
        return cwd
    }

    public func updateWindowStepResize(for tab: TabModel? = nil) {
        let target = tab ?? activeTab
        guard let target, let window = windowManager?.windowForTab(target.id) else { return }
        WindowStepResize.apply(
            to: window,
            enabled: config.windowStepResize,
            cellSize: target.focusedPane?.cellSizePoints
        )
    }

    private func updateWindowStepResize(forPane paneId: UUID) {
        guard let tab = tabs.first(where: { $0.panes[paneId] != nil }),
              tab.focusedPaneId == paneId
        else { return }
        updateWindowStepResize(for: tab)
    }

    private func updateAllWindowStepResize() {
        for tab in tabs {
            updateWindowStepResize(for: tab)
        }
    }

    @discardableResult
    public func newTab(
        command: String? = nil,
        workingDirectory: String? = nil,
        inheritance: WorkingDirectoryInheritance = .tab
    ) -> TabModel {
        let inheritedCwd: String?
        if let workingDirectory {
            inheritedCwd = workingDirectory
        } else {
            inheritedCwd = Self.inheritedWorkingDirectory(
                kind: inheritance,
                source: focusedPane?.workingDirectory,
                config: config
            )
        }
        TerminalMouseVisibility.shared.show()

        let tab = makeTab(command: command, workingDirectory: inheritedCwd)
        if config.newTabPosition == "end" {
            tabs.append(tab)
        } else if let idx = tabs.firstIndex(where: { $0.id == activeTabId }) {
            tabs.insert(tab, at: idx + 1)
        } else {
            tabs.append(tab)
        }
        activeTabId = tab.id
        let index = tabs.firstIndex(where: { $0.id == tab.id }) ?? max(0, tabs.count - 1)
        windowManager?.openTabWindow(for: tab, atIndex: index, select: true)
        updateWindowStepResize(for: tab)
        focusActivePane()
        return tab
    }

    public func selectTab(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        activeTabId = id
        windowManager?.activateTabWindow(id)
        updateWindowStepResize(for: tab)
        focusActivePane()
    }

    public func selectTab(at index: Int) {
        guard index >= 0 && index < tabs.count else { return }
        selectTab(tabs[index].id)
    }

    public func cycleTab(delta: Int) {
        guard tabs.count > 1, let idx = tabs.firstIndex(where: { $0.id == activeTabId }) else { return }
        let next = (idx + delta + tabs.count) % tabs.count
        selectTab(tabs[next].id)
    }

    public func closeTab(_ id: UUID, confirm: Bool = true) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        let tab = tabs[idx]
        if confirm && !confirmCloseIfNeeded([tab]) { return }
        if !isQuickMode && tabs.count == 1 {
            saveWindowState()
        }
        for pane in tab.panes.values {
            pane.close()
        }
        tabs.remove(at: idx)
        if tabs.isEmpty {
            if isQuickMode {
                let fresh = makeTab(command: nil, workingDirectory: nil)
                tabs = [fresh]
                activeTabId = fresh.id
                focusActivePane()
            } else {
                windowManager?.closeTabWindow(id)
            }
            syncBellPresentation()
            return
        }
        if activeTabId == id {
            activeTabId = tabs[min(idx, tabs.count - 1)].id
        }
        windowManager?.closeTabWindow(id)
        focusActivePane()
        syncBellPresentation()
    }

    public func closeOtherTabs(keeping id: UUID, confirm: Bool = true) {
        guard tabs.contains(where: { $0.id == id }) else { return }
        let closing = tabs.filter { $0.id != id }
        if confirm && !confirmCloseIfNeeded(closing) { return }
        for tab in closing {
            for pane in tab.panes.values { pane.close() }
        }
        tabs.removeAll(where: { $0.id != id })
        activeTabId = id
        for tab in closing { windowManager?.closeTabWindow(tab.id) }
        focusActivePane()
        syncBellPresentation()
    }

    public func closeTabsToRight(of id: UUID, confirm: Bool = true) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }), idx + 1 < tabs.count else { return }
        let closing = Array(tabs[(idx + 1)...])
        if confirm && !confirmCloseIfNeeded(closing) { return }
        for tab in closing {
            for pane in tab.panes.values { pane.close() }
        }
        tabs.removeSubrange((idx + 1)...)
        let activeWasClosed = !tabs.contains(where: { $0.id == activeTabId })
        if activeWasClosed {
            activeTabId = id
        }
        for tab in closing { windowManager?.closeTabWindow(tab.id) }
        if activeWasClosed {
            windowManager?.activateTabWindow(id)
        }
        focusActivePane()
        syncBellPresentation()
    }

    public func windowDidBecomeKey(for id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        if activeTabId != id {
            activeTabId = id
        }
        // Ghostty clears the bell when the focused surface gains focus.
        tab.focusedPane?.clearBell()
        updateWindowStepResize(for: tab)
        focusActivePane()
        syncBellPresentation()
    }

    /// Mirrors the native tab bar order (after a tab drag) back into the model list.
    public func syncTabOrder(_ ids: [UUID]) {
        let grouped = ids.compactMap { id in tabs.first(where: { $0.id == id }) }
        guard !grouped.isEmpty else { return }
        let groupedIds = Set(grouped.map(\.id))
        let others = tabs.filter { !groupedIds.contains($0.id) }
        let reordered = grouped + others
        if reordered.map(\.id) != tabs.map(\.id) {
            tabs = reordered
        }
    }

    /// Called when a native window closes through AppKit (red button, tab close button, ⌘W).
    public func windowDidClose(_ id: UUID) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        let tab = tabs[idx]
        for pane in tab.panes.values {
            pane.close()
        }
        tabs.remove(at: idx)
        if activeTabId == id {
            if idx < tabs.count {
                activeTabId = tabs[idx].id
            } else if let last = tabs.last {
                activeTabId = last.id
            }
        }
        syncBellPresentation()
    }

    public func beginRenameTab(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        tab.renaming = true
        tab.renameDraft = tab.titleOverride ?? tab.displayTitle
    }

    public func commitRenameTab(for tab: TabModel) {
        let trimmed = tab.renameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        tab.titleOverride = trimmed.isEmpty ? nil : trimmed
        tab.renaming = false
        focusActivePane()
    }

    public func cancelRenameTab(for tab: TabModel) {
        tab.renaming = false
    }

    // MARK: - Splits & Panes

    public func splitFocused(direction: SplitDirection) {
        guard let tab = activeTab, let current = tab.focusedPane else { return }
        splitPane(current.id, in: tab, direction: direction)
    }

    public func splitPane(_ paneId: UUID, in tab: TabModel, direction: SplitDirection) {
        let cwd: String? = config.splitInheritWorkingDirectory ? tab.panes[paneId]?.workingDirectory : nil
        TerminalMouseVisibility.shared.show()
        let fontOverride = tab.panes[paneId]?.fontSizeOverride
        let created = makePane(command: nil, workingDirectory: cwd, fontSizeOverride: fontOverride)
        created.tabID = tab.id
        tab.panes[created.id] = created
        _ = tab.root.split(targetPaneId: paneId, newPaneId: created.id, direction: direction)
        tab.zoomed = false
        tab.focusedPaneId = created.id
        tab.layoutRevision &+= 1
        updateWindowStepResize(for: tab)
        focusActivePane()
        syncBellPresentation()
    }

    public func focusPane(_ paneId: UUID, in tab: TabModel? = nil) {
        let targetTab = tab ?? activeTab
        guard let targetTab, targetTab.panes[paneId] != nil else { return }
        if activeTabId != targetTab.id {
            activeTabId = targetTab.id
        }
        targetTab.focusedPaneId = paneId
        updateWindowStepResize(for: targetTab)
        targetTab.panes[paneId]?.requestCanvasFocus?()
    }

    public func closePane(_ paneId: UUID, in tab: TabModel? = nil, confirm: Bool = true) {
        let targetTab = tab ?? activeTab
        guard let targetTab, let pane = targetTab.panes[paneId] else { return }

        if targetTab.panes.count <= 1 {
            closeTab(targetTab.id, confirm: confirm)
            return
        }

        if confirm && needsCloseConfirm(panes: [pane]) && !askCloseConfirmation() {
            return
        }

        pane.close()
        targetTab.panes.removeValue(forKey: paneId)
        if let newRoot = targetTab.root.removing(paneId: paneId) {
            targetTab.root = newRoot
        }
        if targetTab.focusedPaneId == paneId {
            targetTab.focusedPaneId = targetTab.root.allPaneIds().first ?? targetTab.panes.keys.first!
        }
        if targetTab.panes.count <= 1 {
            targetTab.zoomed = false
        }
        targetTab.layoutRevision &+= 1
        updateWindowStepResize(for: targetTab)
        focusActivePane()
        syncBellPresentation()
    }

    // MARK: - Close confirmation

    public func shouldConfirmClosing(_ tabsToClose: [TabModel]) -> Bool {
        needsCloseConfirm(panes: tabsToClose.flatMap { $0.panes.values })
    }

    public func confirmCloseIfNeeded(_ tabsToClose: [TabModel]) -> Bool {
        guard shouldConfirmClosing(tabsToClose) else { return true }
        return askCloseConfirmation()
    }

    public func askCloseConfirmation() -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = strings.closeWarningTitle
        alert.informativeText = strings.closeWarningBody
        alert.addButton(withTitle: strings.closeAction)
        alert.addButton(withTitle: strings.cancel)
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func needsCloseConfirm(panes: [TerminalPaneModel]) -> Bool {
        if isQuickMode || bypassCloseConfirmation || panes.isEmpty { return false }
        switch config.confirmCloseSurface.lowercased() {
        case "false":
            return false
        case "always":
            return true
        default:
            return panes.contains { $0.commandRunning }
        }
    }

    public func toggleZoom() {
        guard let tab = activeTab, tab.panes.count > 1 else { return }
        tab.zoomed.toggle()
        tab.layoutRevision &+= 1
        focusActivePane()
    }

    public func equalizeSplits() {
        guard let tab = activeTab else { return }
        tab.root.equalize()
        tab.layoutRevision &+= 1
    }

    public func cyclePane(delta: Int) {
        guard let tab = activeTab, !tab.zoomed else { return }
        let ids = tab.root.allPaneIds()
        guard ids.count > 1, let idx = ids.firstIndex(of: tab.focusedPaneId) else { return }
        let next = ids[(idx + delta + ids.count) % ids.count]
        focusPane(next, in: tab)
    }

    public func focusPaneTowards(dx: Int, dy: Int) {
        guard let tab = activeTab, !tab.zoomed else { return }
        if let next = tab.root.nearestPane(from: tab.focusedPaneId, dx: dx, dy: dy) {
            focusPane(next, in: tab)
        }
    }

    public func movePane(_ sourceId: UUID, onto targetId: UUID, zone: DropZone, in tab: TabModel) {
        guard sourceId != targetId, !tab.zoomed else { return }
        guard tab.panes[sourceId] != nil, tab.panes[targetId] != nil else { return }
        guard let pruned = tab.root.removing(paneId: sourceId) else { return }
        tab.root = pruned
        _ = tab.root.split(targetPaneId: targetId, newPaneId: sourceId, direction: zone.splitDirection)
        tab.focusedPaneId = sourceId
        tab.layoutRevision &+= 1
        tab.draggingPaneId = nil
        tab.dropTargetPaneId = nil
        tab.dropZone = nil
        focusPane(sourceId, in: tab)
    }

    public func focusActivePane() {
        DispatchQueue.main.async { [weak self] in
            self?.focusedPane?.requestCanvasFocus?()
        }
    }

    // MARK: - Actions

    public func performAction(_ id: String) {
        if id.hasPrefix("goto_tab:") {
            if let slot = Int(id.dropFirst("goto_tab:".count)) {
                selectTab(at: slot - 1)
            }
            return
        }
        if id.hasPrefix("move_tab:") {
            if let delta = Int(id.dropFirst("move_tab:".count)) {
                moveTab(delta: delta)
            }
            return
        }
        if id.hasPrefix("jump_to_prompt:") {
            if let delta = Int(id.dropFirst("jump_to_prompt:".count)) {
                focusedPane?.session.jumpToPrompt(delta: delta)
            }
            return
        }
        if id.hasPrefix("adjust_selection:") {
            let direction = String(id.dropFirst("adjust_selection:".count))
            if let pane = focusedPane {
                if !pane.session.adjustSelection(direction: direction) {
                    let dx: Int
                    let dy: Int
                    switch direction {
                    case "left": (dx, dy) = (-1, 0)
                    case "right": (dx, dy) = (1, 0)
                    case "up": (dx, dy) = (0, -1)
                    case "down": (dx, dy) = (0, 1)
                    default: return
                    }
                    pane.session.adjustSelection(dx: dx, dy: dy)
                }
            }
            return
        }
        if id.hasPrefix("increase_font_size:") {
            if let delta = Double(id.dropFirst("increase_font_size:".count)), delta.isFinite {
                focusedPane?.adjustFontSize(delta: delta, config: config)
            }
            return
        }
        if id.hasPrefix("decrease_font_size:") {
            if let delta = Double(id.dropFirst("decrease_font_size:".count)), delta.isFinite {
                focusedPane?.adjustFontSize(delta: -delta, config: config)
            }
            return
        }
        if id.hasPrefix("set_font_size:") {
            if let points = Double(id.dropFirst("set_font_size:".count)), points.isFinite {
                focusedPane?.setFontSize(points)
            }
            return
        }
        if id.hasPrefix("search:") {
            let text = String(id.dropFirst("search:".count))
            focusedPane?.search(text: text)
            return
        }
        if id.hasPrefix("scroll_to_row:") {
            if let row = Int(id.dropFirst("scroll_to_row:".count)), row >= 0 {
                focusedPane?.session.scrollToRow(row)
            }
            return
        }
        if id.hasPrefix("scroll_page_fractional:") {
            if let fraction = Double(id.dropFirst("scroll_page_fractional:".count)), fraction.isFinite {
                focusedPane?.session.scrollPageFractional(fraction)
            }
            return
        }
        if id.hasPrefix("scroll_page_lines:") {
            if let lines = Int(id.dropFirst("scroll_page_lines:".count)) {
                focusedPane?.session.scrollPageLines(lines)
            }
            return
        }
        if id.hasPrefix("resize_split:") {
            let param = String(id.dropFirst("resize_split:".count))
            let parts = param.split(separator: ",", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
            let direction = parts.first ?? ""
            let dx: Int
            let dy: Int
            switch direction {
            case "left": (dx, dy) = (-1, 0)
            case "right": (dx, dy) = (1, 0)
            case "up": (dx, dy) = (0, -1)
            case "down": (dx, dy) = (0, 1)
            default: return
            }
            let step: Double
            if parts.count > 1, let amount = Double(parts[1]) {
                // Ghostty's resize amount is in pixels; the Gui split tree
                // stores a ratio. 10 pixels maps to the historic 0.05 step.
                step = min(0.5, max(0.01, amount * 0.005))
            } else {
                step = 0.05
            }
            resizeSplit(dx: dx, dy: dy, step: step)
            return
        }
        if id == "new_split:auto" {
            let direction: SplitDirection
            if let window = activeWindow, window.frame.width < window.frame.height {
                direction = .down
            } else {
                direction = .right
            }
            splitFocused(direction: direction)
            return
        }
        if id.hasPrefix("goto_window:") {
            switch String(id.dropFirst("goto_window:".count)) {
            case "previous": cycleTab(delta: -1)
            case "next": cycleTab(delta: 1)
            default: break
            }
            return
        }
        if id.hasPrefix("set_surface_title:") {
            focusedPane?.setSurfaceTitle(String(id.dropFirst("set_surface_title:".count)))
            return
        }
        if id.hasPrefix("set_tab_title:") {
            let title = String(id.dropFirst("set_tab_title:".count))
            activeTab?.titleOverride = title.isEmpty ? nil : title
            return
        }
        if id.hasPrefix("set_window_title:") {
            let title = String(id.dropFirst("set_window_title:".count))
            if let tab = activeTab {
                tab.windowTitleOverride = title.isEmpty ? nil : title
                if let window = windowManager?.windowForTab(tab.id) {
                    window.title = windowTitle(for: tab)
                }
            }
            return
        }
        if id.hasPrefix("write_screen_file:") {
            let param = String(id.dropFirst("write_screen_file:".count))
            if let (mode, format) = Self.parseWriteAction(param) {
                writeOutputFile(kind: "screen", mode: mode, format: format)
            }
            return
        }
        if id.hasPrefix("write_scrollback_file:") {
            let param = String(id.dropFirst("write_scrollback_file:".count))
            if let (mode, format) = Self.parseWriteAction(param) {
                writeOutputFile(kind: "history", mode: mode, format: format)
            }
            return
        }
        if id.hasPrefix("write_selection_file:") {
            let param = String(id.dropFirst("write_selection_file:".count))
            if let (mode, format) = Self.parseWriteAction(param) {
                writeOutputFile(kind: "selection", mode: mode, format: format)
            }
            return
        }

        switch id {
        // ---- tabs ----
        case "new_tab":
            _ = newTab()
        case "next_tab":
            cycleTab(delta: 1)
        case "previous_tab":
            cycleTab(delta: -1)
        case "last_tab":
            if let last = tabs.last { selectTab(last.id) }
        case "move_tab:-1":
            moveTab(delta: -1)
        case "move_tab:1":
            moveTab(delta: 1)
        case "move_tab_to_new_window":
            if tabs.count > 1, let tab = activeTab {
                windowManager?.detachTabToNewWindow(tab.id)
            }
        case "close_tab:this":
            if let tab = activeTab { closeTab(tab.id) }
        case "close_tab:other":
            if let tab = activeTab { closeOtherTabs(keeping: tab.id) }
        case "close_tab:right":
            if let tab = activeTab { closeTabsToRight(of: tab.id) }
        case "prompt_tab_title":
            if let tab = activeTab { beginRenameTab(tab.id) }

        // ---- panes ----
        case "new_split:right":
            splitFocused(direction: .right)
        case "new_split:down":
            splitFocused(direction: .down)
        case "new_split:left":
            splitFocused(direction: .left)
        case "new_split:up":
            splitFocused(direction: .up)
        case "goto_split:previous":
            cyclePane(delta: -1)
        case "goto_split:next":
            cyclePane(delta: 1)
        case "goto_split:left":
            focusPaneTowards(dx: -1, dy: 0)
        case "goto_split:right":
            focusPaneTowards(dx: 1, dy: 0)
        case "goto_split:up":
            focusPaneTowards(dx: 0, dy: -1)
        case "goto_split:down":
            focusPaneTowards(dx: 0, dy: 1)
        case "resize_split:left":
            resizeSplit(dx: -1, dy: 0)
        case "resize_split:right":
            resizeSplit(dx: 1, dy: 0)
        case "resize_split:up":
            resizeSplit(dx: 0, dy: -1)
        case "resize_split:down":
            resizeSplit(dx: 0, dy: 1)
        case "toggle_split_zoom":
            toggleZoom()
        case "toggle_readonly":
            focusedPane?.isReadOnly.toggle()
        case "equalize_splits":
            equalizeSplits()
        case "close_surface":
            if let pane = focusedPane { closePane(pane.id) }

        // ---- terminal ----
        case "increase_font_size:1":
            focusedPane?.adjustFontSize(delta: 1.0, config: config)
        case "decrease_font_size:1":
            focusedPane?.adjustFontSize(delta: -1.0, config: config)
        case "reset_font_size":
            focusedPane?.resetFontSize()
        case "scroll_to_top":
            focusedPane?.session.scrollToTop()
        case "scroll_to_bottom":
            focusedPane?.session.scrollToBottom()
        case "scroll_to_selection":
            focusedPane?.session.scrollToSelection()
        case "scroll_page_up":
            focusedPane?.session.scrollPage(up: true)
        case "scroll_page_down":
            focusedPane?.session.scrollPage(up: false)
        case "jump_to_prompt:-1":
            focusedPane?.session.jumpToPrompt(delta: -1)
        case "jump_to_prompt:1":
            focusedPane?.session.jumpToPrompt(delta: 1)
        case "select_all":
            if let pane = focusedPane, pane.session.selectAll() {
                // Ghostty's select_all binding uses setSelectionAndCopy.
                SelectionClipboard.copySelectionOnSelect(session: pane.session, config: config)
            }
        case "clear_screen":
            focusedPane?.session.clearScreen()
        case "reset":
            focusedPane?.session.resetTerminal()

        // ---- clipboard ----
        case "copy_to_clipboard", "copy_to_clipboard:mixed":
            guard let pane = focusedPane else { return }
            if pane.session.hasSelection {
                if let text = pane.session.copySelection(trimTrailingSpaces: config.clipboardTrimTrailingSpaces) {
                    // Default copy is Ghostty's mixed format: plain text plus
                    // an HTML representation.
                    writePasteboard(text, html: pane.session.copySelectionHTML())
                    clearSelectionAfterCopy(pane)
                }
            } else if let text = pane.session.copyScreen() {
                writePasteboard(text)
            }
        case "copy_to_clipboard:plain":
            if let pane = focusedPane,
               let text = pane.session.copySelection(trimTrailingSpaces: config.clipboardTrimTrailingSpaces)
            {
                writePasteboard(text)
                clearSelectionAfterCopy(pane)
            }
        case "copy_to_clipboard:vt":
            if let pane = focusedPane,
               let text = pane.session.copySelectionVT()
            {
                writePasteboard(text)
                clearSelectionAfterCopy(pane)
            }
        case "copy_to_clipboard:html":
            if let pane = focusedPane,
               let html = pane.session.copySelectionHTML(),
               let plain = pane.session.copySelection(trimTrailingSpaces: config.clipboardTrimTrailingSpaces)
            {
                writePasteboard(plain, html: html)
                clearSelectionAfterCopy(pane)
            }
        case "copy_url_to_clipboard":
            if let url = focusedPane?.hoveredLinkURL, !url.isEmpty {
                writePasteboard(url)
            }
        case "copy_title_to_clipboard":
            if let pane = focusedPane {
                let title = pane.titleOverride ?? (pane.title.isEmpty ? pane.headerTitle : pane.title)
                if !title.isEmpty { writePasteboard(title) }
            }
        case "paste_from_clipboard":
            pasteFromClipboard()
        case "paste_from_selection":
            pasteFromSelection()
        case "write_screen_file:copy":
            writeScreenFile("copy")
        case "write_screen_file:paste":
            writeScreenFile("paste")
        case "write_screen_file:open":
            writeScreenFile("open")

        // ---- search ----
        case "start_search":
            focusedPane?.searchActive = true
        case "search_selection":
            focusedPane?.searchSelection()
        case "end_search":
            focusedPane?.closeSearch()
        case "navigate_search:next":
            focusedPane?.nextSearchMatch()
        case "navigate_search:previous":
            focusedPane?.previousSearchMatch()

        // ---- window ----
        case "new_window":
            let tab = newTab(inheritance: .window)
            windowManager?.detachTabToNewWindow(tab.id)
        case "toggle_sidebar":
            toggleSidebarVisibility()
        case "toggle_maximize":
            activeWindow?.performZoom(nil)
        case "toggle_fullscreen":
            activeWindow?.toggleFullScreen(nil)
        case "toggle_window_float_on_top":
            if let window = activeWindow {
                window.level = window.level == .floating ? .normal : .floating
            }
        case "reset_window_size":
            if let window = activeWindow {
                window.setFrame(NSRect(x: 0, y: 0, width: 1080, height: 680), display: true)
                window.center()
            }
        case "toggle_mouse_reporting":
            focusedPane?.mouseReportingEnabled.toggle()
        case "prompt_surface_title":
            promptSurfaceTitle()
        case "prompt_window_title":
            promptWindowTitle()
        case "close_window":
            if let window = activeWindow {
                window.close()
            } else if let tab = activeTab {
                closeTab(tab.id)
            }
        case "close_all_windows":
            NSApp.terminate(nil)
        case "change_theme":
            if let tab = activeTab {
                tab.paletteMode = .themes
                tab.paletteVisible = true
            }
        case "toggle_compact":
            config.compact.toggle()
            GuiConfig.saveValue("compact", config.compact ? "true" : "false")
            broadcastConfigChange()
        case "toggle_pane_header":
            config.paneHeader = config.paneHeader == .show ? .hidden : .show
            GuiConfig.saveValue("pane-header", config.paneHeader.rawValue)
            broadcastConfigChange()
        case "toggle_quick_terminal":
            NotificationCenter.default.post(name: .guiToggleQuickTerminal, object: nil)
        case "toggle_visibility":
            if NSApp.isActive {
                if let keyWindow = NSApp.keyWindow, keyWindow.styleMask.contains(.fullScreen) {
                    return
                }
                NSApp.hide(nil)
            } else {
                NSApp.unhide(nil)
                NSApp.activate(ignoringOtherApps: true)
            }

        // ---- app ----
        case "toggle_command_palette":
            toggleCommandPalette()
        case "open_config", "open_config:new_window":
            NotificationCenter.default.post(name: .guiOpenSettings, object: nil)
        case "open_config_file":
            openConfigFile()
        case "reload_config":
            reloadConfigFromDisk()
        case "quit":
            NSApp.terminate(nil)
        default:
            break
        }
    }

    // MARK: - Action helpers

    private var activeWindow: NSWindow? {
        if let id = activeTab?.id, let window = windowManager?.windowForTab(id) {
            return window
        }
        if let window = NSApp.keyWindow, window is TerminalTabWindow {
            return window
        }
        return nil
    }

    private func moveTab(delta: Int) {
        guard let id = activeTab?.id, let from = tabs.firstIndex(where: { $0.id == id }) else { return }
        let to = from + delta
        guard to >= 0, to < tabs.count else { return }
        let tab = tabs.remove(at: from)
        tabs.insert(tab, at: to)
        activeTabId = tab.id
        windowManager?.reorderTabWindows()
    }

    private func resizeSplit(dx: Int, dy: Int, step: Double = 0.05) {
        guard let tab = activeTab, !tab.zoomed, tab.panes.count > 1 else { return }
        if tab.root.resizeDivider(for: tab.focusedPaneId, dx: dx, dy: dy, step: step) {
            tab.layoutRevision &+= 1
        }
    }

    private func toggleSidebarVisibility() {
        let next: TabBarVisibility = config.tabBarVisibility == .always ? .never : .always
        config.tabBarVisibility = next
        GuiConfig.saveValue("window-show-tab-bar", next.rawValue)
        broadcastConfigChange()
        windowManager?.applyTabBarPolicy()
    }

    private func promptSurfaceTitle() {
        guard let pane = focusedPane else { return }
        let initial = pane.titleOverride ?? (pane.title.isEmpty ? pane.headerTitle : pane.title)
        guard let value = promptText(title: strings.changeTerminalTitle, initial: initial) else { return }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        pane.titleOverride = trimmed.isEmpty ? nil : trimmed
        focusActivePane()
    }

    private func promptWindowTitle() {
        guard let tab = activeTab else { return }
        guard let value = promptText(title: strings.changeWindowTitle, initial: windowTitle(for: tab)) else { return }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        tab.windowTitleOverride = trimmed.isEmpty ? nil : trimmed
        focusActivePane()
    }

    private func promptText(title: String, initial: String) -> String? {
        let alert = NSAlert()
        alert.messageText = title
        alert.addButton(withTitle: strings.confirm)
        alert.addButton(withTitle: strings.cancel)
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.stringValue = initial
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        return alert.runModal() == .alertFirstButtonReturn ? field.stringValue : nil
    }

    private func writePasteboard(_ text: String, html: String? = nil) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if let html {
            pasteboard.setString(html, forType: .html)
        }
    }

    private func writeScreenFile(_ mode: String) {
        writeOutputFile(kind: "screen", mode: mode, format: "plain")
    }

    /// Parses Ghostty's `WriteScreen` parameter syntax: `<mode>` or
    /// `<mode>,<format>`, where mode is copy/paste/open and format is
    /// plain/vt/html. Returns nil for invalid input, matching Binding.zig.
    static func parseWriteAction(_ param: String) -> (mode: String, format: String)? {
        let parts = param.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 1 || parts.count == 2 else { return nil }
        let mode = parts[0]
        guard ["copy", "paste", "open"].contains(mode) else { return nil }
        let format = parts.count == 2 ? parts[1] : "plain"
        guard ["plain", "vt", "html"].contains(format) else { return nil }
        return (mode, format)
    }

    private func writeOutputFile(kind: String, mode: String, format: String) {
        guard let pane = focusedPane else { return }
        if mode == "paste", pane.isReadOnly { return }
        let emit: GhosttyFormatterFormat
        switch format {
        case "vt": emit = GHOSTTY_FORMATTER_FORMAT_VT
        case "html": emit = GHOSTTY_FORMATTER_FORMAT_HTML
        default: emit = GHOSTTY_FORMATTER_FORMAT_PLAIN
        }
        let text: String?
        switch kind {
        case "screen":
            text = pane.session.formatScreen(emit: emit, trimTrailingSpaces: false)
        case "history":
            text = pane.session.formatHistory(emit: emit, trimTrailingSpaces: false)
        case "selection":
            text = pane.session.formatSelection(emit: emit, trimTrailingSpaces: false)
        default:
            return
        }
        // No selection (or no scrollback / alternate screen) means no file is
        // created and no clipboard, PTY or open side effect happens.
        guard let text else { return }
        let fm = FileManager.default
        let ext = format == "html" ? "html" : "txt"
        let directory = fm.temporaryDirectory
            .appendingPathComponent("gui-write-\(kind)-\(UUID().uuidString)", isDirectory: true)
        let url = directory.appendingPathComponent("\(kind).\(ext)")
        do {
            try fm.createDirectory(
                at: directory,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            try text.write(to: url, atomically: true, encoding: .utf8)
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            return
        }
        switch mode {
        case "copy":
            writePasteboard(url.path)
        case "paste":
            // Ghostty writes the raw path bytes to the PTY without shell
            // quoting or bracketed-paste wrapping.
            pane.session.writeToPty(Data(url.path.utf8))
        case "open":
            if let openFileURLHandler {
                openFileURLHandler(url)
            } else {
                NSWorkspace.shared.open(url)
            }
        default:
            break
        }
    }

    // MARK: - Keybind action support

    /// Whether an action can actually run in the current state. Used by
    /// `performable:` keybinds to decide if the key should be consumed.
    public func canPerformAction(_ id: String, pane: TerminalPaneModel? = nil) -> Bool {
        let p = pane ?? focusedPane
        switch id {
        case "copy_to_clipboard", "copy_to_clipboard:mixed",
             "copy_to_clipboard:plain", "copy_to_clipboard:vt", "copy_to_clipboard:html":
            return p?.session.hasSelection == true
        case "copy_url_to_clipboard":
            return !(p?.hoveredLinkURL ?? "").isEmpty
        case "copy_title_to_clipboard":
            guard let pane = p else { return false }
            let title = pane.titleOverride ?? (pane.title.isEmpty ? pane.headerTitle : pane.title)
            return !title.isEmpty
        case "paste_from_selection":
            return p?.isReadOnly == false && SelectionClipboard.hasSelectionText()
        case "search_selection":
            return !(p?.session.copySelection(trimTrailingSpaces: false)?
                .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        case "end_search", "navigate_search:next", "navigate_search:previous":
            return p?.searchActive == true
        case "scroll_to_selection":
            return p?.session.hasSelection == true
        case "scroll_to_top", "scroll_to_bottom", "scroll_page_up", "scroll_page_down":
            return p != nil
        case "close_surface":
            return p != nil
        case "close_tab:this":
            return activeTab != nil
        case "close_tab:other":
            return tabs.count > 1
        case "close_tab:right":
            guard let id = activeTab?.id, let idx = tabs.firstIndex(where: { $0.id == id }) else { return false }
            return idx + 1 < tabs.count
        case "close_window":
            return activeTab != nil || activeWindow != nil
        case "toggle_split_zoom", "equalize_splits":
            return (activeTab?.panes.count ?? 0) > 1
        case "write_selection_file:copy", "write_selection_file:paste", "write_selection_file:open":
            return p?.session.hasSelection == true
        case "move_tab_to_new_window":
            return tabs.count > 1
        case "next_tab", "previous_tab":
            return tabs.count > 1
        default:
            if id.hasPrefix("adjust_selection:") {
                return p?.session.hasSelection == true
            }
            if id.hasPrefix("goto_split:") {
                return (activeTab?.panes.count ?? 0) > 1
            }
            if id.hasPrefix("write_selection_file:") {
                return p?.session.hasSelection == true
            }
            return true
        }
    }

    /// Dispatches a surface-scoped action to every pane, or falls back to the
    /// normal focused action for app/window-level actions. This implements
    /// the useful part of Ghostty's `all:` prefix for Gui's pane model.
    public func performActionOnAllPanes(_ id: String) {
        let panes = tabs.flatMap { $0.panes.values }
        if id == "toggle_readonly" {
            for pane in panes { pane.isReadOnly.toggle() }
            return
        }
        if id == "toggle_mouse_reporting" {
            for pane in panes { pane.mouseReportingEnabled.toggle() }
            return
        }
        if id == "clear_screen" {
            for pane in panes { pane.session.clearScreen() }
            return
        }
        if id == "select_all" {
            for pane in panes {
                if pane.session.selectAll() {
                    SelectionClipboard.copySelectionOnSelect(session: pane.session, config: config)
                }
            }
            return
        }
        if id == "scroll_to_top" {
            for pane in panes { pane.session.scrollToTop() }
            return
        }
        if id == "scroll_to_bottom" {
            for pane in panes { pane.session.scrollToBottom() }
            return
        }
        if id == "scroll_page_up" || id == "scroll_page_down" {
            let up = id == "scroll_page_up"
            for pane in panes { pane.session.scrollPage(up: up) }
            return
        }
        if id == "reset_font_size" {
            for pane in panes { pane.resetFontSize() }
            return
        }
        if id.hasPrefix("increase_font_size:"), let delta = Double(id.dropFirst("increase_font_size:".count)) {
            for pane in panes { pane.adjustFontSize(delta: delta, config: config) }
            return
        }
        if id.hasPrefix("decrease_font_size:"), let delta = Double(id.dropFirst("decrease_font_size:".count)) {
            for pane in panes { pane.adjustFontSize(delta: -delta, config: config) }
            return
        }
        if id.hasPrefix("set_font_size:"), let points = Double(id.dropFirst("set_font_size:".count)) {
            for pane in panes { pane.setFontSize(points) }
            return
        }
        if id.hasPrefix("search:") {
            let text = String(id.dropFirst("search:".count))
            for pane in panes { pane.search(text: text) }
            return
        }
        if id.hasPrefix("scroll_to_row:"), let row = Int(id.dropFirst("scroll_to_row:".count)), row >= 0 {
            for pane in panes { pane.session.scrollToRow(row) }
            return
        }
        if id.hasPrefix("scroll_page_fractional:"), let f = Double(id.dropFirst("scroll_page_fractional:".count)) {
            for pane in panes { pane.session.scrollPageFractional(f) }
            return
        }
        if id.hasPrefix("scroll_page_lines:"), let lines = Int(id.dropFirst("scroll_page_lines:".count)) {
            for pane in panes { pane.session.scrollPageLines(lines) }
            return
        }
        if id.hasPrefix("jump_to_prompt:"), let delta = Int(id.dropFirst("jump_to_prompt:".count)) {
            for pane in panes { pane.session.jumpToPrompt(delta: delta) }
            return
        }
        if id == "scroll_to_selection" {
            for pane in panes { pane.session.scrollToSelection() }
            return
        }
        if id.hasPrefix("adjust_selection:") {
            let direction = String(id.dropFirst("adjust_selection:".count))
            for pane in panes { _ = pane.session.adjustSelection(direction: direction) }
            return
        }
        performAction(id)
    }

    /// Writes raw bytes to every writable pane (used by `all:` text/csi/esc).
    public func writeToAllPanes(_ data: Data) {
        guard !data.isEmpty else { return }
        for tab in tabs {
            for pane in tab.panes.values where !pane.isReadOnly {
                pane.session.writeToPty(data)
            }
        }
    }


    public func toggleCommandPalette(for tab: TabModel? = nil) {
        guard let target = tab ?? activeTab else { return }
        if target.paletteVisible {
            dismissPalette(for: target)
        } else {
            target.paletteMode = .commands
            target.paletteVisible = true
        }
    }

    public func dismissPalette(for tab: TabModel? = nil) {
        let target = tab ?? activeTab
        target?.paletteVisible = false
        target?.paletteMode = .commands
        if previewTheme != nil {
            previewTheme = nil
            applyThemeToAllPanes(tokens.terminal)
        }
        focusActivePane()
    }

    public func previewThemeDescriptor(_ descriptor: ThemeDescriptor?) {
        guard let descriptor else {
            if previewTheme != nil {
                previewTheme = nil
                applyThemeToAllPanes(tokens.terminal)
            }
            return
        }
        let loaded = ThemeCatalog.shared.load(named: descriptor.name, fallbackLight: descriptor.isLight)
        previewTheme = loaded
        applyThemeToAllPanes(loaded)
    }

    public func commitThemeDescriptor(_ descriptor: ThemeDescriptor, for tab: TabModel? = nil) {
        config.setThemeSide(light: descriptor.isLight, name: descriptor.name)
        GuiConfig.saveValue("theme", config.canonicalThemeValue)
        previewTheme = nil
        applyThemeToAllPanes(tokens.terminal)
        broadcastConfigChange()
        dismissPalette(for: tab)
    }

    private func clearSelectionAfterCopy(_ pane: TerminalPaneModel) {
        guard config.selectionClearOnCopy, pane.session.hasSelection else { return }
        pane.session.clearSelection()
    }

    private func pasteFromClipboard() {
        guard let tab = activeTab,
              let pane = focusedPane,
              !pane.isReadOnly
        else { return }

        let pasteboard = NSPasteboard.general
        if let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [NSURL] {
            let paths = urls.compactMap { $0.path }.filter { !$0.isEmpty }
            if !paths.isEmpty {
                pane.session.pasteText(ClipboardSupport.joinFilePaths(paths))
                return
            }
        }

        let text = pasteboard.string(forType: .string) ?? ""
        if text.isEmpty {
            if !(pasteboard.types?.isEmpty ?? true), pane.session.isBracketedPasteActive {
                pane.session.pasteBracketedEmpty()
            }
            return
        }

        if config.pasteProtection && pasteIsUnsafe(text, pane: pane) {
            tab.pendingPasteText = text
        } else {
            pane.session.pasteText(text)
        }
    }

    private func pasteFromSelection() {
        guard let pane = focusedPane, !pane.isReadOnly else { return }
        guard let text = SelectionClipboard.readSelectionText(), !text.isEmpty else { return }
        if config.pasteProtection && pasteIsUnsafe(text, pane: pane) {
            let tab = activeTab ?? tabs.first(where: { $0.panes[pane.id] != nil })
            tab?.pendingPasteText = text
        } else {
            pane.session.pasteText(text)
        }
    }

    private func pasteIsUnsafe(_ text: String, pane: TerminalPaneModel) -> Bool {
        let safeBracketed = config.pasteBracketedSafe && pane.session.isBracketedPasteActive
        return ClipboardSupport.isUnsafePaste(text) && !safeBracketed
    }

    public func confirmPendingPaste(for tab: TabModel) {
        if let text = tab.pendingPasteText, let pane = tab.focusedPane, !pane.isReadOnly {
            pane.session.pasteText(text)
        }
        tab.pendingPasteText = nil
        focusActivePane()
    }

    public func cancelPendingPaste(for tab: TabModel) {
        tab.pendingPasteText = nil
        focusActivePane()
    }

    public func reloadConfigFromDisk() {
        let result = GuiConfig.parseWithDiagnostics()
        configDiagnostics = result.diagnostics
        applyConfig(result.config)
        ConfigDiagnosticsCenter.shared.update(result.diagnostics)
        NotificationCenter.default.post(name: .guiKeybindingsDidChange, object: self)
    }

    func applyConfig(_ newConfig: GuiConfig) {
        config = newConfig
        applyConfigToAllPanes()
        syncBellPresentation()
        windowManager?.applyTabBarPolicy()
        updateAllWindowStepResize()
    }

    public func openConfigFile() {
        let url = GuiConfig.configFileURL
        let fm = FileManager.default
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let starter = "# Gui configuration (Ghostty format)\nfont-size = 13\ntab-position = top\npane-header = show\n"
            try? starter.write(to: url, atomically: true, encoding: .utf8)
        }
        NSWorkspace.shared.open(url)
    }

    public func broadcastConfigChange() {
        NotificationCenter.default.post(name: .guiConfigDidChange, object: self)
    }

    // MARK: - Window state ("window-save-state")

    public func saveWindowState() {
        guard !isQuickMode, config.windowSaveState != "never" else { return }
        var savedTabs: [SavedTabState] = []
        var snapshots = Set<String>()
        for tab in tabs {
            var focusedPath = ""
            guard let root = captureSplit(
                tab.root,
                panes: tab.panes,
                focusedId: tab.focusedPaneId,
                path: "",
                focusedPath: &focusedPath,
                snapshots: &snapshots
            ) else { continue }
            savedTabs.append(SavedTabState(
                titleOverride: tab.titleOverride,
                zoomed: tab.zoomed,
                focused: focusedPath,
                root: root
            ))
        }

        let activeIndex: Int
        if let idx = tabs.firstIndex(where: { $0.id == activeTabId }), idx < savedTabs.count {
            activeIndex = idx
        } else {
            activeIndex = 0
        }
        guard !savedTabs.isEmpty else { return }
        let state = SavedWindowState(activeTab: activeIndex, tabs: savedTabs)
        if WindowStateStore.save(state, to: stateFile) {
            WindowStateStore.cleanupSnapshots(in: sessionDirectory, keeping: snapshots)
        }
    }

    private func captureSplit(
        _ node: SplitNode,
        panes: [UUID: TerminalPaneModel],
        focusedId: UUID,
        path: String,
        focusedPath: inout String,
        snapshots: inout Set<String>
    ) -> SavedSplitNode? {
        if let paneId = node.paneId, let pane = panes[paneId] {
            if paneId == focusedId { focusedPath = path }
            var snapshotName: String? = nil
            if let data = pane.session.encodeSnapshot(),
               let name = WindowStateStore.writeSnapshot(data, in: sessionDirectory)
            {
                snapshotName = name
                snapshots.insert(name)
            }
            let paneState = SavedPaneState(
                directory: pane.workingDirectory,
                command: pane.launchCommand ?? "",
                autoCommand: pane.launchCommand == nil,
                titleOverride: pane.titleOverride,
                snapshot: snapshotName
            )
            return SavedSplitNode(pane: paneState)
        }

        guard let first = node.first, let second = node.second else { return nil }
        let savedFirst = captureSplit(first, panes: panes, focusedId: focusedId, path: path + "L", focusedPath: &focusedPath, snapshots: &snapshots)
        let savedSecond = captureSplit(second, panes: panes, focusedId: focusedId, path: path + "R", focusedPath: &focusedPath, snapshots: &snapshots)
        guard let savedFirst, let savedSecond else { return savedFirst ?? savedSecond }
        return SavedSplitNode(vertical: node.vertical, ratio: node.ratio, first: savedFirst, second: savedSecond)
    }

    private func restoreTabs(from state: SavedWindowState) -> [TabModel] {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE MMM d HH:mm"
        let banner = strings.restoredBanner(when: formatter.string(from: state.savedAt))

        var result: [TabModel] = []
        for savedTab in state.tabs {
            guard let savedRoot = savedTab.root else { continue }
            var panes: [UUID: TerminalPaneModel] = [:]
            guard let root = restoreSplit(savedRoot, into: &panes, banner: banner) else { continue }
            let ids = root.allPaneIds()
            guard let focusedId = paneAtPath(root, path: savedTab.focused) ?? ids.first,
                  let focusedPane = panes[focusedId]
            else { continue }
            let tab = TabModel(
                root: root,
                panes: panes,
                focusedPaneId: focusedPane.id,
                zoomed: savedTab.zoomed,
                titleOverride: savedTab.titleOverride
            )
            result.append(tab)
        }
        return result
    }

    private func restoreSplit(
        _ saved: SavedSplitNode,
        into panes: inout [UUID: TerminalPaneModel],
        banner: String
    ) -> SplitNode? {
        if let savedPane = saved.pane {
            var directory = savedPane.directory
            if directory.isEmpty || !FileManager.default.fileExists(atPath: directory) {
                directory = config.effectiveWorkingDirectory
            }
            var command: String? = nil
            if !savedPane.autoCommand,
               !savedPane.command.isEmpty,
               Self.commandUsable(savedPane.command, in: directory)
            {
                command = savedPane.command
            }
            var restoredText: String? = nil
            if let snapshotName = savedPane.snapshot,
               let data = WindowStateStore.readSnapshot(named: snapshotName, in: sessionDirectory)
            {
                restoredText = TerminalSnapshot.vtText(from: data)
            }
            let pane = makePane(
                command: command,
                workingDirectory: directory,
                fontSizeOverride: nil,
                restoredText: restoredText,
                restoredBanner: restoredText == nil ? "" : banner,
                restored: true
            )
            pane.titleOverride = savedPane.titleOverride
            panes[pane.id] = pane
            return SplitNode(paneId: pane.id)
        }

        guard let firstSaved = saved.first, let secondSaved = saved.second else { return nil }
        guard let first = restoreSplit(firstSaved, into: &panes, banner: banner) else {
            return restoreSplit(secondSaved, into: &panes, banner: banner)
        }
        guard let second = restoreSplit(secondSaved, into: &panes, banner: banner) else {
            return first
        }
        var ratio = saved.ratio
        if ratio.isNaN || ratio <= 0 || ratio >= 1 { ratio = 0.5 }
        return SplitNode(vertical: saved.vertical, ratio: ratio, first: first, second: second)
    }

    private func paneAtPath(_ root: SplitNode, path: String) -> UUID? {
        var node = root
        for step in path {
            switch step {
            case "L":
                guard let next = node.first else { return nil }
                node = next
            case "R":
                guard let next = node.second else { return nil }
                node = next
            default:
                return nil
            }
        }
        return node.paneId ?? node.allPaneIds().first
    }

    private static func commandUsable(_ command: String, in directory: String) -> Bool {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let token = trimmed.split(separator: " ").first.map(String.init) ?? trimmed
        let expanded = (token as NSString).expandingTildeInPath
        if token.hasPrefix("/") || token.hasPrefix("~") {
            return FileManager.default.isExecutableFile(atPath: expanded)
        }
        if token.contains("/") {
            let path = (directory as NSString).appendingPathComponent(token)
            return FileManager.default.isExecutableFile(atPath: path)
        }
        return true
    }

    // MARK: - Internal helpers

    private func makeTab(command: String?, workingDirectory: String?) -> TabModel {
        let pane = makePane(command: command, workingDirectory: workingDirectory, fontSizeOverride: nil)
        return TabModel(initialPane: pane)
    }

    private func makePane(
        command: String?,
        workingDirectory: String?,
        fontSizeOverride: Double?,
        restoredText: String? = nil,
        restoredBanner: String = "",
        restored: Bool = false
    ) -> TerminalPaneModel {
        let pane = TerminalPaneModel(
            config: config,
            theme: tokens.terminal,
            command: command,
            workingDirectory: workingDirectory,
            fontSizeOverride: fontSizeOverride,
            restoredText: restoredText,
            restoredBanner: restoredBanner,
            restored: restored
        )
        pane.requestCloseHeld = { [weak self, weak pane] in
            guard let self, let pane,
                  let ownerTab = self.tabs.first(where: { $0.panes[pane.id] != nil })
            else { return }
            self.closePane(pane.id, in: ownerTab, confirm: false)
        }
        pane.onBellStateChanged = { [weak self] in
            self?.handleBellStateChanged()
        }
        pane.notificationPresenter = notificationPresenter
        if let bellHooks {
            pane.bellHooks = bellHooks
        }
        pane.onCellSizeChanged = { [weak self, weak pane] in
            guard let self, let pane else { return }
            self.updateWindowStepResize(forPane: pane.id)
        }
        pane.session.onExited = { [weak self, weak pane] code in
            guard let self, let pane else { return }
            pane.exited = true
            let runtime = pane.session.runtime
            let duration = Self.formatDuration(runtime)

            if pane.restored && runtime < 3.0 {
                pane.session.writeNotice(self.strings.restoredExitText(code: code, runtime: duration))
                pane.holdingAfterExit = true
                return
            }
            if self.isAbnormalExit(code: code, runtime: runtime) {
                pane.session.writeNotice(self.strings.abnormalExitText(code: code, runtime: duration))
                pane.holdingAfterExit = true
                return
            }
            if self.config.waitAfterCommand {
                pane.holdingAfterExit = true
                return
            }
            if let ownerTab = self.tabs.first(where: { $0.panes[pane.id] != nil }) {
                self.closePane(pane.id, in: ownerTab, confirm: false)
            }
        }
        return pane
    }

    private func isAbnormalExit(code: Int32, runtime: TimeInterval) -> Bool {
        let threshold = config.abnormalCommandExitRuntime
        if threshold <= 0 || code == 0 || code == -1 { return false }
        return runtime * 1000 < Double(threshold)
    }

    private static func formatDuration(_ seconds: TimeInterval) -> String {
        let ms = seconds * 1000
        if ms < 1000 {
            return String(format: "%.0f ms", ms)
        }
        return String(format: "%.1f s", seconds)
    }

    private func applyThemeToAllPanes(_ theme: TerminalTheme) {
        for tab in tabs {
            for pane in tab.panes.values {
                pane.session.applyTheme(theme)
            }
        }
    }

    private func applyConfigToAllPanes() {
        let theme = tokens.terminal
        for tab in tabs {
            for pane in tab.panes.values {
                pane.applyConfig(config, theme: theme)
            }
        }
    }

    // MARK: - Bell presentation (title / Dock badge)

    /// Number of active-bell windows/tabs. Matches Ghostty's Dock badge,
    /// which counts controllers (one per window/tab) with any belled surface.
    public var activeBellCount: Int {
        tabs.reduce(0) { $0 + ($1.hasActiveBell ? 1 : 0) }
    }

    /// Refreshes native window/tab titles for the bell prefix and updates the
    /// Dock badge from active bell windows when attention is enabled.
    public func syncBellPresentation() {
        for tab in tabs {
            guard let window = windowManager?.windowForTab(tab.id) else { continue }
            let title = windowTitle(for: tab)
            if window.title != title {
                window.title = title
            }
            (window as? TerminalTabWindow)?.displayTitle = title
        }
        let label = Self.dockBadgeLabel(
            activeBellCount: activeBellCount,
            attentionEnabled: config.bellFeatures.attention
        )
        if let dockBadgeUpdater {
            dockBadgeUpdater(label)
        } else if let app = NSApp {
            app.dockTile.badgeLabel = label
            app.dockTile.display()
        }
    }

    /// Ghostty's `setDockBadge` label: nil when attention is off or no
    /// window has a bell, otherwise the count with `99+` as the cap.
    public static func dockBadgeLabel(activeBellCount: Int, attentionEnabled: Bool) -> String? {
        guard attentionEnabled, activeBellCount > 0 else { return nil }
        return activeBellCount > 99 ? "99+" : String(activeBellCount)
    }

    private func handleBellStateChanged() {
        syncBellPresentation()
    }

    /// Finds a pane by notification userInfo ids (pane/surface/tab).
    public func locatePane(
        paneID: UUID? = nil,
        surfaceID: UUID? = nil,
        tabID: UUID? = nil
    ) -> (tab: TabModel, pane: TerminalPaneModel)? {
        let candidateTabs: [TabModel]
        if let tabID, let tab = tabs.first(where: { $0.id == tabID }) {
            candidateTabs = [tab]
        } else {
            candidateTabs = tabs
        }
        for tab in candidateTabs {
            for pane in tab.panes.values {
                if let paneID, pane.id == paneID {
                    return (tab, pane)
                }
                if let surfaceID, pane.surfaceID == surfaceID {
                    return (tab, pane)
                }
            }
        }
        return nil
    }

    private func observeConfigChanges() {
        observerBox.configObserver = NotificationCenter.default.addObserver(
            forName: .guiConfigDidChange,
            object: nil,
            queue: .main
        ) { [weak self] note in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let sender = note.object as? WorkspaceStore, sender === self { return }
                self.reloadConfigFromDisk()
            }
        }
    }

    private func observeSystemAppearance() {
        guard let app = NSApp else { return }
        observerBox.appearanceObservation = app.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let nowLight = Self.detectSystemIsLight()
                if nowLight != self.systemIsLight {
                    self.systemIsLight = nowLight
                    self.applyThemeToAllPanes(self.tokens.terminal)
                }
            }
        }
    }

    private static func detectSystemIsLight() -> Bool {
        let match = NSApp?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua])
        return match == .aqua
    }
}
