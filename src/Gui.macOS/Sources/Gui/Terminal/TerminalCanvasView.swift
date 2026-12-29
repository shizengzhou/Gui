import AppKit
import CoreText
import Foundation
import GuiCoreFFI
import Metal
import QuartzCore
import SwiftUI

public struct TerminalCanvasView: NSViewRepresentable {
    public let pane: TerminalPaneModel
    public let config: GuiConfig
    public let tokens: ThemeTokens
    public let isFocused: Bool
    public let onFocus: () -> Void
    public let onAction: (String) -> Void
    public let canPerformAction: ((String) -> Bool)?
    public let onAllPanesAction: ((String) -> Void)?
    public let writeAllPanes: ((Data) -> Void)?

    public init(
        pane: TerminalPaneModel,
        config: GuiConfig,
        tokens: ThemeTokens,
        isFocused: Bool,
        onFocus: @escaping () -> Void,
        onAction: @escaping (String) -> Void,
        canPerformAction: ((String) -> Bool)? = nil,
        onAllPanesAction: ((String) -> Void)? = nil,
        writeAllPanes: ((Data) -> Void)? = nil
    ) {
        self.pane = pane
        self.config = config
        self.tokens = tokens
        self.isFocused = isFocused
        self.onFocus = onFocus
        self.onAction = onAction
        self.canPerformAction = canPerformAction
        self.onAllPanesAction = onAllPanesAction
        self.writeAllPanes = writeAllPanes
    }

    public func makeNSView(context: Context) -> TerminalScrollContainerView {
        let surface = TerminalNSView(pane: pane, config: config, tokens: tokens)
        let container = TerminalScrollContainerView(surfaceView: surface, config: config, tokens: tokens)
        surface.onFocus = onFocus
        surface.onAction = onAction
        surface.canPerformAction = canPerformAction
        surface.onAllPanesAction = onAllPanesAction
        surface.writeAllPanes = writeAllPanes
        pane.requestCanvasFocus = { [weak surface] in
            guard let surface, let window = surface.window else { return }
            window.makeFirstResponder(surface)
        }
        return container
    }

    public func updateNSView(_ container: TerminalScrollContainerView, context: Context) {
        let surface = container.surfaceView
        surface.onFocus = onFocus
        surface.onAction = onAction
        surface.canPerformAction = canPerformAction
        surface.onAllPanesAction = onAllPanesAction
        surface.writeAllPanes = writeAllPanes
        container.updateState(pane: pane, config: config, tokens: tokens, isFocused: isFocused)
        if isFocused, let window = container.window, window.isKeyWindow, !pane.searchActive {
            let responder = window.firstResponder
            if responder == nil || responder === window || (responder is TerminalNSView && responder !== surface) {
                window.makeFirstResponder(surface)
            }
        }
    }
}

@MainActor
public final class TerminalNSView: NSView, @preconcurrency NSTextInputClient {
    private var pane: TerminalPaneModel
    private var config: GuiConfig
    private var tokens: ThemeTokens
    private var isFocusedPane: Bool = false
    private var lastEffectiveFocus: Bool = false
    private var focusGainedAt: TimeInterval?
    private var shaderMousePositionPx: SIMD2<Float>?

    public var onFocus: (() -> Void)?
    public var onAction: ((String) -> Void)?
    public var canPerformAction: ((String) -> Bool)?
    public var onAllPanesAction: ((String) -> Void)?
    public var writeAllPanes: ((Data) -> Void)?
    /// Called after a frame-dirty notification has been processed so the
    /// native scrollbar container can synchronize its document/scroll state.
    var onFrameObserved: (() -> Void)?
    /// Called when the render metrics change cell size (font size/scale) so
    /// the scrollbar container can recompute the document height.
    var onCellMetricsChanged: (() -> Void)?

    private let keybindDispatcher = KeybindDispatcher()
    private let worker: TerminalRenderWorker
    private let backgroundLoader = TerminalBackgroundImageLoader()
    private var cachedFontKey = ""
    private var cachedFontSet: TerminalFontSet?

    // Cursor blink
    private var cursorBlinkOn: Bool = true
    private var blinkTimer: Timer?

    // Selection & mouse state. The selection click sequence, drag anchor and
    // autoscroll direction live in libghostty-vt's selection gesture; the
    // view owns the timer and the last pointer position in surface pixels.
    private var leftMouseSelectionActive = false
    private var selectionPointerPx: CGPoint?
    private var selectionRectangle = false
    private var selectionScrollTimer: Timer?
    private var previousPressureStage = 0
    private var anyMouseButtonPressed = false
    private var scrollWheelAccumulator = TerminalScrollWheelAccumulator()
    private var trackingArea: NSTrackingArea?
    private var hoverLinkCells: Set<Int> = []
    private var mouseInside = false
    private var terminalMouseKind: TerminalMouseCursor.Kind = .iBeam

    // IME composition
    private var markedTextStorage = NSMutableAttributedString()
    private var markedRangeStorage = NSRange(location: NSNotFound, length: 0)
    private var selectedRangeStorage = NSRange(location: 0, length: 0)
    private var imeCommittedInKeyDown = false

    // Accessibility screen text cache (500ms TTL like Ghostty).
    private var axScreenCache: TerminalAccessibilityTextCache!
    private var lastSelectionGeneration: UInt64 = 0
    private var selectionNotifyWorkItem: DispatchWorkItem?

    private var metalLayer: CAMetalLayer? {
        layer as? CAMetalLayer
    }


    public init(pane: TerminalPaneModel, config: GuiConfig, tokens: ThemeTokens) {
        self.pane = pane
        self.config = config
        self.tokens = tokens
        self.worker = TerminalRenderWorker()
        super.init(frame: .zero)
        self.wantsLayer = true
        self.layerContentsRedrawPolicy = .onSetNeedsDisplay
        self.lastSelectionGeneration = pane.session.selectionGeneration
        self.axScreenCache = TerminalAccessibilityTextCache { [weak self] in
            self?.pane.session.copyScreen(trimTrailingSpaces: false) ?? ""
        }

        startBlinkTimer()
        backgroundLoader.onReady = { [weak self] in
            Task { @MainActor [weak self] in
                self?.requestRender()
            }
        }
        pane.observeFrames(owner: self) { [weak self] in
            self?.frameObserved()
        }
        pane.observeClose(owner: self) { [weak self] in
            self?.detachFromPane()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        blinkTimer?.invalidate()
        selectionScrollTimer?.invalidate()
        selectionNotifyWorkItem?.cancel()
        worker.stop()
    }

    /// Stops this view's timers and render thread before the pane destroys its
    /// host session. The view no longer holds a session reference afterwards.
    private func detachFromPane() {
        blinkTimer?.invalidate()
        blinkTimer = nil
        selectionScrollTimer?.invalidate()
        selectionScrollTimer = nil
        selectionNotifyWorkItem?.cancel()
        selectionNotifyWorkItem = nil
        worker.stopAndWait()
        worker.clearInput()
        pane.removeFrameObserver(owner: self)
        pane.removeCloseObserver(owner: self)
        pane.requestCanvasFocus = nil
    }

    public override func makeBackingLayer() -> CALayer {
        let layer = CAMetalLayer()
        layer.device = MTLCreateSystemDefaultDevice()
        layer.pixelFormat = TerminalRenderer.outputPixelFormat(for: config.alphaBlending)
        layer.colorspace = CGColorSpace(name: CGColorSpace.displayP3)
        layer.framebufferOnly = true
        layer.isOpaque = true
        layer.needsDisplayOnBoundsChange = true
        return layer
    }

    public override var isFlipped: Bool { true }
    public override var acceptsFirstResponder: Bool { true }
    public override var isOpaque: Bool {
        config.backgroundOpacity >= 0.999
    }

    public func updateState(pane: TerminalPaneModel, config: GuiConfig, tokens: ThemeTokens, isFocused: Bool) {
        let paneChanged = self.pane.id != pane.id
        let keybindChanged = self.config.keybinds != config.keybinds || self.config.keyRemaps != config.keyRemaps
        let configChanged = self.config != config || self.tokens != tokens
        let focusChanged = self.isFocusedPane != isFocused
        if paneChanged || keybindChanged {
            keybindDispatcher.reset()
        }
        if paneChanged {
            stopSelectionAutoScroll()
            if leftMouseSelectionActive {
                pane.session.resetSelectionGesture()
            }
            leftMouseSelectionActive = false
            selectionPointerPx = nil
            scrollWheelAccumulator.reset()
        }

        let previousPane = self.pane
        self.pane = pane
        self.config = config
        self.tokens = tokens
        self.isFocusedPane = isFocused
        if paneChanged, previousPane !== pane {
            previousPane.setFocused(false)
            previousPane.removeFrameObserver(owner: self)
            previousPane.removeCloseObserver(owner: self)
            pane.observeClose(owner: self) { [weak self] in
                self?.detachFromPane()
            }
        }
        refreshEffectiveFocus(resetTimestamp: focusChanged || paneChanged)

        if configChanged {
            // Link rules or link-url/link-osc8 changed: recompute the hover
            // against the new configuration so stale highlights disappear.
            if mouseInside,
               let point = window.map({ convert($0.mouseLocationOutsideOfEventStream, from: nil) }),
               bounds.contains(point)
            {
                let (col, row) = cellCoord(for: point)
                refreshHoverLink(col: col, row: row, mods: LinkMods(modifierFlags: NSEvent.modifierFlags))
            } else {
                pane.clearHoveredLink()
                if !hoverLinkCells.isEmpty {
                    hoverLinkCells = []
                    requestRender()
                }
            }
        }

        if !config.mouseHideWhileTyping {
            TerminalMouseVisibility.shared.show()
        }
        if paneChanged {
            axScreenCache?.invalidate()
            selectionNotifyWorkItem?.cancel()
            lastSelectionGeneration = pane.session.selectionGeneration
            pane.observeFrames(owner: self) { [weak self] in
                self?.frameObserved()
            }
            pane.requestCanvasFocus = { [weak self] in
                guard let self, let win = self.window else { return }
                win.makeFirstResponder(self)
            }
        }
        if paneChanged || configChanged || focusChanged {
            requestRender()
        }
    }

    private func frameObserved() {
        let generation = pane.session.selectionGeneration
        if generation != lastSelectionGeneration {
            lastSelectionGeneration = generation
            selectionNotifyWorkItem?.cancel()
            let item = DispatchWorkItem { [weak self] in
                guard let self else { return }
                NSAccessibility.post(element: self, notification: .selectedTextChanged)
            }
            selectionNotifyWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: item)
        }
        if selectionScrollTimer != nil {
            let state = pane.session.selectionGestureState
            if state.clickCount == 0 || state.autoscroll == .none {
                stopSelectionAutoScroll()
            }
        }
        if mouseInside {
            updateMouseCursor(linkHover: !hoverLinkCells.isEmpty)
        }
        onFrameObserved?()
        requestRender()
    }

    /// Current terminal scrollbar state in integer rows (0 = history top).
    var currentScrollbarState: TerminalScrollbarState? {
        guard let sb = pane.session.scrollbarState() else { return nil }
        return TerminalScrollbarState(
            total: Int(clamping: sb.total),
            offset: Int(clamping: sb.offset),
            len: Int(clamping: sb.len)
        )
    }

    var currentPane: TerminalPaneModel { pane }

    /// Cell height in points as rendered (used for scroll math and the
    /// native scrollbar document height).
    var currentCellHeightPoints: CGFloat {
        if let height = pane.cellSizePoints?.height, height.isFinite, height > 0 {
            return height
        }
        let snap = selectionSnapshot()
        let scale = max(1, snap.scale)
        let height = snap.cellHeightPx / scale
        return (height.isFinite && height > 0) ? height : 16
    }

    func scrollWheelAccumulatorReset() {
        scrollWheelAccumulator.reset()
    }

    public override func layout() {
        super.layout()
        guard window != nil else { return }
        updateDrawableSize()
        requestRender()
    }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            TerminalMouseVisibility.shared.show()
        }
        if window != nil {
            updateDrawableSize()
            requestRender()
        } else {
            stopSelectionAutoScroll()
            if leftMouseSelectionActive {
                pane.session.resetSelectionGesture()
            }
            leftMouseSelectionActive = false
            selectionPointerPx = nil
            worker.clearInput()
            NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: nil)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
            NotificationCenter.default.removeObserver(self, name: NSApplication.didBecomeActiveNotification, object: nil)
            NotificationCenter.default.removeObserver(self, name: NSApplication.didResignActiveNotification, object: nil)
        }
        if let win = window {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(windowVisibilityChanged(_:)),
                name: NSWindow.didChangeOcclusionStateNotification,
                object: win
            )
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(windowVisibilityChanged(_:)),
                name: NSWindow.didBecomeKeyNotification,
                object: win
            )
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(windowFocusChanged(_:)),
                name: NSWindow.didResignKeyNotification,
                object: win
            )
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(windowFocusChanged(_:)),
                name: NSApplication.didBecomeActiveNotification,
                object: NSApp
            )
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(windowFocusChanged(_:)),
                name: NSApplication.didResignActiveNotification,
                object: NSApp
            )
            refreshEffectiveFocus()
        }
        if isFocusedPane, let win = window {
            DispatchQueue.main.async { [weak self, weak win] in
                guard let self, let win, self.isFocusedPane else { return }
                win.makeFirstResponder(self)
            }
        }
    }

    public override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateDrawableSize()
        requestRender()
    }

    // MARK: - Rendering

    @objc private func windowVisibilityChanged(_ notification: Notification) {
        if notification.name == NSWindow.didBecomeKeyNotification {
            refreshEffectiveFocus()
        }
        requestRender()
    }

    @objc private func windowFocusChanged(_ notification: Notification) {
        refreshEffectiveFocus()
    }

    private var effectiveFocused: Bool {
        isFocusedPane && NSApp.isActive && (window?.isKeyWindow ?? false)
    }

    private func refreshEffectiveFocus(resetTimestamp: Bool = false) {
        let focused = effectiveFocused
        if focused, resetTimestamp || !lastEffectiveFocus || focusGainedAt == nil {
            focusGainedAt = ProcessInfo.processInfo.systemUptime
        }
        if pane.isFocused != focused {
            pane.setFocused(focused)
        }
        if focused != lastEffectiveFocus {
            lastEffectiveFocus = focused
            requestRender()
        }
    }

    private func requestRender() {
        guard window != nil else { return }
        pushRenderInput()
        worker.requestFrame()
    }

    private func updateDrawableSize() {
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2.0
        guard let metalLayer else { return }
        metalLayer.contentsScale = scale
        let size = CGSize(
            width: max(1, round(bounds.width * scale)),
            height: max(1, round(bounds.height * scale))
        )
        if metalLayer.drawableSize != size {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            metalLayer.drawableSize = size
            CATransaction.commit()
        }
    }

    private func pushRenderInput() {
        guard let layer = metalLayer, let window, bounds.width > 1, bounds.height > 1 else { return }
        let scale = window.backingScaleFactor
        let fontSize = pane.effectiveFontSize(config: config)
        let key = TerminalFontSet.signature(config: config, fontSize: fontSize, scale: scale)
        if cachedFontSet == nil || cachedFontKey != key {
            cachedFontSet = TerminalFontSet(config: config, fontSize: fontSize, scale: scale)
            cachedFontKey = key
        }
        guard let fontSet = cachedFontSet else { return }
        let previousCellPoints = pane.cellSizePoints
        if let cellPoints = WindowStepResize.cellSizePoints(
            cellWidthPx: fontSet.cellWidth,
            cellHeightPx: fontSet.cellHeight,
            scale: scale
        ) {
            pane.updateCellSizePoints(cellPoints)
            if previousCellPoints != cellPoints {
                onCellMetricsChanged?()
            }
        }

        let opaque = config.backgroundOpacity >= 0.999
        if layer.isOpaque != opaque {
            layer.isOpaque = opaque
        }
        let pixelFormat = TerminalRenderer.outputPixelFormat(for: config.alphaBlending)
        if layer.pixelFormat != pixelFormat {
            layer.pixelFormat = pixelFormat
        }
        if layer.colorspace?.name != CGColorSpace.displayP3 {
            layer.colorspace = CGColorSpace(name: CGColorSpace.displayP3)
        }

        let pixelSize = CGSize(
            width: max(1, round(bounds.width * scale)),
            height: max(1, round(bounds.height * scale))
        )
        let preedit = markedTextStorage.length > 0 ? markedTextStorage.string : nil
        let backgroundImage = backgroundLoader.image(for: config.backgroundImage)
        let retry: () -> Void = { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, let window = self.window, window.occlusionState.contains(.visible) else { return }
                self.requestRender()
            }
        }
        worker.update(
            session: pane.session,
            layer: layer,
            fontSet: fontSet,
            config: config,
            tokens: tokens,
            viewportPx: pixelSize,
            scale: scale,
            isFocused: effectiveFocused,
            cursorBlinkOn: cursorBlinkOn,
            preedit: preedit,
            hoverLinkCells: hoverLinkCells,
            backgroundImage: backgroundImage,
            isVisible: window.occlusionState.contains(.visible),
            onNeedsMainRender: retry,
            focusGainedAt: focusGainedAt,
            mousePositionPx: shaderMousePositionPx,
            mousePressed: anyMouseButtonPressed
        )
    }

    private func updateShaderMouse(_ event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let scale = window?.backingScaleFactor ?? 1
        shaderMousePositionPx = SIMD2<Float>(Float(point.x * scale), Float(point.y * scale))
        if !config.customShaders.isEmpty {
            requestRender()
        }
    }

    private func startBlinkTimer() {
        blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.55, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let shouldBlink = self.effectiveFocused && (self.config.cursorBlink || (self.worker.snapshot().cursor.blinking))
                if shouldBlink {
                    self.cursorBlinkOn.toggle()
                    self.requestRender()
                } else if !self.cursorBlinkOn {
                    self.cursorBlinkOn = true
                    self.requestRender()
                }
            }
        }
    }

    private func resetBlink() {
        cursorBlinkOn = true
    }

    // MARK: - Accessibility

    private func accessibilityScreenText() -> String {
        axScreenCache.get()
    }

    private func accessibilityFont() -> Any {
        if let font = cachedFontSet?.regular {
            return font
        }
        return NSFont.monospacedSystemFont(ofSize: CGFloat(config.fontSize), weight: .regular)
    }

    public override func isAccessibilityElement() -> Bool {
        true
    }

    public override func accessibilityRole() -> NSAccessibility.Role? {
        .textArea
    }

    public override func accessibilityRoleDescription() -> String? {
        "terminal"
    }

    public override func accessibilityHelp() -> String? {
        "Terminal content area"
    }

    public override func accessibilityTitle() -> String? {
        let title = pane.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }

    public override func accessibilityValue() -> Any? {
        accessibilityScreenText()
    }

    public override func accessibilitySelectedText() -> String? {
        let text = pane.session.copySelection(trimTrailingSpaces: false)
        return (text?.isEmpty ?? true) ? nil : text
    }

    public override func accessibilitySelectedTextRange() -> NSRange {
        pane.session.selectionViewportRange()
    }

    public override func accessibilityNumberOfCharacters() -> Int {
        accessibilityScreenText().count
    }

    public override func accessibilityVisibleCharacterRange() -> NSRange {
        NSRange(location: 0, length: accessibilityScreenText().count)
    }

    public override func accessibilityLine(for index: Int) -> Int {
        TerminalAccessibilityText.line(for: index, in: accessibilityScreenText())
    }

    public override func accessibilityString(for range: NSRange) -> String? {
        TerminalAccessibilityText.string(for: range, in: accessibilityScreenText())
    }

    public override func accessibilityAttributedString(for range: NSRange) -> NSAttributedString? {
        guard let plain = accessibilityString(for: range) else { return nil }
        return NSAttributedString(
            string: plain,
            attributes: [.font: accessibilityFont()]
        )
    }

    // MARK: - Keyboard & IME Input

    @objc public func copy(_ sender: Any?) {
        onAction?("copy_to_clipboard")
    }

    @objc public func paste(_ sender: Any?) {
        onAction?("paste_from_clipboard")
    }

    public override func selectAll(_ sender: Any?) {
        onAction?("select_all")
    }

    private enum KeybindActionOutcome {
        case notMatched
        case consumed
        case encodeCurrent
    }

    public override func keyDown(with event: NSEvent) {
        handleKeyDown(event, allowKeybind: true)
    }

    private func handleKeyDown(_ event: NSEvent, allowKeybind: Bool) {
        // Ghostty clears the bell state on any keyDown, like focus gain.
        pane.clearBell()
        if pane.holdingAfterExit {
            pane.requestCloseHeld?()
            return
        }
        resetBlink()

        // Do not interfere with an active IME composition.
        let hadMarkedText = markedTextStorage.length > 0
        var outcome: KeybindActionOutcome = .notMatched
        if allowKeybind, !hadMarkedText {
            outcome = executeKeybindIfPossible(event)
        }
        if outcome == .consumed {
            return
        }

        let keyEvent = KeybindKeyEvent.from(event: event, remaps: config.keyRemaps)
        // Let Command shortcuts propagate to the menu bar unless a remap
        // turned Command into another modifier.
        if outcome == .notMatched, keyEvent.mods.superKey {
            super.keyDown(with: event)
            return
        }
        if pane.isReadOnly {
            return
        }
        clearSelectionOnTyping()
        imeCommittedInKeyDown = false

        let isCtrl = keyEvent.mods.ctrl
        if hadMarkedText || (!isCtrl && isPrintableOrDeadKey(event)) {
            interpretKeyEvents([event])
            if imeCommittedInKeyDown || markedTextStorage.length > 0 {
                requestRender()
                return
            }
        }

        let sent = pane.session.encodeAndSendKey(
            key: keyEvent.key,
            action: event.isARepeat ? GHOSTTY_KEY_ACTION_REPEAT : GHOSTTY_KEY_ACTION_PRESS,
            mods: keyEvent.mods.ghosttyMods,
            utf8: keyEvent.utf8,
            unshiftedCodepoint: keyEvent.unshiftedCodepoint
        )
        if !sent, let chars = event.characters, !chars.isEmpty {
            pane.session.writeText(chars)
        }
        if sent || !(event.characters ?? "").isEmpty {
            let typedText = isCtrl ? "" : (event.characters ?? "")
            if !typedText.isEmpty {
                hideMouseForTyping()
            }
            scrollToBottomForKeystroke()
        }
        requestRender()
    }

    private func executeKeybindIfPossible(_ event: NSEvent) -> KeybindActionOutcome {
        let keyEvent = KeybindKeyEvent.from(event: event, remaps: config.keyRemaps)
        let result = keybindDispatcher.dispatch(
            event: keyEvent,
            keybinds: config.keybinds,
            canPerformAction: { [weak self] actionID in
                guard let self else { return true }
                if let canPerformAction = self.canPerformAction {
                    return canPerformAction(actionID)
                }
                return self.fallbackCanPerform(actionID)
            }
        )
        switch result {
        case .notMatched:
            return .notMatched
        case .consumed(let flush):
            sendKeyEvents(flush)
            return .consumed
        case .continueWithFlush(let flush):
            sendKeyEvents(flush)
            return .notMatched
        case .execute(let leaf, let flush, let encodeCurrent):
            executeKeybindActions(leaf)
            sendKeyEvents(flush)
            return encodeCurrent ? .encodeCurrent : .consumed
        }
    }

    private func fallbackCanPerform(_ actionID: String) -> Bool {
        switch actionID {
        case "copy_to_clipboard", "copy_to_clipboard:mixed",
             "copy_to_clipboard:plain", "copy_to_clipboard:vt", "copy_to_clipboard:html":
            return pane.session.hasSelection
        case "paste_from_selection":
            return SelectionClipboard.hasSelectionText() && !pane.isReadOnly
        case "scroll_to_selection":
            return pane.session.hasSelection
        case "search_selection":
            return !(pane.session.copySelection(trimTrailingSpaces: false)?
                .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        case "end_search", "navigate_search:next", "navigate_search:previous":
            return pane.searchActive
        default:
            if actionID.hasPrefix("adjust_selection:") {
                return pane.session.hasSelection
            }
            if actionID.hasPrefix("write_selection_file:") {
                return pane.session.hasSelection
            }
            return true
        }
    }

    private func executeKeybindActions(_ leaf: KeybindLeaf) {
        let all = leaf.flags.all
        for action in leaf.actions {
            switch action.kind {
            case .ignore, .unbind:
                break
            case .text:
                guard !pane.isReadOnly, let data = action.textBytes, !data.isEmpty else { continue }
                if all {
                    if let writeAllPanes { writeAllPanes(data) } else { pane.session.writeToPty(data) }
                } else {
                    pane.session.writeToPty(data)
                    pane.session.scrollToBottom()
                }
            case .csi, .esc:
                guard !pane.isReadOnly else { continue }
                let prefix = action.kind == .csi ? "\u{1b}[" : "\u{1b}" 
                let data = Data((prefix + (action.parameter ?? "")).utf8)
                if all {
                    if let writeAllPanes { writeAllPanes(data) } else { pane.session.writeToPty(data) }
                } else {
                    pane.session.writeToPty(data)
                    pane.session.scrollToBottom()
                }
            case .named:
                if action.name == "end_key_sequence" { continue }
                if all {
                    if let onAllPanesAction {
                        onAllPanesAction(action.canonical)
                    } else {
                        onAction?(action.canonical)
                    }
                } else {
                    onAction?(action.canonical)
                }
            }
        }
    }

    private func sendKeyEvents(_ events: [KeybindKeyEvent]) {
        guard !pane.isReadOnly else { return }
        for keyEvent in events {
            let sent = pane.session.encodeAndSendKey(
                key: keyEvent.key,
                action: keyEvent.isRepeat ? GHOSTTY_KEY_ACTION_REPEAT : GHOSTTY_KEY_ACTION_PRESS,
                mods: keyEvent.mods.ghosttyMods,
                utf8: keyEvent.utf8,
                unshiftedCodepoint: keyEvent.unshiftedCodepoint
            )
            if !sent, let chars = keyEvent.characters, !chars.isEmpty {
                pane.session.writeText(chars)
            }
        }
    }

    private func hideMouseForTyping() {
        guard config.mouseHideWhileTyping else { return }
        TerminalMouseVisibility.shared.hide()
    }

    private func scrollToBottomForKeystroke() {
        guard config.scrollToBottom.keystroke else { return }
        pane.session.scrollToBottom()
    }

    private func isPrintableOrDeadKey(_ event: NSEvent) -> Bool {
        switch event.keyCode {
        case 36, 48, 51, 53, 76, 115, 116, 117, 119, 121, 123, 124, 125, 126,
             96, 97, 98, 99, 100, 101, 103, 109, 111, 118, 120, 122:
            return false
        default:
            return !event.modifierFlags.contains(.option)
        }
    }

    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self else { return false }
        let hasMarked = markedTextStorage.length > 0
        let originalHasCommand = event.modifierFlags.contains(.command)
        let originalHasControl = event.modifierFlags.contains(.control)
        let hasPending = keybindDispatcher.hasPendingSequence
        let remapped = config.keyRemaps.apply(to: KeyModifierState.from(event: event))

        // Try keybinds before the menu so custom Command/Control bindings and
        // remapped modifiers win over a stale menu shortcut.
        if !hasMarked, originalHasCommand || originalHasControl || hasPending {
            let outcome = executeKeybindIfPossible(event)
            switch outcome {
            case .consumed:
                return true
            case .encodeCurrent:
                handleKeyDown(event, allowKeybind: false)
                return true
            case .notMatched:
                break
            }
        }
        if originalHasControl && !originalHasCommand {
            handleKeyDown(event, allowKeybind: false)
            return true
        }
        if originalHasCommand {
            if remapped.superKey {
                return super.performKeyEquivalent(with: event)
            }
            // Command was remapped away; encode the key instead of letting
            // AppKit invoke a menu shortcut that belonged to the old modifier.
            handleKeyDown(event, allowKeybind: false)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    // MARK: - NSTextInputClient

    public func insertText(_ string: Any, replacementRange: NSRange) {
        let text: String
        if let attr = string as? NSAttributedString {
            text = attr.string
        } else if let str = string as? String {
            text = str
        } else {
            return
        }
        markedTextStorage = NSMutableAttributedString()
        markedRangeStorage = NSRange(location: NSNotFound, length: 0)
        imeCommittedInKeyDown = true
        if !text.isEmpty && !pane.isReadOnly {
            clearSelectionOnTyping()
            pane.session.writeText(text)
            hideMouseForTyping()
            scrollToBottomForKeystroke()
        }
        requestRender()
    }

    public func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        if let attr = string as? NSAttributedString {
            markedTextStorage = NSMutableAttributedString(attributedString: attr)
        } else if let str = string as? String {
            markedTextStorage = NSMutableAttributedString(string: str)
        } else {
            markedTextStorage = NSMutableAttributedString()
        }
        if markedTextStorage.length > 0 {
            markedRangeStorage = NSRange(location: 0, length: markedTextStorage.length)
        } else {
            markedRangeStorage = NSRange(location: NSNotFound, length: 0)
        }
        selectedRangeStorage = selectedRange
        imeCommittedInKeyDown = true
        requestRender()
    }

    public func unmarkText() {
        markedTextStorage = NSMutableAttributedString()
        markedRangeStorage = NSRange(location: NSNotFound, length: 0)
        requestRender()
    }

    public func selectedRange() -> NSRange { selectedRangeStorage }
    public func markedRange() -> NSRange { markedRangeStorage }
    public func hasMarkedText() -> Bool { markedTextStorage.length > 0 }
    public func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }

    public func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? {
        guard range.length > 0 else { return nil }
        guard let selected = pane.session.copySelection(trimTrailingSpaces: false), !selected.isEmpty else {
            return nil
        }
        return NSAttributedString(
            string: selected,
            attributes: [.font: accessibilityFont()]
        )
    }

    public func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        let snap = worker.snapshot()
        let scale = max(1, snap.scale)
        let cw = snap.cellWidthPx / scale
        let ch = snap.cellHeightPx / scale
        let padLeft = snap.paddingLeftPx / scale
        let padTop = snap.paddingTopPx / scale
        var x = padLeft
        var y = padTop
        var width = cw
        let height = max(ch, snap.cellHeightPx / scale)
        let selectedRange = accessibilitySelectedTextRange()
        if range.length > 0, range != selectedRange,
           let topLeft = pane.session.selectionTopLeftViewportCell()
        {
            // QuickLook anchors at the selection's top-left cell.
            x = padLeft + CGFloat(topLeft.col) * cw - 2
            y = padTop + CGFloat(topLeft.row) * ch + 2
        } else if snap.cursor.inViewport {
            let cursor = snap.cursor
            x = padLeft + (CGFloat(cursor.col) + 0.5) * cw
            y = padTop + CGFloat(cursor.row) * ch
        } else {
            x = padLeft + CGFloat(range.location + range.length) * cw
        }
        if range.length == 0 {
            width = 0
            x += cw * CGFloat(range.location + range.length)
        }
        let localRect = NSRect(x: x, y: y, width: width, height: height)
        let windowRect = convert(localRect, to: nil)
        return window?.convertToScreen(windowRect) ?? windowRect
    }

    public func characterIndex(for point: NSPoint) -> Int { 0 }

    public override func doCommand(by selector: Selector) {
    }

    // MARK: - Mouse & Scroll

    private func clearSelectionOnTyping() {
        guard config.selectionClearOnTyping, pane.session.hasSelection else { return }
        stopSelectionAutoScroll()
        pane.session.clearSelection()
    }

    /// Headless tests can pin the render snapshot geometry used for pointer
    /// coordinate mapping without running the Metal render thread.
    var testSnapshotOverride: TerminalRenderSnapshot?

    private func selectionSnapshot() -> TerminalRenderSnapshot {
        testSnapshotOverride ?? worker.snapshot()
    }

    private func selectionGeometry(from snap: TerminalRenderSnapshot) -> TerminalSelectionGeometry {
        let scale = max(1, snap.scale)
        return TerminalSelectionGeometry(
            columns: snap.cols,
            rows: snap.rows,
            cellWidthPx: snap.cellWidthPx,
            cellHeightPx: snap.cellHeightPx,
            paddingLeftPx: snap.paddingLeftPx,
            paddingTopPx: snap.paddingTopPx,
            screenHeightPx: max(1, bounds.height * scale)
        )
    }

    private func pointerState(for event: NSEvent) -> (px: CGPoint, geometry: TerminalSelectionGeometry) {
        pointerState(forLocalPoint: convert(event.locationInWindow, from: nil))
    }

    private func pointerState(forLocalPoint point: NSPoint) -> (px: CGPoint, geometry: TerminalSelectionGeometry) {
        let snap = selectionSnapshot()
        let scale = max(1, snap.scale)
        let px = CGPoint(x: point.x * scale, y: point.y * scale)
        return (px, selectionGeometry(from: snap))
    }

    /// Ghostty `SurfaceMouse.isRectangleSelectState`: Alt/Option on macOS.
    static func isRectangleSelect(_ flags: NSEvent.ModifierFlags) -> Bool {
        flags.contains(.option)
    }

    private func updateSelectionAutoScroll(for outcome: SelectionGestureOutcome) {
        if outcome.shouldStopAutoscroll {
            stopSelectionAutoScroll()
            return
        }
        if selectionScrollTimer == nil {
            let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.stepSelectionAutoScroll()
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            selectionScrollTimer = timer
        }
    }

    private func stopSelectionAutoScroll() {
        selectionScrollTimer?.invalidate()
        selectionScrollTimer = nil
    }

    var isSelectionAutoScrollActive: Bool { selectionScrollTimer != nil }

    func stepSelectionAutoScroll() {
        guard leftMouseSelectionActive, let px = selectionPointerPx else {
            stopSelectionAutoScroll()
            return
        }
        let snap = selectionSnapshot()
        let geometry = selectionGeometry(from: snap)
        let outcome = pane.session.selectionGestureAutoscrollTick(
            positionPx: px,
            geometry: geometry,
            rectangle: selectionRectangle
        )
        if outcome.shouldStopAutoscroll {
            stopSelectionAutoScroll()
        }
        updateMouseCursor(linkHover: false, draggingSelection: true)
        requestRender()
    }

    /// Mouse reporting takes over pointer input: abandon any text-selection
    /// gesture and clear the selection, matching Ghostty's mouse button path.
    private func prepareForMouseReporting() {
        stopSelectionAutoScroll()
        if leftMouseSelectionActive || pane.session.selectionGestureState.clickCount > 0 {
            pane.session.resetSelectionGesture()
        }
        leftMouseSelectionActive = false
        selectionPointerPx = nil
        if pane.session.hasSelection {
            pane.session.clearSelection()
        }
    }

    /// Deep press (force click) during a left drag selects the pressed word
    /// and consumes the active gesture.
    func handleDeepPress() {
        guard leftMouseSelectionActive else { return }
        stopSelectionAutoScroll()
        _ = pane.session.selectionGestureDeepPress()
        requestRender()
    }

    private func cellCoord(for point: NSPoint) -> (col: Int, row: Int) {
        let state = pointerState(forLocalPoint: point)
        return state.geometry.viewportCell(x: Double(state.px.x), y: Double(state.px.y))
    }

    private func cellCoord(for event: NSEvent) -> (col: Int, row: Int) {
        cellCoord(for: convert(event.locationInWindow, from: nil))
    }

    private func updateMouseCursor(linkHover: Bool, draggingSelection: Bool = false) {
        let kind = TerminalMouseCursor.resolve(
            shape: pane.session.mouseShape,
            linkHover: linkHover,
            draggingSelection: draggingSelection,
            current: terminalMouseKind
        )
        terminalMouseKind = kind
        TerminalMouseCursor.cursor(for: kind).set()
    }

    private func refreshHoverLink(col: Int, row: Int, mods: LinkMods) {
        let link = linkRangeAt(col: col, row: row, mods: mods)
        if pane.hoveredLinkURL != link?.text {
            pane.hoveredLinkURL = link?.text
        }
        pane.hoveredLinkIsOSC8 = link?.isOSC8 ?? false
        pane.hoveredLinkIsPath = link?.isPath ?? false
        pane.hoveredLinkAction = link?.action ?? .open
        let cells = link?.cells ?? []
        if hoverLinkCells != cells {
            hoverLinkCells = cells
            requestRender()
        }
    }

    private func shouldReportMouse(_ event: NSEvent) -> Bool {
        guard config.mouseReporting,
              pane.mouseReportingEnabled,
              !pane.isReadOnly,
              pane.session.isMouseTrackingActive
        else { return false }
        if config.mouseShiftCapture == "never" { return false }
        if config.mouseShiftCapture == "always" { return true }
        return !event.modifierFlags.contains(.shift)
    }

    private func sendMouse(_ event: NSEvent, action: GhosttyMouseAction, button: GhosttyMouseButton?) {
        let pt = convert(event.locationInWindow, from: nil)
        let snap = worker.snapshot()
        let scale = window?.backingScaleFactor ?? snap.scale
        pane.session.encodeAndSendMouse(
            action: action,
            button: button,
            mods: ghosttyMods(from: event.modifierFlags),
            positionPx: CGPoint(x: pt.x * scale, y: pt.y * scale),
            screenSizePx: CGSize(width: bounds.width * scale, height: bounds.height * scale),
            cellWidthPx: UInt32(max(1, round(snap.cellWidthPx))),
            cellHeightPx: UInt32(max(1, round(snap.cellHeightPx))),
            paddingLeftPx: UInt32(max(0, round(snap.paddingLeftPx))),
            paddingTopPx: UInt32(max(0, round(snap.paddingTopPx))),
            paddingRightPx: UInt32(max(0, round(snap.paddingRightPx))),
            paddingBottomPx: UInt32(max(0, round(snap.paddingBottomPx))),
            anyButtonPressed: anyMouseButtonPressed
        )
    }

    public override func mouseDown(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        updateShaderMouse(event)
        if pane.holdingAfterExit {
            pane.requestCloseHeld?()
            return
        }
        onFocus?()
        window?.makeFirstResponder(self)
        anyMouseButtonPressed = true
        previousPressureStage = 0

        let linkMods = LinkMods(modifierFlags: event.modifierFlags)
        let (clickCol, clickRow) = cellCoord(for: event)
        if let link = linkRangeAt(col: clickCol, row: clickRow, mods: linkMods) {
            performLink(link)
            return
        }

        if shouldReportMouse(event) {
            prepareForMouseReporting()
            sendMouse(event, action: GHOSTTY_MOUSE_ACTION_PRESS, button: GHOSTTY_MOUSE_BUTTON_LEFT)
            return
        }

        stopSelectionAutoScroll()
        let state = pointerState(for: event)
        selectionPointerPx = state.px
        selectionRectangle = Self.isRectangleSelect(event.modifierFlags)
        let timeNs = UInt64(max(0.0, event.timestamp) * 1_000_000_000.0)
        let ctrlOrSuper = event.modifierFlags.contains(.control) || event.modifierFlags.contains(.command)
        let outcome = pane.session.selectionGesturePress(
            positionPx: state.px,
            timeNs: timeNs,
            ctrlOrSuper: ctrlOrSuper,
            geometry: state.geometry
        )
        leftMouseSelectionActive = true
        if outcome.clickCount == 2, outcome.producedSelection {
            // Ghostty overrides the gesture's word selection with the link
            // under a double click when link detection finds one.
            let cell = state.geometry.viewportCell(x: Double(state.px.x), y: Double(state.px.y))
            // Double-click link detection ignores highlight modifier rules,
            // matching Ghostty's `linkAtPin(pin, null)`.
            if let link = linkRangeAt(col: cell.col, row: cell.row, mods: nil), !link.cells.isEmpty {
                var minRow = Int.max
                var maxRow = 0
                var minCol = Int.max
                var maxCol = 0
                for key in link.cells {
                    let row = key / 65536
                    let col = key % 65536
                    minRow = min(minRow, row)
                    maxRow = max(maxRow, row)
                    minCol = min(minCol, col)
                    maxCol = max(maxCol, col)
                }
                pane.session.setSelection(
                    startCol: minCol,
                    startRow: minRow,
                    endCol: maxCol,
                    endRow: maxRow
                )
            }
        }
        updateMouseCursor(linkHover: false, draggingSelection: outcome.clickCount > 0)
        requestRender()
    }

    public override func mouseDragged(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        updateShaderMouse(event)
        if shouldReportMouse(event) {
            if leftMouseSelectionActive {
                prepareForMouseReporting()
            }
            sendMouse(event, action: GHOSTTY_MOUSE_ACTION_MOTION, button: GHOSTTY_MOUSE_BUTTON_LEFT)
            return
        }
        guard leftMouseSelectionActive else { return }
        let state = pointerState(for: event)
        selectionPointerPx = state.px
        selectionRectangle = Self.isRectangleSelect(event.modifierFlags)
        let outcome = pane.session.selectionGestureDrag(
            positionPx: state.px,
            geometry: state.geometry,
            rectangle: selectionRectangle
        )
        updateSelectionAutoScroll(for: outcome)
        updateMouseCursor(linkHover: false, draggingSelection: true)
        requestRender()
    }

    public override func mouseUp(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        anyMouseButtonPressed = false
        previousPressureStage = 0
        updateShaderMouse(event)
        if shouldReportMouse(event) {
            prepareForMouseReporting()
            sendMouse(event, action: GHOSTTY_MOUSE_ACTION_RELEASE, button: GHOSTTY_MOUSE_BUTTON_LEFT)
            return
        }
        guard leftMouseSelectionActive else { return }
        stopSelectionAutoScroll()
        let state = pointerState(for: event)
        let releaseOutcome = pane.session.selectionGestureRelease(
            positionPx: state.px,
            geometry: state.geometry
        )
        leftMouseSelectionActive = false
        selectionPointerPx = nil
        if performPromptClickIfNeeded(from: state, releaseOutcome: releaseOutcome) {
            updateMouseCursor(linkHover: !hoverLinkCells.isEmpty)
            requestRender()
            return
        }
        // Ghostty copies on left release for every gesture that left a
        // selection (drag, autoscroll, double/triple click, deep press).
        // Single clicks that cleared the selection have nothing to copy, and
        // selection-clear-on-copy does not apply to copy-on-select.
        SelectionClipboard.copySelectionOnSelect(session: pane.session, config: config)
        updateMouseCursor(linkHover: !hoverLinkCells.isEmpty)
        requestRender()
    }

    /// Restricted `cursor-click-to-move` for Gui's own `cl=line` shell
    /// integration. Only a non-dragged single left release with no selection
    /// on an unlocked, non read-only pane asks the session; link clicks and
    /// mouse reporting return from `mouseDown`/`mouseUp` before reaching here.
    private func performPromptClickIfNeeded(
        from state: (px: CGPoint, geometry: TerminalSelectionGeometry),
        releaseOutcome: SelectionGestureOutcome
    ) -> Bool {
        guard config.cursorClickToMove,
              pane.session.hasOwnShellIntegration,
              !pane.isReadOnly,
              releaseOutcome.clickCount == 1,
              !releaseOutcome.dragged,
              !pane.session.hasSelection
        else { return false }
        let cell = state.geometry.viewportCell(x: Double(state.px.x), y: Double(state.px.y))
        return pane.session.applyPromptClickMove(clickCol: cell.col, clickRow: cell.row)
    }

    public override func pressureChange(with event: NSEvent) {
        super.pressureChange(with: event)
        let stage = event.stage
        if stage == 2, previousPressureStage < 2 {
            handleDeepPress()
        }
        previousPressureStage = stage
    }

    public override func otherMouseDown(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        guard event.buttonNumber == 2 else {
            super.otherMouseDown(with: event)
            return
        }
        updateShaderMouse(event)
        if pane.holdingAfterExit {
            pane.requestCloseHeld?()
            return
        }
        onFocus?()
        window?.makeFirstResponder(self)
        if shouldReportMouse(event) {
            anyMouseButtonPressed = true
            prepareForMouseReporting()
            sendMouse(event, action: GHOSTTY_MOUSE_ACTION_PRESS, button: GHOSTTY_MOUSE_BUTTON_MIDDLE)
            return
        }
        switch config.middleClickAction {
        case "ignore":
            return
        case "clipboard-paste":
            onAction?("paste_from_clipboard")
        default:
            onAction?("paste_from_selection")
        }
    }

    public override func otherMouseUp(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        guard event.buttonNumber == 2 else {
            super.otherMouseUp(with: event)
            return
        }
        anyMouseButtonPressed = false
        updateShaderMouse(event)
        if shouldReportMouse(event) {
            prepareForMouseReporting()
            sendMouse(event, action: GHOSTTY_MOUSE_ACTION_RELEASE, button: GHOSTTY_MOUSE_BUTTON_MIDDLE)
        }
    }

    public override func otherMouseDragged(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        guard event.buttonNumber == 2 else {
            super.otherMouseDragged(with: event)
            return
        }
        updateShaderMouse(event)
        if shouldReportMouse(event) {
            sendMouse(event, action: GHOSTTY_MOUSE_ACTION_MOTION, button: GHOSTTY_MOUSE_BUTTON_MIDDLE)
        }
    }

    public override func rightMouseDown(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        updateShaderMouse(event)
        onFocus?()
        window?.makeFirstResponder(self)
        if shouldReportMouse(event) {
            anyMouseButtonPressed = true
            prepareForMouseReporting()
            sendMouse(event, action: GHOSTTY_MOUSE_ACTION_PRESS, button: GHOSTTY_MOUSE_BUTTON_RIGHT)
            return
        }
        switch config.rightClickAction {
        case "ignore":
            return
        case "copy":
            onAction?("copy_to_clipboard:plain")
            return
        case "paste":
            onAction?("paste_from_clipboard")
            return
        case "copy-or-paste":
            onAction?(pane.session.hasSelection ? "copy_to_clipboard:plain" : "paste_from_clipboard")
            return
        default:
            break
        }
        let s = Strings(language: config.language)
        let menu = NSMenu()
        let copyItem = NSMenuItem(title: s.copy, action: #selector(menuCopy), keyEquivalent: "")
        copyItem.target = self
        copyItem.isEnabled = pane.session.hasSelection
        menu.addItem(copyItem)

        let pasteItem = NSMenuItem(title: s.paste, action: #selector(menuPaste), keyEquivalent: "")
        pasteItem.target = self
        menu.addItem(pasteItem)

        menu.addItem(.separator())
        let splitR = NSMenuItem(title: s.splitRight, action: #selector(menuSplitRight), keyEquivalent: "")
        splitR.target = self
        menu.addItem(splitR)

        let splitD = NSMenuItem(title: s.splitDown, action: #selector(menuSplitDown), keyEquivalent: "")
        splitD.target = self
        menu.addItem(splitD)

        menu.addItem(.separator())
        let findItem = NSMenuItem(title: s.find, action: #selector(menuFind), keyEquivalent: "")
        findItem.target = self
        menu.addItem(findItem)

        let clearItem = NSMenuItem(title: s.clearScrollback, action: #selector(menuClear), keyEquivalent: "")
        clearItem.target = self
        menu.addItem(clearItem)

        menu.addItem(.separator())
        let closeItem = NSMenuItem(title: s.closePane, action: #selector(menuClosePane), keyEquivalent: "")
        closeItem.target = self
        menu.addItem(closeItem)

        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    public override func rightMouseUp(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        anyMouseButtonPressed = false
        updateShaderMouse(event)
        if shouldReportMouse(event) {
            prepareForMouseReporting()
            sendMouse(event, action: GHOSTTY_MOUSE_ACTION_RELEASE, button: GHOSTTY_MOUSE_BUTTON_RIGHT)
        }
    }

    public override func mouseEntered(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        mouseInside = true
        super.mouseEntered(with: event)
        updateShaderMouse(event)
        let (col, row) = cellCoord(for: event)
        refreshHoverLink(col: col, row: row, mods: LinkMods(modifierFlags: event.modifierFlags))
        updateMouseCursor(linkHover: !hoverLinkCells.isEmpty)
    }

    public override func mouseMoved(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        mouseInside = true
        updateShaderMouse(event)
        if shouldReportMouse(event) {
            sendMouse(event, action: GHOSTTY_MOUSE_ACTION_MOTION, button: nil)
            updateMouseCursor(linkHover: false)
            return
        }
        let (col, row) = cellCoord(for: event)
        refreshHoverLink(col: col, row: row, mods: LinkMods(modifierFlags: event.modifierFlags))
        updateMouseCursor(linkHover: !hoverLinkCells.isEmpty)
    }

    public override func mouseExited(with event: NSEvent) {
        mouseInside = false
        if shaderMousePositionPx != nil {
            shaderMousePositionPx = nil
            if !config.customShaders.isEmpty {
                requestRender()
            }
        }
        if pane.hoveredLinkURL != nil || pane.hoveredLinkIsOSC8 {
            pane.clearHoveredLink()
        }
        if !hoverLinkCells.isEmpty {
            hoverLinkCells = []
            requestRender()
        }
        NSCursor.arrow.set()
    }

    public override func cursorUpdate(with event: NSEvent) {
        updateMouseCursor(linkHover: !hoverLinkCells.isEmpty)
    }

    public override func flagsChanged(with event: NSEvent) {
        super.flagsChanged(with: event)
        let mods = LinkMods(modifierFlags: event.modifierFlags)
        let point = window.map { convert($0.mouseLocationOutsideOfEventStream, from: nil) }
        if let point, mouseInside, bounds.contains(point) {
            let (col, row) = cellCoord(for: point)
            refreshHoverLink(col: col, row: row, mods: mods)
            updateMouseCursor(linkHover: !hoverLinkCells.isEmpty)
        } else {
            pane.clearHoveredLink()
            if !hoverLinkCells.isEmpty {
                hoverLinkCells = []
                requestRender()
            }
            if mouseInside {
                updateMouseCursor(linkHover: false)
            }
        }
    }

    public override func scrollWheel(with event: NSEvent) {
        TerminalMouseVisibility.shared.show()
        let cellHeight = currentCellHeightPoints
        let deltaRows = scrollWheelAccumulator.rows(
            deltaY: event.scrollingDeltaY,
            precise: event.hasPreciseScrollingDeltas,
            cellHeight: cellHeight,
            multiplier: config.mouseScrollMultiplier
        )
        guard deltaRows != 0 else { return }

        if shouldReportMouse(event) {
            let btn: GhosttyMouseButton = event.scrollingDeltaY > 0
                ? GHOSTTY_MOUSE_BUTTON_FOUR
                : GHOSTTY_MOUSE_BUTTON_FIVE
            for _ in 0..<abs(deltaRows) {
                sendMouse(event, action: GHOSTTY_MOUSE_ACTION_PRESS, button: btn)
            }
            return
        }

        pane.session.scrollViewport(deltaRows: -deltaRows)
    }

    // MARK: - Context Menu Actions

    @objc private func menuCopy() { onAction?("copy_to_clipboard") }
    @objc private func menuPaste() { onAction?("paste_from_clipboard") }
    @objc private func menuSplitRight() { onAction?("new_split:right") }
    @objc private func menuSplitDown() { onAction?("new_split:down") }
    @objc private func menuFind() { onAction?("start_search") }
    @objc private func menuClear() { onAction?("clear_screen") }
    @objc private func menuClosePane() { onAction?("close_surface") }

    // MARK: - URL Detection

    private func performLink(_ link: TerminalLinkDetector.Match) {
        pane.hoveredLinkURL = link.text
        pane.hoveredLinkIsOSC8 = link.isOSC8
        pane.hoveredLinkIsPath = link.isPath
        pane.hoveredLinkAction = link.action
        switch link.action {
        case .open:
            openLink(link)
        case .copyURLToClipboard, .copyToClipboard:
            onAction?("copy_url_to_clipboard")
        }
    }

    private func openLink(_ link: TerminalLinkDetector.Match) {
        if link.isOSC8 {
            if let url = URL(string: link.text) {
                NSWorkspace.shared.open(url)
            }
            return
        }
        let pwd = pane.session.pwd.isEmpty ? pane.workingDirectory : pane.session.pwd
        if let url = TerminalLinkPath.openURL(for: link.text, workingDirectory: pwd) {
            // Opening an application (Finder/TextEdit/browser) must not run
            // inside the mouse-down event; defer to the next main-loop turn.
            DispatchQueue.main.async {
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func linkRangeAt(col: Int, row: Int, mods: LinkMods?) -> TerminalLinkDetector.Match? {
        let osc8 = config.linkOsc8 ? pane.session.hyperlinkRange(col: col, row: row) : nil
        if let oscMatch = TerminalLinkDetector.osc8Match(
            hyperlink: osc8,
            linkOsc8: config.linkOsc8,
            mods: mods
        ) {
            return oscMatch
        }
        guard let cells = worker.lineCellTexts(row: row) else {
            return nil
        }
        return TerminalLinkDetector.match(
            cells: cells,
            row: row,
            hoverCol: col,
            mods: mods,
            rules: config.linkRules,
            linkUrl: config.linkUrl
        )
    }

    // MARK: - macOS -> Ghostty Key & Mod Mapping

    private func ghosttyMods(from flags: NSEvent.ModifierFlags) -> GhosttyMods {
        var m: GhosttyMods = 0
        if flags.contains(.shift) { m |= GhosttyMods(GHOSTTY_MODS_SHIFT) }
        if flags.contains(.control) { m |= GhosttyMods(GHOSTTY_MODS_CTRL) }
        if flags.contains(.option) { m |= GhosttyMods(GHOSTTY_MODS_ALT) }
        if flags.contains(.command) { m |= GhosttyMods(GHOSTTY_MODS_SUPER) }
        if flags.contains(.capsLock) { m |= GhosttyMods(GHOSTTY_MODS_CAPS_LOCK) }
        return m
    }


}

extension LinkMods {
    /// Binding modifiers only (shift/ctrl/alt/super), matching Ghostty's
    /// `Mods.binding()` used for mouse link matching.
    init(modifierFlags flags: NSEvent.ModifierFlags) {
        var mods: LinkMods = []
        if flags.contains(.shift) { mods.insert(.shift) }
        if flags.contains(.control) { mods.insert(.ctrl) }
        if flags.contains(.option) { mods.insert(.alt) }
        if flags.contains(.command) { mods.insert(.superMod) }
        self = mods
    }
}
