import AppKit
import Foundation

/// Pure layout math for the native scrollbar container. The document view is
/// flipped (+Y down), so its origin Y is the top offset of the visible
/// viewport, matching the terminal's row offset from the top of scrollback.
enum TerminalScrollGeometry {
    /// Document height: one cell per row of scrollback plus the viewport's
    /// non-grid padding so the visible grid stays aligned with the surface.
    /// With no scrollback (or on the alternate screen) there is nothing to
    /// scroll, so the document is exactly the viewport height.
    static func documentHeight(
        contentHeight: CGFloat,
        cellHeight: CGFloat,
        scrollbar: TerminalScrollbarState?
    ) -> CGFloat {
        guard contentHeight > 0 else { return max(0, contentHeight) }
        guard cellHeight > 0, let sb = scrollbar, sb.total > sb.len, sb.len >= 0 else {
            return contentHeight
        }
        let padding = max(0, contentHeight - CGFloat(sb.len) * cellHeight)
        return CGFloat(sb.total) * cellHeight + padding
    }

    static func maxClipOriginY(documentHeight: CGFloat, contentHeight: CGFloat) -> CGFloat {
        max(0, documentHeight - contentHeight)
    }

    /// Clip origin for a scrollbar row offset (0 = top of scrollback).
    static func clipOriginY(
        offset: Int,
        cellHeight: CGFloat,
        documentHeight: CGFloat,
        contentHeight: CGFloat
    ) -> CGFloat {
        guard cellHeight > 0 else { return 0 }
        let desired = CGFloat(max(0, offset)) * cellHeight
        return min(max(0, desired), maxClipOriginY(documentHeight: documentHeight, contentHeight: contentHeight))
    }

    /// Row offset for the current clip origin (flipped document coordinates).
    static func row(
        forClipOriginY originY: CGFloat,
        cellHeight: CGFloat,
        documentHeight: CGFloat,
        contentHeight: CGFloat
    ) -> Int {
        guard cellHeight > 0, cellHeight.isFinite else { return 0 }
        let clamped = min(
            max(0, originY),
            maxClipOriginY(documentHeight: documentHeight, contentHeight: contentHeight)
        )
        return Int((clamped / cellHeight).rounded(.towardZero))
    }
}

/// Ghostty's mouse-scroll accumulation (`Surface.scrollCallback`): precision
/// deltas are pixels in points scaled by 2 (SurfaceView_AppKit) and the
/// precision multiplier, discrete wheel ticks are normalized to at least one
/// tick on macOS and multiplied by the cell height and discrete multiplier.
/// Both paths accumulate in points and emit whole rows, keeping the remainder.
struct TerminalScrollWheelAccumulator: Equatable {
    private(set) var pendingY: CGFloat = 0

    mutating func reset() {
        pendingY = 0
    }

    mutating func rows(
        deltaY: CGFloat,
        precise: Bool,
        cellHeight: CGFloat,
        multiplier: MouseScrollMultiplier
    ) -> Int {
        guard deltaY != 0, deltaY.isFinite, cellHeight > 0, cellHeight.isFinite else { return 0 }
        let adjusted: CGFloat
        if precise {
            // Ghostty's SurfaceView applies its subjective 2x speed factor to
            // trackpad deltas before handing them to core.
            adjusted = deltaY * 2.0 * CGFloat(multiplier.precision)
        } else {
            // macOS ramps synthetic wheel ticks (a slow notch is reported as
            // 0.1); Ghostty guarantees at least one unit of movement.
            let tick = deltaY > 0 ? max(deltaY, 1) : min(deltaY, -1)
            adjusted = tick * cellHeight * CGFloat(multiplier.discrete)
        }
        guard adjusted.isFinite else { return 0 }
        let accumulated = pendingY + adjusted
        if abs(accumulated) < cellHeight {
            pendingY = accumulated
            return 0
        }
        let amount = accumulated / cellHeight
        pendingY = accumulated - amount * cellHeight
        return Int(amount.rounded(.towardZero))
    }
}

/// The inner NSScrollView subclass used by the terminal. Wheel events are
/// forwarded to the terminal surface instead of scrolling the document, so
/// the terminal's own scroll handling (mouse reporting, multipliers,
/// momentum) is the single source of truth and never runs twice.
final class TerminalNSScrollView: NSScrollView {
    weak var surfaceView: TerminalNSView?

    override func scrollWheel(with event: NSEvent) {
        if let surfaceView {
            surfaceView.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }
}

/// Blank document view for the native scrollbar. Flipped so document origin Y
/// is measured from the top, matching terminal row offsets directly.
final class TerminalScrollDocumentView: NSView {
    override var isFlipped: Bool { true }
}

/// Hosts a terminal surface inside an NSScrollView, mirroring Ghostty's
/// `SurfaceScrollView`. The document view is sized to the full scrollback
/// (one cell per row plus the viewport's padding remainder) and the terminal
/// surface is positioned at the visible rect origin and sized to the viewport,
/// so rendering, input, selection, IME and accessibility always work on the
/// visible surface while the native scrollbar tracks the terminal viewport.
@MainActor
public final class TerminalScrollContainerView: NSView {
    let scrollView: TerminalNSScrollView
    let documentView: TerminalScrollDocumentView
    public let surfaceView: TerminalNSView

    private var config: GuiConfig
    private var tokens: ThemeTokens

    private var observers: [NSObjectProtocol] = []
    private var scrollerTrackingArea: NSTrackingArea?
    private var scrollerTrackingRect: NSRect = .zero

    private struct AppliedState: Equatable {
        var scrollbar: TerminalScrollbarState?
        var cellHeight: CGFloat
        var contentHeight: CGFloat
    }

    private var lastAppliedState: AppliedState?
    private var isLiveScrolling = false
    private var isApplyingScroll = false
    private var isScrollerDriven = false
    /// Monotonic token and timestamp for the last live-scroll activity. Used
    /// to recover if AppKit's `didEndLiveScrollNotification` is missed (for
    /// example when a drag is cancelled from outside the event loop).
    private var liveScrollActivityToken: UInt64 = 0
    private var lastLiveScrollActivity: TimeInterval = 0
    private var mouseUpMonitor: Any?
    /// Last row sent to the terminal through `scroll_to_row`; used to avoid
    /// redundant actions while the user drags the native scroller.
    private var lastSentRow: Int?

    public init(surfaceView: TerminalNSView, config: GuiConfig, tokens: ThemeTokens) {
        self.surfaceView = surfaceView
        self.config = config
        self.tokens = tokens

        let scroll = TerminalNSScrollView()
        scroll.hasVerticalScroller = config.scrollbar != .never
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = false
        scroll.usesPredominantAxisScrolling = true
        // Always use overlay scrollers (Ghostty does the same): the surface
        // fills the whole viewport, and legacy-style accessibility is provided
        // by flashing on hover over the gutter.
        scroll.scrollerStyle = .overlay
        scroll.drawsBackground = false
        scroll.contentView.clipsToBounds = false
        scroll.surfaceView = surfaceView
        scrollView = scroll

        let document = TerminalScrollDocumentView(frame: .zero)
        documentView = document
        scroll.documentView = document
        document.addSubview(surfaceView)

        super.init(frame: .zero)
        addSubview(scroll)
        scroll.contentView.postsBoundsChangedNotifications = true

        surfaceView.onFrameObserved = { [weak self] in
            self?.refreshFromSession()
        }
        surfaceView.onCellMetricsChanged = { [weak self] in
            self?.refreshFromSession(force: true)
        }

        installObservers()
        synchronizeAppearance()
        refreshFromSession(force: true)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
        if let mouseUpMonitor {
            NSEvent.removeMonitor(mouseUpMonitor)
        }
    }

    // MARK: - State

    public func updateState(
        pane: TerminalPaneModel,
        config: GuiConfig,
        tokens: ThemeTokens,
        isFocused: Bool
    ) {
        let paneChanged = surfaceView.currentPane.id != pane.id
        self.config = config
        self.tokens = tokens
        surfaceView.updateState(pane: pane, config: config, tokens: tokens, isFocused: isFocused)
        if paneChanged {
            lastSentRow = nil
            surfaceView.scrollWheelAccumulatorReset()
        }
        synchronizeAppearance()
        refreshFromSession(force: true)
    }

    /// Re-reads the terminal scrollbar state and cell height and updates the
    /// document height, scrollbar position, and visible surface frame.
    /// Cheap when nothing changed, so frame notifications can call it freely.
    func refreshFromSession(force: Bool = false) {
        guard !isApplyingScroll else { return }
        if isLiveScrolling,
           NSEvent.pressedMouseButtons == 0,
           ProcessInfo.processInfo.systemUptime - lastLiveScrollActivity > 0.15
        {
            // The drag ended without a didEndLiveScroll notification. Stop
            // treating the view as live scrolling so programmatic scrolls
            // (keybinds, output, native scroller tracking fallback) can sync.
            isLiveScrolling = false
            liveScrollActivityToken &+= 1
        }
        let contentHeight = max(0, scrollView.bounds.height)
        let cellHeight = surfaceView.currentCellHeightPoints
        let scrollbar = surfaceView.currentScrollbarState
        let state = AppliedState(
            scrollbar: scrollbar,
            cellHeight: cellHeight,
            contentHeight: contentHeight
        )
        if !force, state == lastAppliedState { return }
        lastAppliedState = state
        apply(state)
    }

    private func apply(_ state: AppliedState) {
        let docHeight = TerminalScrollGeometry.documentHeight(
            contentHeight: state.contentHeight,
            cellHeight: state.cellHeight,
            scrollbar: state.scrollbar
        )
        let width = max(0, scrollView.bounds.width)
        isApplyingScroll = true
        defer { isApplyingScroll = false }

        if documentView.frame.size.width != width || documentView.frame.size.height != docHeight {
            documentView.frame.size = CGSize(width: width, height: docHeight)
        }

        if state.cellHeight > 0, !isLiveScrolling, !isScrollerDriven {
            let offset = state.scrollbar?.offset ?? 0
            let originY = TerminalScrollGeometry.clipOriginY(
                offset: offset,
                cellHeight: state.cellHeight,
                documentHeight: docHeight,
                contentHeight: state.contentHeight
            )
            lastSentRow = offset
            let clip = scrollView.contentView
            if abs(clip.bounds.origin.x) > 0.0001 || abs(clip.bounds.origin.y - originY) > 0.0001 {
                clip.scroll(to: CGPoint(x: 0, y: originY))
            }
        }
        scrollView.reflectScrolledClipView(scrollView.contentView)
        synchronizeSurfaceView()
    }

    // MARK: - Layout

    public override var safeAreaInsets: NSEdgeInsets { NSEdgeInsetsZero }

    public override func layout() {
        super.layout()
        scrollView.frame = bounds
        let viewportSize = scrollView.bounds.size
        if surfaceView.frame.size != viewportSize {
            surfaceView.frame.size = viewportSize
        }
        refreshFromSession(force: true)
        synchronizeSurfaceView()
        refreshScrollerTrackingArea()
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        refreshFromSession(force: true)
    }

    private func synchronizeSurfaceView() {
        let visibleRect = scrollView.contentView.documentVisibleRect
        if surfaceView.frame.origin != visibleRect.origin {
            surfaceView.frame.origin = visibleRect.origin
        }
    }

    private func synchronizeAppearance() {
        let visible = config.scrollbar != .never
        if scrollView.hasVerticalScroller != visible {
            scrollView.hasVerticalScroller = visible
        }
        let light = ThemeTokens.perceivedLuminance(tokens.terminal.background) > 0.5
        let appearanceName: NSAppearance.Name = light ? .aqua : .darkAqua
        if scrollView.appearance?.name != appearanceName {
            scrollView.appearance = NSAppearance(named: appearanceName)
        }
        refreshScrollerTrackingArea()
    }

    // MARK: - Notifications

    private func installObservers() {
        let center = NotificationCenter.default

        observers.append(center.addObserver(
            forName: NSView.boundsDidChangeNotification,
            object: scrollView.contentView,
            queue: nil
        ) { [weak self] notification in
            performOnMain { [weak self] in
                self?.handleScrollChange(notification)
            }
        })

        observers.append(center.addObserver(
            forName: NSScrollView.willStartLiveScrollNotification,
            object: scrollView,
            queue: nil
        ) { [weak self] _ in
            performOnMain { [weak self] in
                self?.isLiveScrolling = true
                self?.noteLiveScrollActivity()
            }
        })

        observers.append(center.addObserver(
            forName: NSScrollView.didEndLiveScrollNotification,
            object: scrollView,
            queue: nil
        ) { [weak self] _ in
            performOnMain { [weak self] in
                self?.finishLiveScroll()
            }
        })

        observers.append(center.addObserver(
            forName: NSScrollView.didLiveScrollNotification,
            object: scrollView,
            queue: nil
        ) { [weak self] _ in
            performOnMain { [weak self] in
                self?.noteLiveScrollActivity()
                self?.handleLiveScroll()
            }
        })

        mouseUpMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] event in
            performOnMain { [weak self] in
                guard let self, self.isLiveScrolling else { return }
                self.finishLiveScroll()
            }
            return event
        }

        observers.append(center.addObserver(
            forName: NSScroller.preferredScrollerStyleDidChangeNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            // Run synchronously on the posting thread so the style override
            // lands before AppKit lays out the scroller.
            performOnMain { [weak self] in
                self?.handleScrollerStyleChange()
            }
        })

        // Work around macOS 26.0 sizing NSScrollPocket styling overlays to the
        // hidden titlebar container, which blurs/clips the top of the surface.
        if #unavailable(macOS 26.1) {
            if #available(macOS 26.0, *) {
                observers.append(center.addObserver(
                    forName: NSView.frameDidChangeNotification,
                    object: nil,
                    queue: nil
                ) { [weak self] notification in
                    performOnMain { [weak self] in
                        self?.handleFrameChangeForNSScrollPocket(notification)
                    }
                })
            }
        }
    }

    private func handleScrollChange(_ notification: Notification) {
        synchronizeSurfaceView()
        guard !isLiveScrolling, !isApplyingScroll else {
            if isLiveScrolling { noteLiveScrollActivity() }
            return
        }
        handleScrollerRowChange()
    }

    /// Ends a live scroll from either AppKit's `didEndLiveScrollNotification`
    /// or a local mouse-up / idle check when that notification is missed.
    private func finishLiveScroll() {
        guard isLiveScrolling else { return }
        isLiveScrolling = false
        liveScrollActivityToken &+= 1
        refreshFromSession(force: true)
    }

    /// Records live-scroll activity and arms an idle check. When the mouse is
    /// released and no `didEndLiveScrollNotification` arrives, the idle check
    /// clears the live state and re-synchronizes the clip view.
    private func noteLiveScrollActivity() {
        lastLiveScrollActivity = ProcessInfo.processInfo.systemUptime
        liveScrollActivityToken &+= 1
        let token = liveScrollActivityToken
        scheduleLiveScrollIdleCheck(token: token)
    }

    private func scheduleLiveScrollIdleCheck(token: UInt64) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self, self.isLiveScrolling, self.liveScrollActivityToken == token else { return }
            if NSEvent.pressedMouseButtons != 0 {
                // A real drag can pause with the button held; keep waiting.
                self.scheduleLiveScrollIdleCheck(token: token)
                return
            }
            self.finishLiveScroll()
        }
    }

    private func handleLiveScroll() {
        let cellHeight = surfaceView.currentCellHeightPoints
        guard cellHeight > 0 else { return }
        let visible = scrollView.contentView.documentVisibleRect
        let rawRow = TerminalScrollGeometry.row(
            forClipOriginY: visible.origin.y,
            cellHeight: cellHeight,
            documentHeight: documentView.frame.height,
            contentHeight: scrollView.bounds.height
        )
        let row = clampedScrollRow(rawRow)
        guard row != lastSentRow else { return }
        sendScrollerRow(row)
    }

    /// Fallback for native scroller interactions (such as a track click) that
    /// move the clip view without posting live-scroll notifications.
    private func handleScrollerRowChange() {
        let cellHeight = surfaceView.currentCellHeightPoints
        guard cellHeight > 0 else { return }
        let visible = scrollView.contentView.documentVisibleRect
        let rawRow = TerminalScrollGeometry.row(
            forClipOriginY: visible.origin.y,
            cellHeight: cellHeight,
            documentHeight: documentView.frame.height,
            contentHeight: scrollView.bounds.height
        )
        let row = clampedScrollRow(rawRow)
        guard row != lastSentRow else { return }
        sendScrollerRow(row)
    }

    private func clampedScrollRow(_ row: Int) -> Int {
        let sb = surfaceView.currentScrollbarState
        let maxRow = sb.map { max(0, $0.total - $0.len) } ?? max(0, row)
        return min(max(0, row), maxRow)
    }

    private func sendScrollerRow(_ row: Int) {
        lastSentRow = row
        lastLiveScrollActivity = ProcessInfo.processInfo.systemUptime
        isScrollerDriven = true
        defer { isScrollerDriven = false }
        surfaceView.currentPane.session.scrollToRow(row)
        // Outside live scrolling, snap the clip to the row boundary on the
        // next turn of the run loop instead of inside a bounds notification.
        DispatchQueue.main.async { [weak self] in
            self?.refreshFromSession(force: true)
        }
    }

    private func handleScrollerStyleChange() {
        scrollView.scrollerStyle = .overlay
        refreshScrollerTrackingArea()
        refreshFromSession(force: true)
    }

    @available(macOS, introduced: 26.0, obsoleted: 26.1)
    private func handleFrameChangeForNSScrollPocket(_ notification: Notification) {
        guard let window, window.titleVisibility == .hidden else { return }
        guard !window.styleMask.contains(.fullScreen) else { return }
        guard let view = notification.object as? NSView else { return }
        guard view.className.contains("NSScrollPocket") else { return }
        guard scrollView.subviews.contains(view) else { return }
        view.postsFrameChangedNotifications = false
        view.frame = NSRect(x: 0, y: 0, width: 0, height: 0)
        view.postsFrameChangedNotifications = true
    }

    // MARK: - Mouse over the scroller gutter

    public override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        guard NSScroller.preferredScrollerStyle == .legacy else { return }
        scrollView.flashScrollers()
    }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        refreshScrollerTrackingArea()
    }

    private func refreshScrollerTrackingArea() {
        guard config.scrollbar != .never,
              scrollView.hasVerticalScroller,
              let scroller = scrollView.verticalScroller
        else {
            if let existing = scrollerTrackingArea {
                removeTrackingArea(existing)
                scrollerTrackingArea = nil
                scrollerTrackingRect = .zero
            }
            return
        }
        let rect = convert(scroller.bounds, from: scroller)
        guard rect.width > 0, rect.height > 0 else {
            if let existing = scrollerTrackingArea {
                removeTrackingArea(existing)
                scrollerTrackingArea = nil
                scrollerTrackingRect = .zero
            }
            return
        }
        if rect == scrollerTrackingRect, scrollerTrackingArea != nil { return }
        if let existing = scrollerTrackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: rect,
            options: [.mouseMoved, .activeInKeyWindow],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        scrollerTrackingArea = area
        scrollerTrackingRect = rect
    }

    // MARK: - Test hooks

    var appliedHasVerticalScroller: Bool { scrollView.hasVerticalScroller }
    var appliedScrollerStyle: NSScroller.Style { scrollView.scrollerStyle }
    var appliedAppearanceName: NSAppearance.Name? { scrollView.appearance?.name }
    var currentDocumentHeight: CGFloat { documentView.frame.height }
    var currentClipOriginY: CGFloat { scrollView.contentView.documentVisibleRect.origin.y }
    var hasScrollerTrackingArea: Bool { scrollerTrackingArea != nil }
    var liveScrolling: Bool { isLiveScrolling }
    var lastSentScrollRow: Int? { lastSentRow }
}

/// Runs UI work on the main thread synchronously when already there (so
/// AppKit notifications and tests observe changes immediately) and
/// asynchronously otherwise.
private func performOnMain(_ body: @escaping @MainActor () -> Void) {
    if Thread.isMainThread {
        MainActor.assumeIsolated(body)
    } else {
        DispatchQueue.main.async {
            MainActor.assumeIsolated(body)
        }
    }
}
