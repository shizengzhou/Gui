import AppKit
import Foundation
import GuiCoreFFI
import Metal
import QuartzCore
import XCTest
@testable import Gui

private final class TestCounter {
    private let condition = NSCondition()
    private var value = 0

    func increment() {
        condition.lock()
        value += 1
        condition.broadcast()
        condition.unlock()
    }

    var count: Int {
        condition.lock()
        defer { condition.unlock() }
        return value
    }

    func wait(atLeast target: Int, timeout: TimeInterval = 3.0) -> Bool {
        condition.lock()
        defer { condition.unlock() }
        let deadline = Date().addingTimeInterval(timeout)
        while value < target {
            if !condition.wait(until: deadline) { break }
        }
        return value >= target
    }
}

private func waitUntil(
    timeout: TimeInterval = 5.0,
    _ condition: () -> Bool
) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if condition() { return true }
        Thread.sleep(forTimeInterval: 0.005)
    }
    return condition()
}

private func makeTestSession(
    cols: UInt16 = 40,
    rows: UInt16 = 10,
    config: GuiConfig? = nil
) -> GhosttySession {
    let theme = TerminalTheme.createDesign(light: false)
    let session = GhosttySession(cols: cols, rows: rows, theme: theme)
    if let config {
        session.applyConfig(config, theme: theme)
    }
    return session
}

private func makeConfig(_ text: String) -> GuiConfig {
    var config = GuiConfig()
    config.applyText(text)
    return config
}

private func numberedLines(
    count: Int,
    prefix: String,
    width: Int = 80
) -> String {
    var out = ""
    out.reserveCapacity(count * (width + 2))
    for i in 0..<count {
        let raw = "\(prefix) \(String(format: "%05d", i)) " + String(repeating: "abcdefghijklmnopqrstuvwxyz 0123456789 ", count: 4)
        let line = String(raw.prefix(width))
        out += line + "\r\n"
    }
    return out
}

private func frameText(_ session: GhosttySession) -> String {
    session.extractFrame().cellsByRow.map { $0.map(\.text).joined() }.joined(separator: "\n")
}

final class RenderHoldTests: XCTestCase {
    func testMode2026HoldStateAndEveryReleasePath() {
        let session = makeTestSession(cols: 40, rows: 10)
        defer { session.close() }
        let mode = ghostty_mode_new(2026, false)

        XCTAssertFalse(session.isRenderHeld)
        XCTAssertEqual(session.currentMode(mode), false)

        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)
        XCTAssertEqual(session.currentMode(mode), true)

        // Starting a hold twice is a no-op.
        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)

        session.feedVT("\u{1b}[?2026l")
        XCTAssertFalse(session.isRenderHeld)
        XCTAssertEqual(session.currentMode(mode), false)

        // Ending a hold that is not active is a no-op.
        session.feedVT("\u{1b}[?2026l")
        XCTAssertFalse(session.isRenderHeld)

        // A resize ends the hold even when the dimensions are unchanged.
        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)
        session.resize(cols: 40, rows: 10, cellWidthPx: 8, cellHeightPx: 16)
        XCTAssertFalse(session.isRenderHeld)
        XCTAssertEqual(session.currentMode(mode), false)

        // Program reset (RIS) ends the hold.
        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)
        session.feedVT("\u{1b}c")
        XCTAssertFalse(session.isRenderHeld)
        XCTAssertEqual(session.currentMode(mode), false)

        // Host reset ends the hold as well.
        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)
        session.resetTerminal()
        XCTAssertFalse(session.isRenderHeld)
        XCTAssertEqual(session.currentMode(mode), false)
    }

    func testRenderWorkerDefersHeldFramesThenDrawsLatestAfterReleaseAndReset() {
        let session = makeTestSession(cols: 40, rows: 6)
        defer { session.close() }
        let worker = TerminalRenderWorker()
        defer { worker.stop() }

        let config = makeConfig("scrollback-compression = false\n")
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        let wakes = TestCounter()
        let renderAttempts = TestCounter()
        worker.testRenderHook = { wakes.increment() }
        worker.update(
            session: session,
            layer: nil,
            fontSet: fonts,
            config: config,
            tokens: tokens,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            isFocused: true,
            cursorBlinkOn: false,
            preedit: nil,
            backgroundImage: nil,
            isVisible: true,
            onNeedsMainRender: { renderAttempts.increment() }
        )
        session.onFrameDirty = { worker.requestFrame() }

        session.feedVT("BEFORE")
        XCTAssertTrue(renderAttempts.wait(atLeast: 1), "initial frame must render")
        XCTAssertTrue(wakes.wait(atLeast: 1))
        XCTAssertEqual(renderAttempts.count, 1)

        // Starting a hold must stop the worker before it reaches the frame
        // read/draw path.
        let holdWake = wakes.count + 1
        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)
        XCTAssertTrue(wakes.wait(atLeast: holdWake), "worker must observe the held request")
        XCTAssertEqual(renderAttempts.count, 1, "held state must not draw")

        // Output while held is deferred rather than drawn.
        let heldOutputWake = wakes.count + 1
        session.feedVT("\u{1b}[2J\u{1b}[HHELD-LATEST")
        XCTAssertTrue(wakes.wait(atLeast: heldOutputWake))
        XCTAssertEqual(renderAttempts.count, 1, "output during a hold must stay deferred")

        // Releasing the hold draws the latest state exactly once.
        session.feedVT("\u{1b}[?2026l")
        XCTAssertFalse(session.isRenderHeld)
        XCTAssertTrue(renderAttempts.wait(atLeast: 2), "release must draw the deferred frame")
        XCTAssertEqual(renderAttempts.count, 2, "the deferred frame must be drawn once")
        XCTAssertTrue(frameText(session).contains("HELD-LATEST"))

        // RIS ends the hold and resumes rendering.
        let risHoldWake = wakes.count + 1
        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)
        XCTAssertTrue(wakes.wait(atLeast: risHoldWake))
        XCTAssertEqual(renderAttempts.count, 2)

        let risWake = wakes.count + 1
        session.feedVT("\u{1b}c")
        XCTAssertFalse(session.isRenderHeld, "RIS must end the render hold")
        XCTAssertTrue(renderAttempts.wait(atLeast: 3), "RIS must resume rendering")
        XCTAssertTrue(wakes.wait(atLeast: risWake))
        XCTAssertEqual(renderAttempts.count, 3)

        let afterResetWake = wakes.count + 1
        session.feedVT("AFTER-RIS")
        XCTAssertTrue(renderAttempts.wait(atLeast: 4))
        XCTAssertTrue(wakes.wait(atLeast: afterResetWake))
        XCTAssertTrue(frameText(session).contains("AFTER-RIS"))
    }

    func testRenderWorkerHeldMetalFrameStaysUntilReleaseThenDrawsLatest() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let session = makeTestSession(cols: 40, rows: 6)
        defer { session.close() }
        let config = makeConfig("scrollback-compression = false\n")
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))

        let layer = CAMetalLayer()
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.displayP3)
        layer.framebufferOnly = true
        layer.drawableSize = CGSize(width: 400, height: 200)

        let worker = TerminalRenderWorker()
        defer { worker.stop() }
        let wakes = TestCounter()
        let draws = TestCounter()
        worker.testRenderHook = { wakes.increment() }
        worker.testDrawHook = { draws.increment() }
        worker.update(
            session: session,
            layer: layer,
            fontSet: fonts,
            config: config,
            tokens: tokens,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            isFocused: true,
            cursorBlinkOn: false,
            preedit: nil,
            backgroundImage: nil,
            isVisible: true,
            onNeedsMainRender: {}
        )
        session.onFrameDirty = { worker.requestFrame() }

        session.feedVT("BEFORE")
        XCTAssertTrue(draws.wait(atLeast: 1), "initial Metal frame must draw")
        XCTAssertTrue(worker.lineText(row: 0)?.contains("BEFORE") == true)

        let holdWake = wakes.count + 1
        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)
        XCTAssertTrue(wakes.wait(atLeast: holdWake))
        XCTAssertEqual(draws.count, 1, "starting a hold must not draw")

        let heldWake = wakes.count + 1
        session.feedVT("\u{1b}[2J\u{1b}[HHELD-METAL-LATEST")
        XCTAssertTrue(wakes.wait(atLeast: heldWake))
        XCTAssertEqual(draws.count, 1, "output while held must not draw")
        XCTAssertTrue(worker.lineText(row: 0)?.contains("BEFORE") == true, "the displayed frame stays unchanged while held")

        session.feedVT("\u{1b}[?2026l")
        XCTAssertFalse(session.isRenderHeld)
        XCTAssertTrue(draws.wait(atLeast: 2), "releasing the hold must draw the latest frame")
        XCTAssertTrue(worker.lineText(row: 0)?.contains("HELD-METAL-LATEST") == true)

        // A synchronized update wrapped in one write must show its final state.
        let quickBase = draws.count
        session.feedVT("\u{1b}[2J\u{1b}[HQUICK-START\u{1b}[?2026h\u{1b}[HQUICK-LATEST\u{1b}[?2026l")
        XCTAssertFalse(session.isRenderHeld)
        XCTAssertTrue(draws.wait(atLeast: quickBase + 1))
        XCTAssertTrue(worker.lineText(row: 0)?.contains("QUICK-LATEST") == true)
    }

    func testRenderHoldPausesAndResumesCustomShaderAnimation() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("gui-hold-shader-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let shaderURL = directory.appendingPathComponent("hold.glsl")
        let shaderSource = """
        void mainImage(out vec4 fragColor, in vec2 fragCoord) {
            vec2 uv = fragCoord / iResolution.xy;
            fragColor = texture2D(iChannel0, uv);
        }
        """
        try shaderSource.write(to: shaderURL, atomically: true, encoding: .utf8)

        var config = GuiConfig()
        config.customShaders = [shaderURL.path]
        config.customShaderAnimation = .always
        config.scrollbackCompression = false
        let session = makeTestSession(cols: 20, rows: 6, config: config)
        defer { session.close() }
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        let worker = TerminalRenderWorker()
        defer { worker.stop() }
        let wakes = TestCounter()
        let renderAttempts = TestCounter()
        worker.testRenderHook = { wakes.increment() }
        worker.update(
            session: session,
            layer: nil,
            fontSet: fonts,
            config: config,
            tokens: tokens,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            isFocused: true,
            cursorBlinkOn: false,
            preedit: nil,
            backgroundImage: nil,
            isVisible: true,
            onNeedsMainRender: { renderAttempts.increment() }
        )
        session.onFrameDirty = { worker.requestFrame() }
        session.feedVT("shader animation")
        XCTAssertTrue(renderAttempts.wait(atLeast: 2), "custom shader animation must schedule follow-up frames")
        XCTAssertTrue(wakes.wait(atLeast: 2))

        let beforeHold = renderAttempts.count
        let holdWake = wakes.count + 1
        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(wakes.wait(atLeast: holdWake), "hold request must reach the worker")
        XCTAssertFalse(
            renderAttempts.wait(atLeast: beforeHold + 1, timeout: 0.15),
            "a held frame must not advance custom shader animation"
        )

        session.feedVT("\u{1b}[?2026l")
        XCTAssertTrue(
            renderAttempts.wait(atLeast: beforeHold + 2),
            "releasing the hold must resume custom shader animation frames"
        )
    }

    func testRenderHoldPausesAndResumesKittyAnimation() throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            throw XCTSkip("No Metal device available in this environment")
        }
        let session = makeTestSession(cols: 20, rows: 6)
        defer { session.close() }
        let commands = "\u{1b}_Ga=T,f=32,i=1,s=1,v=1,c=1,r=1;/wAA/w==\u{1b}\\"
            + "\u{1b}_Ga=f,f=32,i=1,s=1,v=1,z=40;AAD//w==\u{1b}\\"
            + "\u{1b}_Ga=a,i=1,r=1,z=30\u{1b}\\"
            + "\u{1b}_Ga=a,i=1,s=3\u{1b}\\"
        session.feedVT(commands + "\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)

        var config = GuiConfig()
        config.scrollbackCompression = false
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
        let worker = TerminalRenderWorker()
        defer { worker.stop() }
        let wakes = TestCounter()
        let renderAttempts = TestCounter()
        worker.testRenderHook = { wakes.increment() }
        worker.update(
            session: session,
            layer: nil,
            fontSet: fonts,
            config: config,
            tokens: tokens,
            viewportPx: CGSize(width: 400, height: 200),
            scale: 2,
            isFocused: true,
            cursorBlinkOn: false,
            preedit: nil,
            backgroundImage: nil,
            isVisible: true,
            onNeedsMainRender: { renderAttempts.increment() }
        )
        session.onFrameDirty = { worker.requestFrame() }
        worker.requestFrame()
        XCTAssertTrue(wakes.wait(atLeast: 1))
        XCTAssertEqual(renderAttempts.count, 0, "held Kitty animation must not render or tick")

        session.feedVT("\u{1b}[?2026l")
        XCTAssertTrue(renderAttempts.wait(atLeast: 1), "release must render the Kitty animation")
        XCTAssertTrue(renderAttempts.wait(atLeast: 2), "released Kitty animation must schedule its next frame")

        let generationBeforeHold = session.kittyImage(id: 1)?.generation
        let holdWake = wakes.count + 1
        session.feedVT("\u{1b}[?2026h")
        XCTAssertTrue(session.isRenderHeld)
        XCTAssertTrue(wakes.wait(atLeast: holdWake))
        let heldCount = renderAttempts.count
        XCTAssertFalse(
            renderAttempts.wait(atLeast: heldCount + 1, timeout: 0.15),
            "Kitty animation frames must not advance during a hold"
        )
        XCTAssertEqual(session.kittyImage(id: 1)?.generation, generationBeforeHold)

        session.feedVT("\u{1b}[?2026l")
        XCTAssertTrue(
            renderAttempts.wait(atLeast: heldCount + 2),
            "releasing the hold must resume Kitty animation frames"
        )
    }
}

final class ResetLifecycleTests: XCTestCase {
    private func populateHostState(
        session: GhosttySession,
        reader: TerminalRenderFrameReader
    ) throws {
        session.feedVT("\u{1b}]0;OLD_TITLE\u{07}")
        session.feedVT("\u{1b}]7;file:///tmp/old\u{07}")
        session.feedVT("\u{1b}]133;A\u{07}$ ")
        let promptMeta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertTrue(promptMeta.promptRows.contains(0), "semantic prompt row must be tracked before RIS")
        session.feedVT("\u{1b}]7501;state=working:progress=42:app=swift:msg=SGVsbG8=\u{1b}\\")
        session.feedVT("\u{1b}[?2004h")
        session.feedVT("needle line\r\n" + numberedLines(count: 30, prefix: "row", width: 30))
        _ = session.updateSearch(needle: "needle")
        session.setSelection(startCol: 0, startRow: 0, endCol: 5, endRow: 0)
        session.feedVT("\u{1b}[?2026h")

        XCTAssertEqual(session.title, "OLD_TITLE")
        XCTAssertEqual(session.pwd, "/tmp/old")
        XCTAssertTrue(session.atPrompt)
        XCTAssertTrue(session.shellIntegrationEngaged)
        XCTAssertTrue(session.isRenderHeld)
        XCTAssertTrue(session.isBracketedPasteActive)
        XCTAssertNotNil(session.statusTracker.current)
        XCTAssertTrue(session.hasSelection)
        XCTAssertGreaterThan(session.scrollbackRowCount() ?? 0, 0)
    }

    func testRISClearsHostStateSearchPromptRowsAndResumesUse() throws {
        let session = makeTestSession(cols: 40, rows: 10)
        defer { session.close() }
        let reader = TerminalRenderFrameReader(session: session)
        var resetCount = 0
        var lastStatus: ProgramStatusInfo?
        var sawStatus = false
        session.onReset = { resetCount += 1 }
        session.onProgramStatusChanged = { status in
            lastStatus = status
            if status != nil { sawStatus = true }
        }

        try populateHostState(session: session, reader: reader)
        XCTAssertTrue(sawStatus)
        XCTAssertEqual(lastStatus?.state, .working)
        XCTAssertEqual(lastStatus?.progress, 42)
        XCTAssertEqual(lastStatus?.message, "Hello")
        let generationBeforeReset = session.selectionGeneration
        let rowsBeforeReset = session.rows

        session.feedVT("\u{1b}c")

        XCTAssertEqual(resetCount, 1, "RIS must notify reset once")
        XCTAssertEqual(session.title, "")
        XCTAssertEqual(session.pwd, "")
        XCTAssertFalse(session.atPrompt)
        XCTAssertFalse(session.commandRunning)
        XCTAssertFalse(session.shellIntegrationEngaged)
        XCTAssertFalse(session.isRenderHeld)
        XCTAssertFalse(session.isBracketedPasteActive)
        XCTAssertEqual(session.statusTracker.count, 0)
        XCTAssertNil(session.statusTracker.current)
        XCTAssertNil(lastStatus, "clearing program status must be reported")
        XCTAssertGreaterThan(session.selectionGeneration, generationBeforeReset)
        XCTAssertFalse(session.hasSelection)
        XCTAssertEqual(session.selectionViewportRange(), NSRange(location: 0, length: 0))
        XCTAssertEqual(session.scrollbackRowCount(), 0)
        XCTAssertEqual(session.totalRowCount(), Int(rowsBeforeReset))

        // Search state and its terminal handle were cleared; a new search
        // must be usable and not touch the old handle.
        XCTAssertEqual(session.searchNext().total, 0)
        XCTAssertNil(session.searchNext().selectedIndex)
        XCTAssertEqual(session.updateSearch(needle: "").total, 0)
        session.feedVT("needle after reset\r\n")
        let newSearch = session.updateSearch(needle: "needle")
        XCTAssertEqual(newSearch.total, 1)
        XCTAssertEqual(newSearch.selectedIndex, 0)

        // Cleared prompt row identities must not mark post-reset rows.
        _ = session.updateSearch(needle: "")
        session.feedVT("plain output\r\n")
        let meta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertFalse(meta.promptRows.contains(0), "prompt row identities must be cleared by RIS")
        XCTAssertTrue(meta.promptRows.isEmpty)

        // Terminal output and shell integration can continue normally.
        session.feedVT("\u{1b}]133;A\u{07}$ ")
        XCTAssertTrue(session.shellIntegrationEngaged)
        XCTAssertTrue(session.atPrompt)
        let promptMeta = try XCTUnwrap(reader.readFrame { _, _ in })
        XCTAssertFalse(promptMeta.promptRows.isEmpty, "new prompts must be tracked after reset")
    }

    func testResetTerminalClearsStateOnceWithoutDoubleFreeAndIsRepeatable() throws {
        let session = makeTestSession(cols: 40, rows: 10)
        defer { session.close() }
        let reader = TerminalRenderFrameReader(session: session)
        var resetCount = 0
        var lastStatus: ProgramStatusInfo?
        session.onReset = { resetCount += 1 }
        session.onProgramStatusChanged = { lastStatus = $0 }

        try populateHostState(session: session, reader: reader)
        let generationBefore = session.selectionGeneration
        session.resetTerminal()

        XCTAssertEqual(resetCount, 1, "ghostty_terminal_reset must not double-notify RIS")
        XCTAssertEqual(session.title, "")
        XCTAssertEqual(session.pwd, "")
        XCTAssertFalse(session.atPrompt)
        XCTAssertFalse(session.shellIntegrationEngaged)
        XCTAssertFalse(session.isRenderHeld)
        XCTAssertEqual(session.statusTracker.count, 0)
        XCTAssertNil(lastStatus)
        XCTAssertGreaterThan(session.selectionGeneration, generationBefore)
        XCTAssertFalse(session.hasSelection)
        XCTAssertEqual(session.scrollbackRowCount(), 0)

        // Repeated host resets are safe and keep notifying exactly once each.
        let generationAfterFirst = session.selectionGeneration
        session.resetTerminal()
        XCTAssertEqual(resetCount, 2)
        XCTAssertGreaterThan(session.selectionGeneration, generationAfterFirst)
        XCTAssertEqual(session.statusTracker.count, 0)

        // Search and prompt state still work after repeated resets.
        let search = session.updateSearch(needle: "x")
        XCTAssertEqual(search.total, 0)
        session.feedVT("x marks the spot\r\n")
        XCTAssertEqual(session.updateSearch(needle: "x").total, 1)
        XCTAssertEqual(session.updateSearch(needle: "").total, 0)
    }

    func testSoftResetKeepsHostStateAndDoesNotNotifyReset() {
        let session = makeTestSession(cols: 40, rows: 8)
        defer { session.close() }
        var resetCount = 0
        session.onReset = { resetCount += 1 }
        session.feedVT("\u{1b}]0;KEEP_TITLE\u{07}")
        session.feedVT("\u{1b}]7;file:///tmp/keep\u{07}")
        session.feedVT("screen content\r\n")
        session.feedVT("\u{1b}[!p")

        XCTAssertEqual(resetCount, 0)
        XCTAssertEqual(session.title, "KEEP_TITLE")
        XCTAssertEqual(session.pwd, "/tmp/keep")
        XCTAssertTrue(frameText(session).contains("screen content"))
    }

    @MainActor
    func testPaneModelClearsSearchStatusAndTitleOnRIS() {
        let theme = TerminalTheme.createDesign(light: false)
        var config = GuiConfig()
        config.shellIntegration = "off"
        config.scrollbackCompression = false
        let pane = TerminalPaneModel(
            config: config,
            theme: theme,
            command: "/bin/cat",
            workingDirectory: "/tmp"
        )
        defer { pane.close() }
        pane.searchActive = true
        pane.searchQuery = "needle"
        pane.searchTotalMatches = 3
        pane.searchSelectedIndex = 1
        pane.programStatus = ProgramStatusInfo(state: .blocked, kind: .permission, message: "Approve")
        pane.title = "CUSTOM"
        let revisionBefore = pane.frameRevision
        let generationBefore = pane.session.selectionGeneration

        pane.session.feedVT("\u{1b}]0;TITLE\u{07}\u{1b}c")

        XCTAssertFalse(pane.searchActive)
        XCTAssertEqual(pane.searchQuery, "")
        XCTAssertEqual(pane.searchTotalMatches, 0)
        XCTAssertNil(pane.searchSelectedIndex)
        XCTAssertNil(pane.programStatus)
        XCTAssertEqual(pane.title, TerminalPaneModel.shortPath("/tmp"))
        XCTAssertGreaterThan(pane.frameRevision, revisionBefore)
        XCTAssertGreaterThan(pane.session.selectionGeneration, generationBefore)
        XCTAssertFalse(pane.session.isRenderHeld)
    }
}

final class ScrollbackLimitTests: XCTestCase {
    func testScrollbackLineLimitBoundsHistoryImmediatelyPrunesAndCanBeRemoved() throws {
        let theme = TerminalTheme.createDesign(light: false)
        let limitedConfig = makeConfig("""
        scrollback-limit = unlimited
        scrollback-limit-lines = 2000
        scrollback-compression = false
        """)
        let limited = makeTestSession(cols: 80, rows: 10, config: limitedConfig)
        defer { limited.close() }
        let unlimited = makeTestSession(
            cols: 80,
            rows: 10,
            config: makeConfig("""
            scrollback-limit = unlimited
            scrollback-limit-lines = unlimited
            scrollback-compression = false
            """)
        )
        defer { unlimited.close() }

        XCTAssertEqual(limited.reportedScrollbackMaxLines(), 2000)
        XCTAssertNil(limited.reportedScrollbackMaxBytes(), "unlimited bytes must report no limit")
        XCTAssertNil(unlimited.reportedScrollbackMaxLines())
        XCTAssertNil(unlimited.reportedScrollbackMaxBytes())

        let chunk = numberedLines(count: 500, prefix: "row", width: 80)
        for _ in 0..<20 {
            limited.feedVT(chunk)
            unlimited.feedVT(chunk)
        }

        let limitedRows = try XCTUnwrap(limited.scrollbackRowCount())
        let unlimitedRows = try XCTUnwrap(unlimited.scrollbackRowCount())
        XCTAssertEqual(limited.totalRowCount(), limitedRows + Int(limited.rows))
        XCTAssertGreaterThan(limitedRows, 0)
        XCTAssertGreaterThan(unlimitedRows, 5000, "unlimited history keeps the written rows")
        XCTAssertLessThan(limitedRows, unlimitedRows / 2, "line limit must prune history")
        XCTAssertLessThanOrEqual(limitedRows, 2000 + 1024, "line limit is page-granular but still bounds history")
        let limitedMemory = try XCTUnwrap(limited.memoryUsage())
        let unlimitedMemory = try XCTUnwrap(unlimited.memoryUsage())
        XCTAssertLessThan(limitedMemory.primaryPages, unlimitedMemory.primaryPages)

        // Lowering the limit prunes eligible pages immediately.
        var loweredConfig = limitedConfig
        loweredConfig.applyText("scrollback-limit-lines = 500\n")
        limited.applyConfig(loweredConfig, theme: theme)
        XCTAssertEqual(limited.reportedScrollbackMaxLines(), 500)
        let loweredRows = try XCTUnwrap(limited.scrollbackRowCount())
        XCTAssertLessThan(loweredRows, limitedRows, "lowering the line limit must prune old history immediately")
        XCTAssertGreaterThan(loweredRows, 0)
        XCTAssertLessThanOrEqual(loweredRows, 500 + 1024)
        let loweredMemory = try XCTUnwrap(limited.memoryUsage())
        XCTAssertLessThanOrEqual(loweredMemory.primaryPages, limitedMemory.primaryPages)

        // Removing the line limit lets new history grow again.
        var unlimitedLinesConfig = loweredConfig
        unlimitedLinesConfig.applyText("scrollback-limit-lines = unlimited\n")
        limited.applyConfig(unlimitedLinesConfig, theme: theme)
        XCTAssertNil(limited.reportedScrollbackMaxLines())
        limited.feedVT(numberedLines(count: 5000, prefix: "more", width: 80))
        let regrownRows = try XCTUnwrap(limited.scrollbackRowCount())
        XCTAssertGreaterThan(regrownRows, loweredRows + 4000)
    }

    func testScrollbackByteAndLineLimitsCoexist() throws {
        let theme = TerminalTheme.createDesign(light: false)
        let payload = numberedLines(count: 3000, prefix: "byte", width: 120)
        let linesOnly = makeTestSession(
            cols: 40,
            rows: 10,
            config: makeConfig("""
            scrollback-limit = unlimited
            scrollback-limit-lines = 5000
            scrollback-compression = false
            """)
        )
        defer { linesOnly.close() }
        let both = makeTestSession(
            cols: 40,
            rows: 10,
            config: makeConfig("""
            scrollback-limit = 20000
            scrollback-limit-lines = 5000
            scrollback-compression = false
            """)
        )
        defer { both.close() }

        XCTAssertNil(linesOnly.reportedScrollbackMaxBytes())
        XCTAssertEqual(linesOnly.reportedScrollbackMaxLines(), 5000)
        XCTAssertEqual(both.reportedScrollbackMaxBytes(), 20000)
        XCTAssertEqual(both.reportedScrollbackMaxLines(), 5000)

        linesOnly.feedVT(payload)
        both.feedVT(payload)
        let linesRows = try XCTUnwrap(linesOnly.scrollbackRowCount())
        let bothRows = try XCTUnwrap(both.scrollbackRowCount())
        XCTAssertGreaterThan(linesRows, bothRows, "the byte limit must prune before the higher line limit is reached")
        XCTAssertGreaterThan(bothRows, 0)
        let bothMemory = try XCTUnwrap(both.memoryUsage())
        let linesMemory = try XCTUnwrap(linesOnly.memoryUsage())
        XCTAssertLessThan(bothMemory.primaryPages, linesMemory.primaryPages)

        // The line limit can still tighten the same session further.
        let lowered = makeConfig("""
        scrollback-limit = 20000
        scrollback-limit-lines = 500
        scrollback-compression = false
        """)
        both.applyConfig(lowered, theme: theme)
        XCTAssertEqual(both.reportedScrollbackMaxBytes(), 20000)
        XCTAssertEqual(both.reportedScrollbackMaxLines(), 500)
        let loweredRows = try XCTUnwrap(both.scrollbackRowCount())
        XCTAssertLessThan(loweredRows, bothRows, "lowering the line limit prunes even when a byte limit is active")
        XCTAssertGreaterThan(loweredRows, 0)
    }
}

final class ScrollbackCompressionTests: XCTestCase {
    private func memorySnapshot(_ session: GhosttySession) throws -> GhosttyMemoryUsage {
        try XCTUnwrap(session.memoryUsage())
    }

    func testCompressionDisabledReturnsDisabledAndNeverSchedules() throws {
        var config = makeConfig("""
        scrollback-limit = unlimited
        scrollback-limit-lines = unlimited
        scrollback-compression = false
        """)
        let session = makeTestSession(cols: 40, rows: 10, config: config)
        defer { session.close() }
        XCTAssertFalse(session.isCompressionSchedulerStarted)
        XCTAssertFalse(session.hasScheduledCompressionWork)

        session.feedVT(numberedLines(count: 3000, prefix: "compress", width: 60))
        XCTAssertFalse(session.isCompressionSchedulerStarted)
        XCTAssertFalse(session.hasScheduledCompressionWork)
        let before = try memorySnapshot(session)
        let rowsBefore = session.scrollbackRowCount()

        let outcome = try XCTUnwrap(session.compressScrollbackStep())
        XCTAssertEqual(outcome.result, .disabled)
        XCTAssertEqual(outcome.memory.primaryCompressedPages, 0)
        XCTAssertEqual(outcome.memory.primaryCompressedBytes, 0)
        let after = try memorySnapshot(session)
        XCTAssertEqual(after.primaryCompressedPages, 0)
        XCTAssertEqual(after.primaryCompressedBytes, 0)
        XCTAssertEqual(after.primaryResidentBytes, before.primaryResidentBytes)
        XCTAssertEqual(session.scrollbackRowCount(), rowsBefore)

        // Enabling the option starts scheduling; a later disable stops it
        // again without leaving queued work behind.
        session.compressionIdleDelay = 0.01
        session.compressionStepDelay = 0.001
        config.applyText("scrollback-compression = true\n")
        session.applyConfig(config, theme: .createDesign(light: false))
        XCTAssertTrue(session.isCompressionSchedulerStarted)
        XCTAssertTrue(
            waitUntil(timeout: 5.0) {
                (session.memoryUsage()?.primaryCompressedPages ?? 0) > 0
                    || session.isCompressionUnsupportedOnThisPlatform
            },
            "enabling compression must run the scheduler"
        )
        XCTAssertTrue(waitUntil(timeout: 2.0) { !session.hasScheduledCompressionWork })

        config.applyText("scrollback-compression = false\n")
        session.applyConfig(config, theme: .createDesign(light: false))
        XCTAssertFalse(session.isCompressionSchedulerStarted)
        XCTAssertFalse(session.hasScheduledCompressionWork)
        let disabledOutcome = try XCTUnwrap(session.compressScrollbackStep())
        XCTAssertEqual(disabledOutcome.result, .disabled)
    }

    func testCompressionIncrementalOutcomeMemoryAndLogicalContents() throws {
        let config = makeConfig("""
        scrollback-limit = unlimited
        scrollback-limit-lines = unlimited
        scrollback-compression = true
        """)
        let session = makeTestSession(cols: 40, rows: 10)
        // Keep the background scheduler out of the manual stepping test.
        session.compressionIdleDelay = 30.0
        session.applyConfig(config, theme: .createDesign(light: false))
        defer { session.close() }

        session.feedVT(numberedLines(count: 3000, prefix: "compress", width: 60))
        let rowsBefore = try XCTUnwrap(session.scrollbackRowCount())
        XCTAssertGreaterThan(rowsBefore, 1000)

        session.scrollToTop()
        let topBefore = session.copyScreen(trimTrailingSpaces: false) ?? ""
        let searchBefore = session.updateSearch(needle: "compress 00000")
        XCTAssertGreaterThan(searchBefore.total, 0, "the marker line should exist in scrollback")
        _ = session.updateSearch(needle: "")
        session.scrollToBottom()

        let before = try memorySnapshot(session)
        var outcomes: [ScrollbackCompressionOutcome.Result] = []
        var finalOutcome: ScrollbackCompressionOutcome?
        for _ in 0..<10_000 {
            let outcome = try XCTUnwrap(session.compressScrollbackStep())
            outcomes.append(outcome.result)
            finalOutcome = outcome
            if outcome.result == .complete || outcome.result == .unsupported { break }
            if outcome.result == .disabled || outcome.result == .invalid {
                XCTFail("unexpected compression outcome \(outcome.result)")
                break
            }
        }
        let after = try XCTUnwrap(finalOutcome?.memory)

        if before.compressionSupported {
            XCTAssertEqual(finalOutcome?.result, .complete, "incremental stepping must finish with complete")
            XCTAssertGreaterThan(outcomes.filter { $0 == .pending }.count, 0, "incremental mode must report pending steps")
            XCTAssertGreaterThan(after.primaryCompressedPages, 0)
            XCTAssertGreaterThan(after.primaryCompressedBytes, 0)
            XCTAssertLessThan(after.primaryResidentBytes, before.primaryResidentBytes)
        } else {
            XCTAssertEqual(finalOutcome?.result, .unsupported)
            XCTAssertEqual(after.primaryCompressedPages, 0)
            XCTAssertEqual(after.primaryCompressedBytes, 0)
            XCTAssertEqual(after.primaryResidentBytes, before.primaryResidentBytes)
        }

        // Compression changes storage only; logical contents, scrollback row
        // count, selection/copy and search all see the same history.
        XCTAssertEqual(session.scrollbackRowCount(), rowsBefore)
        session.scrollToTop()
        XCTAssertEqual(session.copyScreen(trimTrailingSpaces: false) ?? "", topBefore)
        let searchAfter = session.updateSearch(needle: "compress 00000")
        XCTAssertEqual(searchAfter.total, searchBefore.total)
        XCTAssertEqual(searchAfter.selectedIndex, searchBefore.selectedIndex)
        _ = session.updateSearch(needle: "")
    }

    func testCompressionSchedulerRunsWhenIdleAndStopsOnClose() throws {
        let config = makeConfig("""
        scrollback-limit = unlimited
        scrollback-limit-lines = unlimited
        scrollback-compression = true
        """)
        let session = makeTestSession(cols: 40, rows: 10)
        session.compressionIdleDelay = 0.01
        session.compressionStepDelay = 0.001
        session.applyConfig(config, theme: .createDesign(light: false))
        defer { session.close() }
        XCTAssertTrue(session.isCompressionSchedulerStarted)

        session.feedVT(numberedLines(count: 3000, prefix: "compress", width: 60))
        let supported = try XCTUnwrap(session.memoryUsage()).compressionSupported
        if supported {
            XCTAssertTrue(
                waitUntil(timeout: 5.0) {
                    (session.memoryUsage()?.primaryCompressedPages ?? 0) > 0
                },
                "idle scheduler must compress scrollback pages"
            )
            XCTAssertTrue(waitUntil(timeout: 2.0) { !session.hasScheduledCompressionWork })
            XCTAssertFalse(session.isCompressionUnsupportedOnThisPlatform)
        } else {
            XCTAssertTrue(
                waitUntil(timeout: 5.0) { session.isCompressionUnsupportedOnThisPlatform },
                "unsupported platforms must stop the scheduler"
            )
            XCTAssertFalse(session.isCompressionSchedulerStarted)
            XCTAssertFalse(session.hasScheduledCompressionWork)
            let outcome = try XCTUnwrap(session.compressScrollbackStep())
            XCTAssertEqual(outcome.result, .unsupported)
            XCTAssertEqual(outcome.memory.primaryCompressedPages, 0)
        }

        session.close()
        XCTAssertFalse(session.isCompressionSchedulerStarted)
        XCTAssertFalse(session.hasScheduledCompressionWork)
    }

    func testClosingSessionInvalidatesQueuedCompressionTick() throws {
        var config = makeConfig("""
        scrollback-limit = unlimited
        scrollback-limit-lines = unlimited
        scrollback-compression = false
        """)
        let session = makeTestSession(cols: 40, rows: 10, config: config)
        session.feedVT(numberedLines(count: 3000, prefix: "compress", width: 60))
        session.compressionIdleDelay = 0.1
        session.compressionStepDelay = 0.001
        config.applyText("scrollback-compression = true\n")
        session.applyConfig(config, theme: .createDesign(light: false))
        XCTAssertTrue(session.isCompressionSchedulerStarted)
        XCTAssertTrue(session.hasScheduledCompressionWork)
        let before = try memorySnapshot(session)

        session.close()
        XCTAssertFalse(session.isCompressionSchedulerStarted)
        XCTAssertFalse(session.hasScheduledCompressionWork)
        Thread.sleep(forTimeInterval: 0.25)
        let after = try memorySnapshot(session)
        XCTAssertEqual(after.primaryCompressedPages, 0, "a tick queued before close must not run")
        XCTAssertEqual(after.primaryCompressedBytes, 0)
        XCTAssertEqual(after.primaryResidentBytes, before.primaryResidentBytes)
    }
}
