import AppKit
import Foundation
import Metal
import QuartzCore

private final class TerminalMetalDisplayLinkDelegate: NSObject, CAMetalDisplayLinkDelegate {
    weak var owner: TerminalRenderWorker?

    func metalDisplayLink(_ link: CAMetalDisplayLink, needsUpdate update: CAMetalDisplayLink.Update) {
        owner?.displayLinkDidUpdate(link: link, drawable: update.drawable)
    }
}

/// Dedicated render thread. Owns the Metal renderer, its glyph atlases and
/// row caches, the render-state reader, and a CAMetalDisplayLink bound to the
/// view's layer. The main thread only publishes input snapshots and asks for
/// frames; vsync pacing and drawable acquisition happen on the render thread.
final class TerminalRenderWorker: @unchecked Sendable {
    private struct Input {
        var session: GhosttySession
        var layer: CAMetalLayer?
        var fontSet: TerminalFontSet
        var config: GuiConfig
        var tokens: ThemeTokens
        var viewportPx: CGSize
        var scale: CGFloat
        var isFocused: Bool
        var cursorBlinkOn: Bool
        var preedit: String?
        var hoverLinkCells: Set<Int>
        var backgroundImage: TerminalBackgroundImage?
        var isVisible: Bool
        var onNeedsMainRender: (() -> Void)?
        var focusGainedAt: TimeInterval?
        var mousePositionPx: SIMD2<Float>?
        var mousePressed: Bool
    }

    private let stateLock = NSLock()
    private let stopCondition = NSCondition()
    private var renderThreadFinished = false
    private var input: Input?
    private var renderer: TerminalRenderer?
    private var frameReader: TerminalRenderFrameReader?
    private var activeSession: GhosttySession?
    private var frameRequested = false
    private var stopped = false
    private var renderThread: Thread?
    private var renderRunLoop: CFRunLoop?
    private var wakeQueued = false

    // Render-thread-only state.
    private var metalLink: CAMetalDisplayLink?
    private var linkDelegate: TerminalMetalDisplayLinkDelegate?
    private var linkLayer: CAMetalLayer?
    private var animationTimer: Timer?
    private var heldFrameDeferred = false

    var testRenderHook: (() -> Void)?
    /// Invoked on the render thread after a frame has been drawn, so tests can
    /// observe held frames without polling. Not used by the app.
    var testDrawHook: (() -> Void)?

    func update(
        session: GhosttySession,
        layer: CAMetalLayer?,
        fontSet: TerminalFontSet,
        config: GuiConfig,
        tokens: ThemeTokens,
        viewportPx: CGSize,
        scale: CGFloat,
        isFocused: Bool,
        cursorBlinkOn: Bool,
        preedit: String?,
        hoverLinkCells: Set<Int> = [],
        backgroundImage: TerminalBackgroundImage?,
        isVisible: Bool = true,
        onNeedsMainRender: (() -> Void)?,
        focusGainedAt: TimeInterval? = nil,
        mousePositionPx: SIMD2<Float>? = nil,
        mousePressed: Bool = false
    ) {
        stateLock.lock()
        if !stopped {
            input = Input(
                session: session,
                layer: layer,
                fontSet: fontSet,
                config: config,
                tokens: tokens,
                viewportPx: viewportPx,
                scale: scale,
                isFocused: isFocused,
                cursorBlinkOn: cursorBlinkOn,
                preedit: preedit,
                hoverLinkCells: hoverLinkCells,
                backgroundImage: backgroundImage,
                isVisible: isVisible,
                onNeedsMainRender: onNeedsMainRender,
                focusGainedAt: focusGainedAt,
                mousePositionPx: mousePositionPx,
                mousePressed: mousePressed
            )
        }
        stateLock.unlock()
    }

    func clearInput() {
        stateLock.lock()
        input = nil
        frameRequested = false
        stateLock.unlock()
        enqueueWake()
    }

    func stop() {
        stateLock.lock()
        if stopped {
            stateLock.unlock()
            return
        }
        stopped = true
        frameRequested = false
        input = nil
        let runLoop = renderRunLoop
        stateLock.unlock()
        if let runLoop {
            CFRunLoopPerformBlock(runLoop, CFRunLoopMode.defaultMode.rawValue as CFString) {
                CFRunLoopStop(runLoop)
            }
            CFRunLoopWakeUp(runLoop)
        }
    }

    /// Stops the render thread and waits for any in-flight frame read/draw to
    /// return before the owning pane destroys its session. On the main thread
    /// this pumps the run loop instead of blocking a task that may need main.
    func stopAndWait(timeout: TimeInterval = 2) {
        stop()
        let deadline = Date().addingTimeInterval(max(0, timeout))
        stopCondition.lock()
        while !renderThreadFinished {
            stateLock.lock()
            let thread = renderThread
            stateLock.unlock()
            if thread == nil || Date() >= deadline { break }
            if Thread.isMainThread {
                stopCondition.unlock()
                RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.002))
                stopCondition.lock()
            } else {
                _ = stopCondition.wait(until: Date().addingTimeInterval(0.01))
            }
        }
        stopCondition.unlock()
    }

    func requestFrame() {
        stateLock.lock()
        if stopped {
            stateLock.unlock()
            return
        }
        frameRequested = true
        if renderThread == nil {
            stopCondition.lock()
            renderThreadFinished = false
            stopCondition.unlock()
            let thread = Thread { [self] in renderThreadMain() }
            thread.name = "com.gui.mac.renderer"
            thread.qualityOfService = .userInteractive
            renderThread = thread
            thread.start()
        }
        stateLock.unlock()
        enqueueWake()
    }

    func snapshot() -> TerminalRenderSnapshot {
        stateLock.lock()
        let current = renderer
        stateLock.unlock()
        return current?.snapshot() ?? TerminalRenderSnapshot()
    }

    func lineText(row: Int) -> String? {
        stateLock.lock()
        let current = renderer
        stateLock.unlock()
        return current?.lineText(row: row)
    }

    func lineCellTexts(row: Int) -> [String]? {
        stateLock.lock()
        let current = renderer
        stateLock.unlock()
        return current?.lineCellTexts(row: row)
    }

    // MARK: - Render thread

    private func enqueueWake() {
        stateLock.lock()
        if stopped || wakeQueued || renderRunLoop == nil {
            stateLock.unlock()
            return
        }
        wakeQueued = true
        let runLoop = renderRunLoop
        stateLock.unlock()
        guard let runLoop else { return }
        CFRunLoopPerformBlock(runLoop, CFRunLoopMode.defaultMode.rawValue as CFString) { [weak self] in
            self?.renderThreadWake()
        }
        CFRunLoopWakeUp(runLoop)
    }

    private func renderThreadMain() {
        defer {
            activeSession = nil
            frameReader = nil
            stopCondition.lock()
            renderThreadFinished = true
            stopCondition.broadcast()
            stopCondition.unlock()
        }
        let runLoop = RunLoop.current
        runLoop.add(NSMachPort(), forMode: .default)
        let cfRunLoop = CFRunLoopGetCurrent()

        stateLock.lock()
        if stopped {
            stateLock.unlock()
            return
        }
        renderRunLoop = cfRunLoop
        let pending = frameRequested
        wakeQueued = false
        stateLock.unlock()

        if pending {
            renderThreadWake()
        }
        while true {
            stateLock.lock()
            let stop = stopped
            stateLock.unlock()
            if stop { break }
            CFRunLoopRunInMode(CFRunLoopMode.defaultMode, 1.0, false)
        }

        animationTimer?.invalidate()
        animationTimer = nil
        metalLink?.invalidate()
        metalLink = nil
        linkDelegate = nil
        linkLayer = nil
        stateLock.lock()
        renderRunLoop = nil
        wakeQueued = false
        stateLock.unlock()
    }

    private func renderThreadWake() {
        stateLock.lock()
        wakeQueued = false
        let stop = stopped
        let hasRequest = frameRequested
        let currentInput = input
        stateLock.unlock()
        if stop { return }

        testRenderHook?()

        guard let currentInput else {
            metalLink?.isPaused = true
            return
        }
        guard currentInput.session.state == .active else {
            // The host session has begun closing/destroying; drop the strong
            // session reference and wait for stop() instead of reading it.
            stateLock.lock()
            input = nil
            stateLock.unlock()
            activeSession = nil
            frameReader = nil
            metalLink?.isPaused = true
            return
        }
        guard currentInput.isVisible else {
            metalLink?.isPaused = true
            return
        }
        guard hasRequest else { return }
        if currentInput.session.isRenderHeld {
            heldFrameDeferred = true
            metalLink?.isPaused = true
            return
        }

        configureDisplayLink(layer: currentInput.layer)
        if let link = metalLink {
            if link.isPaused {
                link.isPaused = false
            }
            return
        }

        stateLock.lock()
        let draw = frameRequested && !stopped
        if draw {
            frameRequested = false
        }
        stateLock.unlock()
        if draw {
            renderOnce(drawable: nil)
        }
    }

    private func configureDisplayLink(layer: CAMetalLayer?) {
        guard let layer else {
            if let link = metalLink {
                link.invalidate()
                metalLink = nil
                linkDelegate = nil
                linkLayer = nil
            }
            return
        }
        if let link = metalLink, linkLayer === layer {
            return
        }
        metalLink?.invalidate()
        let delegate = TerminalMetalDisplayLinkDelegate()
        delegate.owner = self
        let link = CAMetalDisplayLink(metalLayer: layer)
        link.delegate = delegate
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 120)
        link.isPaused = true
        link.add(to: RunLoop.current, forMode: .default)
        metalLink = link
        linkDelegate = delegate
        linkLayer = layer
    }

    fileprivate func displayLinkDidUpdate(link: CAMetalDisplayLink, drawable: CAMetalDrawable) {
        guard link === metalLink else { return }
        stateLock.lock()
        let stop = stopped
        let visible = input?.isVisible ?? false
        let session = input?.session
        stateLock.unlock()
        if stop || !visible {
            link.isPaused = true
            return
        }
        if session?.state != .active {
            link.isPaused = true
            return
        }
        if session?.isRenderHeld == true {
            heldFrameDeferred = true
            link.isPaused = true
            return
        }
        stateLock.lock()
        let shouldDraw = frameRequested && !stopped
        if shouldDraw {
            frameRequested = false
        }
        stateLock.unlock()
        guard shouldDraw else {
            stateLock.lock()
            let more = frameRequested && !stopped
            stateLock.unlock()
            if !more {
                link.isPaused = true
            }
            return
        }
        renderOnce(drawable: drawable)
        stateLock.lock()
        let more = frameRequested && !stopped
        stateLock.unlock()
        if !more {
            link.isPaused = true
        }
    }

    private func scheduleAnimation(at nextMs: UInt64, nowMs: UInt64) {
        animationTimer?.invalidate()
        let deltaMs = nextMs > nowMs ? min(nextMs - nowMs, 1000) : 8
        let delay = Double(max(deltaMs, 8)) / 1000.0
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            self?.requestFrame()
        }
        RunLoop.current.add(timer, forMode: .default)
        animationTimer = timer
    }

    private func renderOnce(drawable providedDrawable: CAMetalDrawable?) {
        stateLock.lock()
        guard !stopped, let currentInput = input else {
            stateLock.unlock()
            return
        }
        if renderer == nil {
            renderer = TerminalRenderer.make()
        }
        let activeRenderer = renderer
        let session = currentInput.session
        stateLock.unlock()
        guard let activeRenderer else { return }
        guard session.state == .active else {
            stateLock.lock()
            if input?.session === session {
                input = nil
            }
            stateLock.unlock()
            activeSession = nil
            frameReader = nil
            metalLink?.isPaused = true
            return
        }

        if activeSession !== session || frameReader == nil {
            activeSession = session
            frameReader = TerminalRenderFrameReader(session: session)
            activeRenderer.invalidateAll()
        }

        let nowMs = UInt64(DispatchTime.now().uptimeNanoseconds / 1_000_000)

        let metrics = activeRenderer.prepare(
            config: currentInput.config,
            fontSet: currentInput.fontSet,
            viewportPx: currentInput.viewportPx,
            scale: currentInput.scale,
            tokens: currentInput.tokens
        )
        let geometry = session.terminalGeometry()
        if Int(geometry.cols) != metrics.cols || Int(geometry.rows) != metrics.rows
            || geometry.cellWidthPx != metrics.cellWidthPx || geometry.cellHeightPx != metrics.cellHeightPx
        {
            session.resize(
                cols: UInt16(metrics.cols),
                rows: UInt16(metrics.rows),
                cellWidthPx: metrics.cellWidthPx,
                cellHeightPx: metrics.cellHeightPx
            )
        }
        // Synchronized output (mode 2026) holds the displayed frame. Geometry
        // above still syncs so a viewport resize can end the hold in the
        // terminal; while held, no animation advances and no frame is drawn.
        if session.isRenderHeld {
            animationTimer?.invalidate()
            animationTimer = nil
            stateLock.lock()
            if !stopped {
                frameRequested = true
            }
            stateLock.unlock()
            metalLink?.isPaused = true
            heldFrameDeferred = true
            return
        }
        heldFrameDeferred = false
        var nextAnimationMs = session.kittyAnimationTick(nowMs: nowMs)
        if activeRenderer.hasActiveCustomShaders,
           currentInput.config.customShaderAnimation.isActive(isFocused: currentInput.isFocused)
        {
            let shaderNextMs = nowMs + 8
            nextAnimationMs = nextAnimationMs.map { min($0, shaderNextMs) } ?? shaderNextMs
        }
        if let nextMs = nextAnimationMs {
            scheduleAnimation(at: nextMs, nowMs: nowMs)
        } else {
            animationTimer?.invalidate()
            animationTimer = nil
        }

        guard let drawable = providedDrawable ?? currentInput.layer?.nextDrawable() else {
            currentInput.onNeedsMainRender?()
            return
        }

        let state = TerminalViewRenderState(
            isFocused: currentInput.isFocused,
            cursorBlinkOn: currentInput.cursorBlinkOn,
            preedit: currentInput.preedit,
            hoverLinkCells: currentInput.hoverLinkCells,
            focusGainedAt: currentInput.focusGainedAt,
            mousePositionPx: currentInput.mousePositionPx,
            mousePressed: currentInput.mousePressed,
            frameTime: ProcessInfo.processInfo.systemUptime
        )
        if let reader = frameReader {
            activeRenderer.draw(
                drawable: drawable,
                reader: reader,
                config: currentInput.config,
                tokens: currentInput.tokens,
                state: state,
                backgroundImage: currentInput.backgroundImage
            )
        }
        testDrawHook?()
    }
}
