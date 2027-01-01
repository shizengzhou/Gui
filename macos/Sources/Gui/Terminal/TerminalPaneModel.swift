import AppKit
import Foundation
import Observation

@Observable
@MainActor
public final class TerminalPaneModel: Identifiable {
    public let id: UUID
    public let surfaceID: UUID = UUID()
    public var tabID: UUID?
    public let session: GhosttySession
    public let launchCommand: String?

    public var title: String
    public var titleOverride: String?
    public var workingDirectory: String
    public var shellName: String
    public var shellIcon: NSImage?
    public var programStatus: ProgramStatusInfo?
    public var progressReport: TerminalProgressReport?
    public var fontSizeOverride: Double?
    @ObservationIgnored public var cellSizePoints: CGSize?
    @ObservationIgnored public var onCellSizeChanged: (() -> Void)?
    public private(set) var bellActive: Bool = false
    public private(set) var lastCommandFinished: TerminalCommandFinishEvent?
    public var isFocused: Bool = false
    public var exited: Bool = false
    public var restored: Bool = false
    public var holdingAfterExit: Bool = false
    public var isReadOnly: Bool = false
    public var mouseReportingEnabled: Bool = true

    // Injectable notification / timer / bell collaborators. Defaults are
    // inert outside the app or use AppKit only when a bell actually rings.
    @ObservationIgnored public var notificationPresenter: UserNotificationPresenting = NoopUserNotificationPresenter.shared
    @ObservationIgnored public var timerScheduler: TerminalTimerScheduling = RunLoopTimerScheduler.shared
    @ObservationIgnored public var progressHideTimeout: TimeInterval = 15.0
    @ObservationIgnored public var notificationRemovalDelay: TimeInterval = 3.0
    @ObservationIgnored public let bellController = TerminalBellController()
    @ObservationIgnored public var onBellStateChanged: (() -> Void)?
    @ObservationIgnored private var currentConfig: GuiConfig
    @ObservationIgnored private var progressTimer: TerminalTimerCancellable?
    @ObservationIgnored private var notificationIdentifiers: Set<String> = []
    @ObservationIgnored private var notificationRemovalTasks: [String: TerminalTimerCancellable] = [:]

    // In-pane search bar state
    public var searchActive: Bool = false
    public var searchQuery: String = ""
    public var searchTotalMatches: Int = 0
    public var searchSelectedIndex: Int? = nil

    // Link hover preview
    public var hoveredLinkURL: String? = nil
    public var hoveredLinkIsOSC8: Bool = false
    public var hoveredLinkIsPath: Bool = false
    public var hoveredLinkAction: LinkAction = .open

    // Canvas redraw signal
    public var frameRevision: UInt64 = 0

    // Direct frame observers let the canvas redraw without invalidating SwiftUI.
    private final class FrameObserver {
        weak var owner: AnyObject?
        let handler: () -> Void

        init(owner: AnyObject, handler: @escaping () -> Void) {
            self.owner = owner
            self.handler = handler
        }
    }

    private var frameObservers: [FrameObserver] = []
    private var closeObservers: [FrameObserver] = []

    public private(set) var isClosed: Bool = false

    public func observeFrames(owner: AnyObject, _ handler: @escaping () -> Void) {
        guard !isClosed else { return }
        frameObservers.removeAll { $0.owner == nil || $0.owner === owner }
        frameObservers.append(FrameObserver(owner: owner, handler: handler))
    }

    public func removeFrameObserver(owner: AnyObject) {
        frameObservers.removeAll { $0.owner == nil || $0.owner === owner }
    }

    /// Registers a view/render owner that must stop before the session is
    /// destroyed. The observer is weak so a view that is already gone cannot
    /// keep the pane alive.
    public func observeClose(owner: AnyObject, _ handler: @escaping () -> Void) {
        guard !isClosed else {
            handler()
            return
        }
        closeObservers.removeAll { $0.owner == nil || $0.owner === owner }
        closeObservers.append(FrameObserver(owner: owner, handler: handler))
    }

    public func removeCloseObserver(owner: AnyObject) {
        closeObservers.removeAll { $0.owner == nil || $0.owner === owner }
    }

    private func notifyFrameObservers() {
        guard !isClosed else { return }
        frameObservers.removeAll { $0.owner == nil }
        for observer in frameObservers {
            observer.handler()
        }
    }

    private func notifyCloseObservers() {
        let observers = closeObservers
        closeObservers.removeAll()
        for observer in observers where observer.owner != nil {
            observer.handler()
        }
    }

    // Weak callback to focus the NSView canvas when SwiftUI activates this pane
    public var requestCanvasFocus: (() -> Void)?
    public var requestCloseHeld: (() -> Void)?

    private var cwdTimer: Timer?
    private let initialWorkingDirectory: String

    public init(
        id: UUID = UUID(),
        config: GuiConfig,
        theme: TerminalTheme,
        command: String? = nil,
        workingDirectory: String? = nil,
        fontSizeOverride: Double? = nil,
        restoredText: String? = nil,
        restoredBanner: String = "",
        restored: Bool = false
    ) {
        self.id = id
        self.currentConfig = config
        self.launchCommand = command
        self.restored = restored
        self.fontSizeOverride = fontSizeOverride
        let startDir = workingDirectory ?? config.effectiveWorkingDirectory
        let startCmd = command ?? config.effectiveShell
        self.initialWorkingDirectory = startDir
        self.workingDirectory = startDir
        self.shellName = URL(fileURLWithPath: startCmd.split(separator: " ").first.map(String.init) ?? "/bin/zsh").lastPathComponent
        self.title = Self.shortPath(startDir)

        self.session = GhosttySession(cols: 80, rows: 24, theme: theme)
        self.session.applyConfig(config, theme: theme)
        if let restoredText {
            self.session.prepareRestored(text: restoredText, banner: restoredBanner)
        }

        self.session.onFrameDirty = { [weak self] in
            self?.frameRevision &+= 1
            self?.notifyFrameObservers()
        }
        self.session.onTitleChanged = { [weak self] newTitle in
            guard let self, !newTitle.isEmpty else { return }
            self.title = newTitle
        }
        self.session.onPwdChanged = { [weak self] newPwd in
            guard let self, !newPwd.isEmpty else { return }
            self.workingDirectory = newPwd
        }
        self.session.onProgramStatusChanged = { [weak self] status in
            self?.programStatus = status
        }
        self.session.onProgressReport = { [weak self] report in
            self?.applyProgressReport(report)
        }
        self.session.onDesktopNotification = { [weak self] notification in
            self?.presentDesktopNotification(
                title: notification.title,
                body: notification.body,
                requireFocus: true
            )
        }
        self.session.onCommandFinished = { [weak self] event in
            self?.handleCommandFinished(event)
        }
        self.session.onBell = { [weak self] in
            self?.ringBell()
        }
        self.session.onExited = { [weak self] _ in
            self?.exited = true
        }
        self.session.onReset = { [weak self] in
            guard let self else { return }
            // RIS clears the terminal's own title, pwd, search and program
            // status. The library does not invoke the title/pwd callbacks for
            // cleared values, so the host mirrors the cleared state here.
            self.searchActive = false
            self.searchQuery = ""
            self.searchTotalMatches = 0
            self.searchSelectedIndex = nil
            self.programStatus = nil
            self.clearProgressReport()
            self.clearBell()
            self.lastCommandFinished = nil
            self.workingDirectory = self.initialWorkingDirectory
            self.title = Self.shortPath(self.initialWorkingDirectory)
            self.frameRevision &+= 1
            self.notifyFrameObservers()
        }

        self.session.startShell(command: startCmd, workingDirectory: startDir)
        self.shellIcon = NSWorkspace.shared.icon(forFile: self.session.executablePath)

        startCwdPolling()
    }

    public var commandRunning: Bool {
        if exited { return false }
        if session.shellIntegrationEngaged {
            return session.commandRunning
        }
        return session.hasForegroundChild
    }

    public var displayPath: String {
        Self.shortPath(workingDirectory)
    }

    public var workspaceName: String {
        let trimmed = workingDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == FileManager.default.homeDirectoryForCurrentUser.path {
            return NSUserName()
        }
        return URL(fileURLWithPath: trimmed).lastPathComponent
    }

    public var headerTitle: String {
        if let override = titleOverride, !override.isEmpty {
            return override
        }
        if !title.isEmpty && title != shellName && title != displayPath {
            return title
        }
        return "\(shellName) \(displayPath)"
    }

    public func effectiveFontSize(config: GuiConfig) -> Double {
        fontSizeOverride ?? config.fontSize
    }

    public func adjustFontSize(delta: Double, config: GuiConfig) {
        let current = effectiveFontSize(config: config)
        fontSizeOverride = min(72.0, max(6.0, current + delta))
        frameRevision &+= 1
        notifyFrameObservers()
    }

    public func resetFontSize() {
        fontSizeOverride = nil
        frameRevision &+= 1
        notifyFrameObservers()
    }

    /// Ghostty `set_font_size`: sets the font size in points clamped to
    /// 1...255 and records a manual override.
    public func setFontSize(_ points: Double) {
        guard points.isFinite else { return }
        fontSizeOverride = min(255.0, max(1.0, points))
        frameRevision &+= 1
        notifyFrameObservers()
    }

    public func updateCellSizePoints(_ size: CGSize?) {
        guard let size, size.width > 0, size.height > 0 else { return }
        guard cellSizePoints != size else { return }
        cellSizePoints = size
        onCellSizeChanged?()
    }

    public func clearHoveredLink() {
        hoveredLinkURL = nil
        hoveredLinkIsOSC8 = false
        hoveredLinkIsPath = false
        hoveredLinkAction = .open
    }

    public func shouldShowLinkPreview(config: GuiConfig) -> Bool {
        guard let url = hoveredLinkURL, !url.isEmpty else { return false }
        return config.linkPreviews.showsPreview(isOSC8: hoveredLinkIsOSC8)
    }

    public func updateSearch(_ query: String) {
        searchQuery = query
        let res = session.updateSearch(needle: query)
        searchSelectedIndex = res.selectedIndex
        searchTotalMatches = res.total
    }

    /// Ghostty `search:<text>`: starts a search if needed and replaces the
    /// query. An empty string cancels the search without closing the bar.
    public func search(text: String) {
        if text.isEmpty {
            searchQuery = ""
            let res = session.updateSearch(needle: "")
            searchSelectedIndex = res.selectedIndex
            searchTotalMatches = res.total
            return
        }
        searchActive = true
        updateSearch(text)
    }

    /// Ghostty `set_surface_title`: empty resets the title override.
    public func setSurfaceTitle(_ title: String) {
        titleOverride = title.isEmpty ? nil : title
    }

    public func searchSelection() {
        guard let text = session.copySelection(trimTrailingSpaces: false)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty
        else { return }
        let firstLine = text.split(whereSeparator: { $0 == "\n" || $0 == "\r" }).first.map(String.init) ?? text
        searchActive = true
        updateSearch(firstLine)
    }

    public func nextSearchMatch() {
        let res = session.searchNext()
        searchSelectedIndex = res.selectedIndex
        searchTotalMatches = res.total
    }

    public func previousSearchMatch() {
        let res = session.searchPrevious()
        searchSelectedIndex = res.selectedIndex
        searchTotalMatches = res.total
    }

    public func closeSearch() {
        searchActive = false
        searchQuery = ""
        searchTotalMatches = 0
        searchSelectedIndex = nil
        _ = session.updateSearch(needle: "")
        requestCanvasFocus?()
    }

    public func applyConfig(_ config: GuiConfig, theme: TerminalTheme) {
        currentConfig = config
        session.applyConfig(config, theme: theme)
    }

    public var bellFeatures: BellFeatures {
        currentConfig.bellFeatures
    }

    public var bellHooks: TerminalBellHooks {
        get { bellController.hooks }
        set { bellController.hooks = newValue }
    }

    public var notificationSubtitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return headerTitle
    }

    /// Focus propagation from `TerminalCanvasView` (effective pane focus:
    /// pane selected, window key and app active). Gaining focus clears the
    /// persistent bell state and any delivered notifications for this pane,
    /// matching Ghostty's `focusDidChange`.
    public func setFocused(_ focused: Bool) {
        let wasFocused = isFocused
        isFocused = focused
        guard focused, !wasFocused else { return }
        clearBell()
        removeDeliveredNotifications()
    }

    public func close() {
        guard !isClosed else { return }
        isClosed = true
        cwdTimer?.invalidate()
        cwdTimer = nil
        progressTimer?.cancel()
        progressTimer = nil
        clearBell()
        removeDeliveredNotifications()
        // Unbind every view/render subscription and stop its timers/IO before
        // the host session starts its Closing transition.
        notifyCloseObservers()
        frameObservers.removeAll()
        requestCanvasFocus = nil
        requestCloseHeld = nil
        onBellStateChanged = nil
        onCellSizeChanged = nil
        session.detachUI()
        session.close()
        // Pump the run loop on main so a deferred final release (an in-flight
        // confirmation or parser task that needs main) can complete here
        // instead of leaving the pane half-closed.
        _ = session.waitUntilClosed(timeout: 5)
    }

    private func startCwdPolling() {
        cwdTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.exited, !self.isClosed else { return }
                if let cwd = self.session.pollWorkingDirectory(), cwd != self.workingDirectory {
                    self.workingDirectory = cwd
                }
            }
        }
    }

    // MARK: - Bell

    /// Rings the terminal bell through the configured `bell-features`
    /// effects and activates the persistent bell state (title prefix, border
    /// and Dock badge). BEL, command-finish bells and other callers share
    /// this pipeline.
    public func ringBell() {
        let config = currentConfig
        bellController.perform(
            features: config.bellFeatures,
            audioPath: config.bellAudioPath,
            audioVolume: config.bellAudioVolume
        )
        if !bellActive {
            bellActive = true
            onBellStateChanged?()
        }
    }

    /// Clears the persistent bell state. Ghostty clears this when the surface
    /// gains focus or receives a key press.
    public func clearBell() {
        guard bellActive else { return }
        bellActive = false
        onBellStateChanged?()
    }

    // MARK: - Progress reports (OSC 9;4)

    public func applyProgressReport(_ report: TerminalProgressReport?) {
        guard let report, report.state != .remove else {
            clearProgressReport()
            return
        }
        progressReport = report
        progressTimer?.cancel()
        progressTimer = timerScheduler.schedule(after: progressHideTimeout) { [weak self] in
            self?.clearProgressReport()
        }
    }

    public func clearProgressReport() {
        progressTimer?.cancel()
        progressTimer = nil
        if progressReport != nil {
            progressReport = nil
        }
    }

    // MARK: - Desktop notifications

    /// Presents a notification through the pane's injectable presenter.
    /// `requireFocus` matches Ghostty: OSC 9/777 requires the pane to be
    /// unfocused to be shown while the app is active, command-finish
    /// notifications always present.
    public func presentDesktopNotification(
        title: String,
        body: String,
        requireFocus: Bool
    ) {
        let request = TerminalNotificationRequest(
            title: title,
            subtitle: notificationSubtitle,
            body: body,
            requireFocus: requireFocus,
            paneID: id,
            tabID: tabID,
            surfaceID: surfaceID
        )
        notificationPresenter.present(request)
        notificationIdentifiers.insert(request.identifier)
        if isFocused {
            scheduleNotificationRemoval(identifier: request.identifier)
        }
    }

    private func scheduleNotificationRemoval(identifier: String) {
        notificationRemovalTasks[identifier]?.cancel()
        notificationRemovalTasks[identifier] = timerScheduler.schedule(
            after: notificationRemovalDelay
        ) { [weak self] in
            guard let self else { return }
            self.notificationRemovalTasks.removeValue(forKey: identifier)
            self.notificationIdentifiers.remove(identifier)
            self.notificationPresenter.removeDelivered(identifiers: [identifier])
        }
    }

    private func removeDeliveredNotifications() {
        guard !notificationIdentifiers.isEmpty || !notificationRemovalTasks.isEmpty else { return }
        for task in notificationRemovalTasks.values {
            task.cancel()
        }
        notificationRemovalTasks.removeAll()
        let identifiers = Array(notificationIdentifiers)
        notificationIdentifiers.removeAll()
        if !identifiers.isEmpty {
            notificationPresenter.removeDelivered(identifiers: identifiers)
        }
    }

    /// Marks a notification response as handled for this pane. Returns false
    /// when this pane no longer tracks the notification identifier.
    @discardableResult
    public func consumeNotification(identifier: String) -> Bool {
        notificationRemovalTasks[identifier]?.cancel()
        notificationRemovalTasks.removeValue(forKey: identifier)
        return notificationIdentifiers.remove(identifier) != nil
    }

    public func dismissNotification(identifier: String) {
        notificationRemovalTasks[identifier]?.cancel()
        notificationRemovalTasks.removeValue(forKey: identifier)
        notificationIdentifiers.remove(identifier)
        notificationPresenter.removeDelivered(identifiers: [identifier])
    }

    // MARK: - Command finish

    private func handleCommandFinished(_ event: TerminalCommandFinishEvent) {
        lastCommandFinished = event
        let config = currentConfig
        switch config.notifyOnCommandFinish {
        case .never:
            return
        case .unfocused:
            if isFocused { return }
        case .always:
            break
        }
        guard event.duration.nanoseconds >= config.notifyOnCommandFinishAfter.nanoseconds else {
            return
        }
        let actions = config.notifyOnCommandFinishAction
        if actions.bell {
            ringBell()
        }
        if actions.notify {
            let message = CommandFinishNotification.message(for: event)
            presentDesktopNotification(
                title: message.title,
                body: message.body,
                requireFocus: false
            )
        }
    }

    public static func shortPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + String(path.dropFirst(home.count))
        }
        return path.isEmpty ? "~" : path
    }
}
