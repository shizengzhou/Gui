import AppKit
import CoreGraphics
import Foundation
import GuiCoreFFI
import Metal
import QuartzCore
import XCTest
@testable import Gui

// MARK: - mouse-scroll-multiplier

final class MouseScrollMultiplierTests: XCTestCase {
    func testDefaultsMatchGhostty() {
        let defaults = MouseScrollMultiplier()
        XCTAssertEqual(defaults.precision, 1.0, accuracy: 0.00001)
        XCTAssertEqual(defaults.discrete, 3.0, accuracy: 0.00001)
        XCTAssertEqual(GuiConfig().mouseScrollMultiplier, defaults)
    }

    func testParsingMatchesGhosttyVectors() throws {
        func parse(_ raw: String) throws -> MouseScrollMultiplier {
            switch MouseScrollMultiplier.parse(raw) {
            case .success(let value): return value
            case .failure(let error): throw error
            }
        }

        // Bare number applies to both classes (Config.zig MouseScrollMultiplier.parse).
        let bare = try parse("3")
        XCTAssertEqual(bare.precision, 3, accuracy: 0.00001)
        XCTAssertEqual(bare.discrete, 3, accuracy: 0.00001)

        var value = try parse("precision:1")
        XCTAssertEqual(value.precision, 1, accuracy: 0.00001)
        XCTAssertEqual(value.discrete, 3, accuracy: 0.00001)

        value = try parse("discrete:5")
        XCTAssertEqual(value.precision, 1, accuracy: 0.00001)
        XCTAssertEqual(value.discrete, 5, accuracy: 0.00001)

        value = try parse("precision:3,discrete:7")
        XCTAssertEqual(value.precision, 3, accuracy: 0.00001)
        XCTAssertEqual(value.discrete, 7, accuracy: 0.00001)

        value = try parse("discrete:8,precision:6")
        XCTAssertEqual(value.precision, 6, accuracy: 0.00001)
        XCTAssertEqual(value.discrete, 8, accuracy: 0.00001)

        // Ghostty clamps to [0.01, 10000].
        value = try parse("0")
        XCTAssertEqual(value.precision, 0.01, accuracy: 0.00001)
        XCTAssertEqual(value.discrete, 0.01, accuracy: 0.00001)
        value = try parse("precision:-5,discrete:20000")
        XCTAssertEqual(value.precision, 0.01, accuracy: 0.00001)
        XCTAssertEqual(value.discrete, 10_000, accuracy: 0.00001)
        value = try parse("discrete:10000")
        XCTAssertEqual(value.discrete, 10_000, accuracy: 0.00001)

        // Empty value restores defaults.
        value = try parse("")
        XCTAssertEqual(value, MouseScrollMultiplier())

        // Invalid vectors from the Ghostty parser tests plus malformed bare numbers.
        for invalid in [
            "foo:1", "precision:bar", "precision:1,discrete:3,foo:5",
            "precision:1,,discrete:3", ",precision:1,discrete:3",
            "3abc", "nan", "inf", "precision:1,", "precision:",
        ] {
            if case .success = MouseScrollMultiplier.parse(invalid) {
                XCTFail("expected invalid multiplier for \(invalid)")
            }
        }
    }

    func testConfigIntegrationAndDiagnostics() {
        var config = GuiConfig()
        config.applyText("mouse-scroll-multiplier = precision:0.5,discrete:2")
        XCTAssertEqual(config.mouseScrollMultiplier.precision, 0.5, accuracy: 0.00001)
        XCTAssertEqual(config.mouseScrollMultiplier.discrete, 2, accuracy: 0.00001)

        config.applyText("mouse-scroll-multiplier = 4")
        XCTAssertEqual(config.mouseScrollMultiplier.precision, 4, accuracy: 0.00001)
        XCTAssertEqual(config.mouseScrollMultiplier.discrete, 4, accuracy: 0.00001)

        config.applyText("mouse-scroll-multiplier =")
        XCTAssertEqual(config.mouseScrollMultiplier, MouseScrollMultiplier())

        let result = GuiConfig.parseWithDiagnostics(text: "mouse-scroll-multiplier = foo:1\n")
        XCTAssertFalse(result.diagnostics.isEmpty)
        XCTAssertEqual(result.config.mouseScrollMultiplier, MouseScrollMultiplier())
    }
}

// MARK: - Geometry

final class TerminalScrollGeometryTests: XCTestCase {
    func testDocumentHeightAndClipOriginMatchGhosttyFormula() {
        let sb = TerminalScrollbarState(total: 100, offset: 0, len: 24)
        let cellHeight: CGFloat = 18
        let contentHeight: CGFloat = 480 // 24 rows (432) + 48 padding remainder
        let docHeight = TerminalScrollGeometry.documentHeight(
            contentHeight: contentHeight,
            cellHeight: cellHeight,
            scrollbar: sb
        )
        // Ghostty SurfaceScrollView.documentHeight:
        // total * cellHeight + (contentHeight - len * cellHeight).
        XCTAssertEqual(docHeight, CGFloat(100) * cellHeight + (contentHeight - 24 * cellHeight), accuracy: 0.0001)
        XCTAssertEqual(docHeight, 1848, accuracy: 0.0001)

        // Flipped document: top offset is originY = offset * cellHeight.
        XCTAssertEqual(
            TerminalScrollGeometry.clipOriginY(offset: 0, cellHeight: cellHeight, documentHeight: docHeight, contentHeight: contentHeight),
            0,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            TerminalScrollGeometry.clipOriginY(offset: 10, cellHeight: cellHeight, documentHeight: docHeight, contentHeight: contentHeight),
            180,
            accuracy: 0.0001
        )
        let maxOffset = sb.total - sb.len
        let bottom = TerminalScrollGeometry.clipOriginY(
            offset: maxOffset,
            cellHeight: cellHeight,
            documentHeight: docHeight,
            contentHeight: contentHeight
        )
        XCTAssertEqual(bottom, (docHeight - contentHeight), accuracy: 0.0001)
        XCTAssertEqual(bottom, CGFloat(maxOffset) * cellHeight, accuracy: 0.0001)
        // Out-of-range offsets clamp to the document's scrollable range.
        XCTAssertEqual(
            TerminalScrollGeometry.clipOriginY(offset: 9_999, cellHeight: cellHeight, documentHeight: docHeight, contentHeight: contentHeight),
            bottom,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            TerminalScrollGeometry.clipOriginY(offset: -5, cellHeight: cellHeight, documentHeight: docHeight, contentHeight: contentHeight),
            0,
            accuracy: 0.0001
        )
    }

    func testNoScrollbackAndAlternateScreenUseContentHeight() {
        let contentHeight: CGFloat = 600
        for total in [0, 24, 10] {
            let sb = TerminalScrollbarState(total: total, offset: 0, len: 24)
            XCTAssertEqual(
                TerminalScrollGeometry.documentHeight(contentHeight: contentHeight, cellHeight: 20, scrollbar: sb),
                contentHeight
            )
        }
        XCTAssertEqual(
            TerminalScrollGeometry.documentHeight(contentHeight: contentHeight, cellHeight: 20, scrollbar: nil),
            contentHeight
        )
    }

    func testResizeAndFontChangesScaleDocumentHeightAndClipOrigin() {
        let sb = TerminalScrollbarState(total: 60, offset: 5, len: 6)
        // Resize: content height grows by 20 points of padding.
        let resized = TerminalScrollGeometry.documentHeight(contentHeight: 80, cellHeight: 10, scrollbar: sb)
        XCTAssertEqual(resized, 60 * 10 + (80 - 6 * 10), accuracy: 0.0001)
        XCTAssertEqual(
            TerminalScrollGeometry.clipOriginY(offset: 5, cellHeight: 10, documentHeight: resized, contentHeight: 80),
            50,
            accuracy: 0.0001
        )
        // Font size change: cell height 10 -> 12 grows the grid and origin.
        let biggerCells = TerminalScrollGeometry.documentHeight(contentHeight: 80, cellHeight: 12, scrollbar: sb)
        XCTAssertEqual(biggerCells, 60 * 12 + (80 - 6 * 12), accuracy: 0.0001)
        XCTAssertEqual(
            TerminalScrollGeometry.clipOriginY(offset: 5, cellHeight: 12, documentHeight: biggerCells, contentHeight: 80),
            60,
            accuracy: 0.0001
        )
    }

    func testRowMappingRoundTripsTopMiddleBottom() {
        let sb = TerminalScrollbarState(total: 100, offset: 0, len: 24)
        let cellHeight: CGFloat = 18
        let contentHeight: CGFloat = 432
        let docHeight = TerminalScrollGeometry.documentHeight(contentHeight: contentHeight, cellHeight: cellHeight, scrollbar: sb)
        for offset in [0, 1, 10, 50, sb.total - sb.len] {
            let origin = TerminalScrollGeometry.clipOriginY(
                offset: offset, cellHeight: cellHeight, documentHeight: docHeight, contentHeight: contentHeight
            )
            let row = TerminalScrollGeometry.row(
                forClipOriginY: origin, cellHeight: cellHeight, documentHeight: docHeight, contentHeight: contentHeight
            )
            XCTAssertEqual(row, offset, "round trip for row \(offset)")
        }
        // Fractional positions truncate toward the row at the top edge.
        let row = TerminalScrollGeometry.row(
            forClipOriginY: 5.9 * cellHeight, cellHeight: cellHeight, documentHeight: docHeight, contentHeight: contentHeight
        )
        XCTAssertEqual(row, 5)
        // Past the bottom clamps to the maximum row offset.
        let clamped = TerminalScrollGeometry.row(
            forClipOriginY: 99_999, cellHeight: cellHeight, documentHeight: docHeight, contentHeight: contentHeight
        )
        XCTAssertEqual(clamped, sb.total - sb.len)
    }
}

// MARK: - Wheel accumulation

final class TerminalScrollWheelAccumulatorTests: XCTestCase {
    func testPrecisionAndDiscreteMatchGhosttySemantics() {
        // Precision: delta * 2 * precisionMultiplier / cellHeight, truncating
        // and retaining the remainder.
        var acc = TerminalScrollWheelAccumulator()
        let multiplier = MouseScrollMultiplier(precision: 1, discrete: 3)
        XCTAssertEqual(acc.rows(deltaY: 25, precise: true, cellHeight: 10, multiplier: multiplier), 5)
        XCTAssertEqual(acc.pendingY, 0, accuracy: 0.0001)

        acc.reset()
        XCTAssertEqual(acc.rows(deltaY: 2, precise: true, cellHeight: 10, multiplier: multiplier), 0)
        XCTAssertEqual(acc.rows(deltaY: 2, precise: true, cellHeight: 10, multiplier: multiplier), 0)
        XCTAssertEqual(acc.rows(deltaY: 2, precise: true, cellHeight: 10, multiplier: multiplier), 1)
        // Ghostty subtracts the fractional `amount * cell_size` from the
        // pending offset, so crossing a row boundary resets the accumulator
        // (unlike keeping only the sub-row remainder).
        XCTAssertEqual(acc.pendingY, 0, accuracy: 0.0001)

        // Discrete: macOS minimum magnitude 1 tick * discreteMultiplier rows.
        acc.reset()
        XCTAssertEqual(acc.rows(deltaY: 1, precise: false, cellHeight: 10, multiplier: multiplier), 3)
        XCTAssertEqual(acc.rows(deltaY: 0.1, precise: false, cellHeight: 10, multiplier: multiplier), 3)
        XCTAssertEqual(acc.rows(deltaY: -2, precise: false, cellHeight: 10, multiplier: multiplier), -6)

        // Fractional discrete multipliers accumulate until a full row.
        acc.reset()
        let slow = MouseScrollMultiplier(precision: 1, discrete: 0.25)
        XCTAssertEqual(acc.rows(deltaY: 1, precise: false, cellHeight: 10, multiplier: slow), 0)
        XCTAssertEqual(acc.rows(deltaY: 1, precise: false, cellHeight: 10, multiplier: slow), 0)
        XCTAssertEqual(acc.rows(deltaY: 1, precise: false, cellHeight: 10, multiplier: slow), 0)
        XCTAssertEqual(acc.rows(deltaY: 1, precise: false, cellHeight: 10, multiplier: slow), 1)
    }

    func testPrecisionAndDiscreteMultipliersAreIndependent() {
        var acc = TerminalScrollWheelAccumulator()
        let multiplier = MouseScrollMultiplier(precision: 2, discrete: 4)
        XCTAssertEqual(acc.rows(deltaY: 1, precise: false, cellHeight: 10, multiplier: multiplier), 4)
        acc.reset()
        XCTAssertEqual(acc.rows(deltaY: 25, precise: true, cellHeight: 10, multiplier: multiplier), 10)
    }
}

// MARK: - Native scrollbar container

@MainActor
private final class ScrollContainerHarness {
    let pane: TerminalPaneModel
    let surface: TerminalNSView
    let container: TerminalScrollContainerView
    var config: GuiConfig
    let tokens: ThemeTokens
    let cols: Int
    let rows: Int
    let cellHeight: CGFloat

    init(
        config baseConfig: GuiConfig = GuiConfig(),
        tokens customTokens: ThemeTokens? = nil,
        cols: Int = 20,
        rows: Int = 6,
        cellHeight: CGFloat = 10,
        width: CGFloat? = nil,
        height: CGFloat? = nil
    ) {
        var config = baseConfig
        config.command = "/bin/cat"
        let theme = customTokens?.terminal ?? TerminalTheme.createDesign(light: false)
        let resolvedTokens = customTokens ?? ThemeTokens(light: false, windowLight: false, terminal: theme)
        self.config = config
        self.tokens = resolvedTokens
        self.cols = cols
        self.rows = rows
        self.cellHeight = cellHeight

        let model = TerminalPaneModel(
            config: config,
            theme: theme,
            command: "/bin/cat",
            workingDirectory: "/tmp"
        )
        model.session.resize(
            cols: UInt16(cols),
            rows: UInt16(rows),
            cellWidthPx: UInt32(max(1, cellHeight * 0.8)),
            cellHeightPx: UInt32(max(1, cellHeight))
        )
        pane = model

        var snap = TerminalRenderSnapshot()
        snap.cellWidthPx = max(1, cellHeight * 0.8)
        snap.cellHeightPx = cellHeight
        snap.scale = 1
        snap.cols = cols
        snap.rows = rows
        let view = TerminalNSView(pane: model, config: config, tokens: resolvedTokens)
        view.testSnapshotOverride = snap
        surface = view

        let host = TerminalScrollContainerView(surfaceView: view, config: config, tokens: resolvedTokens)
        container = host
        let width = width ?? CGFloat(cols) * max(1, cellHeight * 0.8)
        let height = height ?? CGFloat(rows) * cellHeight
        container.frame = NSRect(x: 0, y: 0, width: width, height: height)
        container.layoutSubtreeIfNeeded()
        container.refreshFromSession(force: true)
    }

    func feedScrollback(lines: Int = 60) {
        let text = (0..<lines).map { "line\($0)" }.joined(separator: "\r\n") + "\r\n"
        pane.session.feedVT(text)
        pane.session.scrollToBottom()
        container.refreshFromSession(force: true)
    }

    func sync() {
        container.refreshFromSession(force: true)
    }

    func update(config newConfig: GuiConfig, tokens newTokens: ThemeTokens? = nil) {
        config = newConfig
        let resolved = newTokens ?? tokens
        container.updateState(pane: pane, config: newConfig, tokens: resolved, isFocused: false)
    }

    func close() {
        pane.close()
    }
}

@MainActor
final class TerminalScrollContainerTests: XCTestCase {
    func testDocumentHeightAndClipOriginSyncWithTerminalScrollActions() throws {
        let harness = ScrollContainerHarness()
        defer { harness.close() }
        harness.feedScrollback(lines: 60)
        let sb = try XCTUnwrap(harness.pane.session.scrollbarState())
        let total = Int(sb.total)
        let len = Int(sb.len)
        XCTAssertEqual(len, harness.rows)
        XCTAssertGreaterThan(total, len)

        let cell = harness.cellHeight
        let contentHeight = harness.container.bounds.height
        let expectedHeight = CGFloat(total) * cell + max(0, contentHeight - CGFloat(len) * cell)
        let maxOffset = total - len

        // Bottom is the initial state after feedScrollback.
        XCTAssertEqual(harness.container.currentDocumentHeight, expectedHeight, accuracy: 0.0001)
        XCTAssertEqual(harness.container.currentClipOriginY, CGFloat(maxOffset) * cell, accuracy: 0.0001)
        XCTAssertEqual(harness.surface.frame.origin.y, harness.container.currentClipOriginY, accuracy: 0.0001)
        XCTAssertEqual(harness.surface.frame.size, harness.container.scrollView.bounds.size)

        // Terminal core scroll actions update the native scrollbar position
        // without an extra layout pass.
        harness.pane.session.scrollToRow(0)
        XCTAssertEqual(harness.container.currentClipOriginY, 0, accuracy: 0.0001)
        XCTAssertEqual(harness.surface.frame.origin.y, 0, accuracy: 0.0001)

        harness.pane.session.scrollToRow(7)
        XCTAssertEqual(harness.container.currentClipOriginY, 7 * cell, accuracy: 0.0001)
        XCTAssertEqual(harness.surface.frame.origin.y, 7 * cell, accuracy: 0.0001)

        harness.pane.session.scrollToRow(9_999)
        XCTAssertEqual(harness.container.currentClipOriginY, CGFloat(maxOffset) * cell, accuracy: 0.0001)

        harness.pane.session.scrollToTop()
        XCTAssertEqual(harness.container.currentClipOriginY, 0, accuracy: 0.0001)
        harness.pane.session.scrollToBottom()
        XCTAssertEqual(harness.container.currentClipOriginY, CGFloat(maxOffset) * cell, accuracy: 0.0001)
    }

    func testNoScrollbackAndAlternateScreenHaveNoScrollableRange() throws {
        let harness = ScrollContainerHarness()
        defer { harness.close() }
        // Before any scrollback: document is exactly the viewport.
        XCTAssertEqual(harness.container.currentDocumentHeight, harness.container.bounds.height, accuracy: 0.0001)
        XCTAssertEqual(harness.container.currentClipOriginY, 0, accuracy: 0.0001)
        harness.pane.session.scrollToRow(9_999)
        XCTAssertEqual(harness.container.currentClipOriginY, 0, accuracy: 0.0001)
        harness.pane.session.scrollToTop()
        XCTAssertEqual(harness.container.currentClipOriginY, 0, accuracy: 0.0001)

        harness.feedScrollback(lines: 40)
        harness.pane.session.scrollToTop()
        harness.pane.session.scrollToRow(5)
        XCTAssertEqual(harness.container.currentClipOriginY, 5 * harness.cellHeight, accuracy: 0.0001)

        // Alternate screen has no scrollback: total == len.
        harness.pane.session.feedVT("\u{1b}[?1049h")
        let alt = try XCTUnwrap(harness.pane.session.scrollbarState())
        XCTAssertEqual(alt.total, alt.len)
        XCTAssertEqual(alt.offset, 0)
        XCTAssertEqual(harness.container.currentDocumentHeight, harness.container.bounds.height, accuracy: 0.0001)
        XCTAssertEqual(harness.container.currentClipOriginY, 0, accuracy: 0.0001)
        harness.pane.session.scrollToRow(9_999)
        harness.pane.session.scrollPage(up: true)
        harness.pane.session.scrollPageLines(-10)
        XCTAssertEqual(harness.container.currentClipOriginY, 0, accuracy: 0.0001)
    }

    func testWindowResizeAndFontSizeChangeUpdateDocumentGeometry() throws {
        let harness = ScrollContainerHarness(width: 200, height: 60)
        defer { harness.close() }
        harness.feedScrollback(lines: 40)
        harness.pane.session.scrollToRow(4)
        let sb = try XCTUnwrap(harness.pane.session.scrollbarState())
        let total = Int(sb.total)
        let len = Int(sb.len)
        let maxOffset = total - len

        // Window resize adds trailing padding to the document while keeping
        // the same max offset range.
        harness.container.frame = NSRect(x: 0, y: 0, width: 260, height: 80)
        harness.container.layoutSubtreeIfNeeded()
        let resizedHeight = CGFloat(total) * 10 + (80 - CGFloat(len) * 10)
        XCTAssertEqual(harness.container.currentDocumentHeight, resizedHeight, accuracy: 0.0001)
        XCTAssertEqual(harness.container.currentClipOriginY, 40, accuracy: 0.0001)
        XCTAssertEqual(harness.surface.frame.size, CGSize(width: 260, height: 80))

        harness.pane.session.scrollToRow(maxOffset)
        let bottomResized = harness.container.currentClipOriginY
        XCTAssertEqual(bottomResized, resizedHeight - 80, accuracy: 0.0001)
        XCTAssertEqual(bottomResized, CGFloat(maxOffset) * 10, accuracy: 0.0001)

        // Font size change: cell height 10 -> 12 recomputes document height
        // and the clip origin for the same row offset.
        harness.pane.session.scrollToRow(4)
        harness.pane.updateCellSizePoints(CGSize(width: 9, height: 12))
        harness.surface.onCellMetricsChanged?()
        let fontHeight = CGFloat(total) * 12 + (80 - CGFloat(len) * 12)
        XCTAssertEqual(harness.container.currentDocumentHeight, fontHeight, accuracy: 0.0001)
        XCTAssertEqual(harness.container.currentClipOriginY, 4 * 12, accuracy: 0.0001)
        harness.pane.session.scrollToRow(maxOffset)
        XCTAssertEqual(harness.container.currentClipOriginY, fontHeight - 80, accuracy: 0.0001)
        XCTAssertEqual(harness.container.currentClipOriginY, CGFloat(maxOffset) * 12, accuracy: 0.0001)
    }

    func testScrollbarConfigAppearanceAndReload() {
        var config = GuiConfig()
        config.scrollbar = .never
        let harness = ScrollContainerHarness(config: config)
        defer { harness.close() }
        harness.feedScrollback(lines: 40)

        XCTAssertFalse(harness.container.appliedHasVerticalScroller)
        XCTAssertFalse(harness.container.hasScrollerTrackingArea)
        // Even hidden, the document is scrollable for wheel/keyboard actions.
        harness.pane.session.scrollToTop()
        harness.pane.session.scrollViewport(deltaRows: 5)
        XCTAssertEqual(harness.container.currentClipOriginY, 5 * harness.cellHeight, accuracy: 0.0001)

        // Reloading to scrollbar=system shows the native scroller immediately.
        var system = config
        system.scrollbar = .system
        harness.update(config: system)
        XCTAssertTrue(harness.container.appliedHasVerticalScroller)

        // Reloading to never hides it again without rebuilding the terminal.
        harness.update(config: config)
        XCTAssertFalse(harness.container.appliedHasVerticalScroller)
        XCTAssertFalse(harness.container.hasScrollerTrackingArea)
        harness.pane.session.scrollToRow(3)
        XCTAssertEqual(harness.container.currentClipOriginY, 3 * harness.cellHeight, accuracy: 0.0001)
    }

    func testScrollerAppearanceFollowsTerminalBackgroundLightness() {
        let lightTheme = TerminalTheme.createDesign(light: true)
        let lightTokens = ThemeTokens(light: true, windowLight: true, terminal: lightTheme)
        let darkTheme = TerminalTheme.createDesign(light: false)
        let darkTokens = ThemeTokens(light: false, windowLight: false, terminal: darkTheme)

        let harness = ScrollContainerHarness(tokens: lightTokens)
        defer { harness.close() }
        XCTAssertEqual(harness.container.appliedAppearanceName, .aqua)
        harness.update(config: harness.config, tokens: darkTokens)
        XCTAssertEqual(harness.container.appliedAppearanceName, .darkAqua)
        harness.update(config: harness.config, tokens: lightTokens)
        XCTAssertEqual(harness.container.appliedAppearanceName, .aqua)
    }

    func testPreferredScrollerStyleChangeForcesOverlay() {
        let harness = ScrollContainerHarness()
        defer { harness.close() }
        harness.container.scrollView.scrollerStyle = .legacy
        XCTAssertEqual(harness.container.appliedScrollerStyle, .legacy)
        NotificationCenter.default.post(
            name: NSScroller.preferredScrollerStyleDidChangeNotification,
            object: nil
        )
        XCTAssertEqual(harness.container.appliedScrollerStyle, .overlay)
    }

    func testLiveScrollSendsRowsOnceAndDoesNotFightDrag() throws {
        let harness = ScrollContainerHarness()
        defer { harness.close() }
        harness.feedScrollback(lines: 60)
        let sb = try XCTUnwrap(harness.pane.session.scrollbarState())
        let cell = harness.cellHeight
        let maxOffset = Int(sb.total) - Int(sb.len)
        XCTAssertGreaterThan(maxOffset, 10)
        XCTAssertEqual(Int(sb.offset), maxOffset)

        NotificationCenter.default.post(
            name: NSScrollView.willStartLiveScrollNotification,
            object: harness.container.scrollView
        )
        XCTAssertTrue(harness.container.liveScrolling)

        // User drags the knob to row 4: clip moves first; the terminal is
        // still at the bottom until didLiveScroll.
        let clip = harness.container.scrollView.contentView
        clip.scroll(to: CGPoint(x: 0, y: 4 * cell))
        harness.container.scrollView.reflectScrolledClipView(clip)
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), maxOffset)
        XCTAssertEqual(harness.surface.frame.origin.y, 4 * cell, accuracy: 0.0001)

        let revisionBefore = harness.pane.frameRevision
        NotificationCenter.default.post(
            name: NSScrollView.didLiveScrollNotification,
            object: harness.container.scrollView
        )
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), 4)
        XCTAssertEqual(harness.container.lastSentScrollRow, 4)
        XCTAssertEqual(harness.container.currentClipOriginY, 4 * cell, accuracy: 0.0001)
        let revisionAfterFirst = harness.pane.frameRevision
        XCTAssertGreaterThan(revisionAfterFirst, revisionBefore)

        // Repeating didLiveScroll at the same row is deduplicated.
        NotificationCenter.default.post(
            name: NSScrollView.didLiveScrollNotification,
            object: harness.container.scrollView
        )
        XCTAssertEqual(harness.pane.frameRevision, revisionAfterFirst)

        // A programmatic scroll while dragging updates the terminal state and
        // document height but must not yank the clip out from under the drag.
        harness.pane.session.scrollToRow(2)
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), 2)
        XCTAssertEqual(harness.container.currentClipOriginY, 4 * cell, accuracy: 0.0001)

        // Dragging at the unchanged row does not resend and does not undo the
        // programmatic offset; ending the drag snaps to the terminal offset.
        NotificationCenter.default.post(
            name: NSScrollView.didEndLiveScrollNotification,
            object: harness.container.scrollView
        )
        XCTAssertFalse(harness.container.liveScrolling)
        XCTAssertEqual(harness.container.currentClipOriginY, 2 * cell, accuracy: 0.0001)
        XCTAssertEqual(harness.container.lastSentScrollRow, 2)
        XCTAssertEqual(harness.surface.frame.origin.y, 2 * cell, accuracy: 0.0001)
    }

    func testMissedDidEndLiveScrollRecoversAndSyncsAgain() throws {
        let harness = ScrollContainerHarness()
        defer { harness.close() }
        harness.feedScrollback(lines: 60)
        let sb = try XCTUnwrap(harness.pane.session.scrollbarState())
        let cell = harness.cellHeight
        let maxOffset = Int(sb.total) - Int(sb.len)
        XCTAssertGreaterThan(maxOffset, 10)

        // A live scroll starts and moves, but AppKit never delivers
        // didEndLiveScroll (for example an externally cancelled drag).
        NotificationCenter.default.post(
            name: NSScrollView.willStartLiveScrollNotification,
            object: harness.container.scrollView
        )
        let clip = harness.container.scrollView.contentView
        clip.scroll(to: CGPoint(x: 0, y: 6 * cell))
        harness.container.scrollView.reflectScrolledClipView(clip)
        NotificationCenter.default.post(
            name: NSScrollView.didLiveScrollNotification,
            object: harness.container.scrollView
        )
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), 6)
        XCTAssertTrue(harness.container.liveScrolling)

        // The idle safety net clears the stale live state and snaps the clip.
        RunLoop.main.run(until: Date().addingTimeInterval(0.45))
        XCTAssertFalse(harness.container.liveScrolling)
        XCTAssertEqual(harness.container.currentClipOriginY, 6 * cell, accuracy: 0.0001)

        // Programmatic scroll actions sync the native scrollbar again.
        harness.pane.session.scrollToRow(2)
        XCTAssertEqual(harness.container.currentClipOriginY, 2 * cell, accuracy: 0.0001)
    }

    func testTrackClickWithoutLiveNotificationsStillScrolls() throws {
        let harness = ScrollContainerHarness()
        defer { harness.close() }
        harness.feedScrollback(lines: 60)
        let sb = try XCTUnwrap(harness.pane.session.scrollbarState())
        let maxOffset = Int(sb.total) - Int(sb.len)
        let cell = harness.cellHeight
        let clip = harness.container.scrollView.contentView
        clip.scroll(to: CGPoint(x: 0, y: CGFloat(maxOffset - 5) * cell))
        harness.container.scrollView.reflectScrolledClipView(clip)
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), maxOffset - 5)
        XCTAssertEqual(harness.container.lastSentScrollRow, maxOffset - 5)
    }

    func testScrollWheelThroughScrollViewScrollsOnceAndUpdatesScrollbar() throws {
        let harness = ScrollContainerHarness()
        defer { harness.close() }
        harness.feedScrollback(lines: 60)
        let sb = try XCTUnwrap(harness.pane.session.scrollbarState())
        let cell = harness.cellHeight
        let maxOffset = Int(sb.total) - Int(sb.len)
        XCTAssertEqual(Int(sb.offset), maxOffset)

        // One discrete line tick with the default multiplier (3) scrolls 3
        // rows up (viewport delta is negative for wheel up). If both the
        // NSScrollView and the surface handled the event this would be 6.
        let lineEvent = try XCTUnwrap(scrollEvent(wheel1: 1, units: .line))
        harness.container.scrollView.scrollWheel(with: lineEvent)
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), maxOffset - 3)
        XCTAssertEqual(harness.container.currentClipOriginY, CGFloat(maxOffset - 3) * cell, accuracy: 0.0001)

        // Precision event: 25 points * 2 / cellHeight 10 = 5 rows.
        let preciseEvent = try XCTUnwrap(scrollEvent(wheel1: 25, units: .pixel))
        XCTAssertTrue(preciseEvent.hasPreciseScrollingDeltas)
        harness.container.scrollView.scrollWheel(with: preciseEvent)
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), maxOffset - 8)
        XCTAssertEqual(harness.container.currentClipOriginY, CGFloat(maxOffset - 8) * cell, accuracy: 0.0001)
    }

    func testScrollWheelMultiplierPrecisionAndDiscrete() throws {
        var config = GuiConfig()
        config.mouseScrollMultiplier = MouseScrollMultiplier(precision: 2, discrete: 4)
        let harness = ScrollContainerHarness(config: config)
        defer { harness.close() }
        harness.feedScrollback(lines: 80)
        let sb = try XCTUnwrap(harness.pane.session.scrollbarState())
        let maxOffset = Int(sb.total) - Int(sb.len)
        let cell = harness.cellHeight

        // Discrete 1 tick * 4 = 4 rows.
        let lineEvent = try XCTUnwrap(scrollEvent(wheel1: 1, units: .line))
        harness.container.scrollView.scrollWheel(with: lineEvent)
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), maxOffset - 4)

        // Precise 25 * 2 * 2 / 10 = 10 rows.
        let preciseEvent = try XCTUnwrap(scrollEvent(wheel1: 25, units: .pixel))
        harness.container.scrollView.scrollWheel(with: preciseEvent)
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), maxOffset - 14)

        // Changing the multiplier at runtime takes effect on the next wheel event.
        config.mouseScrollMultiplier = MouseScrollMultiplier(precision: 1, discrete: 1)
        harness.update(config: config)
        harness.surface.scrollWheelAccumulatorReset()
        let oneLine = try XCTUnwrap(scrollEvent(wheel1: 1, units: .line))
        harness.container.scrollView.scrollWheel(with: oneLine)
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), maxOffset - 15)
        XCTAssertEqual(harness.container.currentClipOriginY, CGFloat(maxOffset - 15) * cell, accuracy: 0.0001)
    }

    func testScrollWheelWorksWhenScrollbarNever() throws {
        var config = GuiConfig()
        config.scrollbar = .never
        let harness = ScrollContainerHarness(config: config)
        defer { harness.close() }
        harness.feedScrollback(lines: 60)
        let sb = try XCTUnwrap(harness.pane.session.scrollbarState())
        let maxOffset = Int(sb.total) - Int(sb.len)
        XCTAssertFalse(harness.container.appliedHasVerticalScroller)

        let lineEvent = try XCTUnwrap(scrollEvent(wheel1: 1, units: .line))
        harness.container.scrollView.scrollWheel(with: lineEvent)
        XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), maxOffset - 3)
        XCTAssertEqual(harness.container.currentClipOriginY, CGFloat(maxOffset - 3) * harness.cellHeight, accuracy: 0.0001)
    }

    func testMouseReportingWheelSendsButton4AndDoesNotScrollViewport() throws {
        let harness = ScrollContainerHarness()
        defer { harness.close() }
        harness.feedScrollback(lines: 60)
        let before = try XCTUnwrap(harness.pane.session.scrollbarState())
        var output = Data()
        harness.pane.session.ptyWrite = { output.append($0) }
        harness.pane.session.feedVT("\u{1b}[?1000h\u{1b}[?1006h")
        XCTAssertTrue(harness.pane.session.isMouseTrackingActive)

        let lineEvent = try XCTUnwrap(scrollEvent(wheel1: 1, units: .line))
        harness.container.scrollView.scrollWheel(with: lineEvent)

        let after = try XCTUnwrap(harness.pane.session.scrollbarState())
        XCTAssertEqual(after.offset, before.offset, "mouse reporting must not move the viewport")
        let text = String(decoding: output, as: UTF8.self)
        // SGR 1006 button 4 (wheel up) press reports start with ESC [ < 64 ;
        // and the default discrete multiplier 3 emits one per row.
        let presses = text.components(separatedBy: "\u{1b}[<64;").count - 1
        XCTAssertEqual(presses, 3, "expected 3 wheel-up reports, got \(text.debugDescription)")

        // Wheel down uses button 5.
        output.removeAll()
        let down = try XCTUnwrap(scrollEvent(wheel1: -1, units: .line))
        harness.container.scrollView.scrollWheel(with: down)
        let downText = String(decoding: output, as: UTF8.self)
        let downPresses = downText.components(separatedBy: "\u{1b}[<65;").count - 1
        XCTAssertEqual(downPresses, 3, "expected 3 wheel-down reports, got \(downText.debugDescription)")
        XCTAssertEqual(try XCTUnwrap(harness.pane.session.scrollbarState()).offset, before.offset)
    }

    func testScrollToBottomOnOutputKeepsNativeScrollerSynced() throws {
        var config = GuiConfig()
        config.scrollToBottom = ScrollToBottomOption(keystroke: true, output: true)
        let harness = ScrollContainerHarness(config: config)
        defer { harness.close() }
        harness.feedScrollback(lines: 60)
        harness.pane.session.scrollToTop()
        XCTAssertEqual(harness.container.currentClipOriginY, 0, accuracy: 0.0001)

        harness.pane.session.feedVT("new output line\r\n")
        let sb = try XCTUnwrap(harness.pane.session.scrollbarState())
        XCTAssertTrue(sb.total > sb.len)
        XCTAssertEqual(Int(sb.offset), Int(sb.total) - Int(sb.len))
        let expectedHeight = CGFloat(sb.total) * harness.cellHeight
            + max(0, harness.container.bounds.height - CGFloat(sb.len) * harness.cellHeight)
        XCTAssertEqual(harness.container.currentDocumentHeight, expectedHeight, accuracy: 0.0001)
        XCTAssertEqual(
            harness.container.currentClipOriginY,
            harness.container.currentDocumentHeight - harness.container.bounds.height,
            accuracy: 0.0001
        )
    }

    func testScrollbarStateSurvivesScrollbackCompression() throws {
        var config = GuiConfig()
        config.scrollbackLimitLines = 5000
        config.scrollbackCompression = true
        let harness = ScrollContainerHarness(config: config)
        defer { harness.close() }
        harness.pane.session.compressionIdleDelay = 30.0
        let lines = (0..<3000).map { "compressed line \($0) " + String(repeating: "x", count: 40) }
            .joined(separator: "\r\n") + "\r\n"
        harness.pane.session.feedVT(lines)
        harness.pane.session.scrollToRow(10)
        let before = try XCTUnwrap(harness.pane.session.scrollbarState())
        let beforeHeight = harness.container.currentDocumentHeight
        let beforeOrigin = harness.container.currentClipOriginY

        for _ in 0..<10_000 {
            let outcome = try XCTUnwrap(harness.pane.session.compressScrollbackStep())
            if outcome.result == .complete || outcome.result == .unsupported { break }
            if outcome.result == .disabled || outcome.result == .invalid {
                XCTFail("unexpected compression outcome \(outcome.result)")
                break
            }
        }
        let after = try XCTUnwrap(harness.pane.session.scrollbarState())
        XCTAssertEqual(Int(after.total), Int(before.total))
        XCTAssertEqual(Int(after.len), Int(before.len))
        XCTAssertEqual(Int(after.offset), Int(before.offset))
        XCTAssertEqual(harness.container.currentDocumentHeight, beforeHeight, accuracy: 0.0001)
        XCTAssertEqual(harness.container.currentClipOriginY, beforeOrigin, accuracy: 0.0001)
        // Compression changes storage only; the scrollbar state and document
        // geometry must stay identical (memory assertions live in
        // ScrollbackCompressionTests).
    }
}

@MainActor
private func scrollEvent(wheel1: Int32, units: CGScrollEventUnit, location: CGPoint? = nil) -> NSEvent? {
    guard let cg = CGEvent(
        scrollWheelEvent2Source: nil,
        units: units,
        wheelCount: 1,
        wheel1: wheel1,
        wheel2: 0,
        wheel3: 0
    ) else { return nil }
    if let location {
        cg.location = location
    } else {
        // CGEvent uses top-left screen coordinates; place the pointer over a
        // top-left view coordinate without relying on a visible window.
        let screenHeight = NSScreen.screens.first?.frame.height ?? 0
        cg.location = CGPoint(x: 30, y: max(0, screenHeight - 30))
    }
    return NSEvent(cgEvent: cg)
}

// MARK: - Scroll actions

@MainActor
final class TerminalScrollActionTests: XCTestCase {
    private func makeSession(cols: Int = 20, rows: Int = 4, scrollback: Int = 60) -> GhosttySession {
        let session = GhosttySession(cols: UInt16(cols), rows: UInt16(rows), theme: .createDesign(light: false))
        var config = GuiConfig()
        config.scrollbackLimitLines = 100_000
        session.applyConfig(config, theme: .createDesign(light: false))
        let text = (0..<scrollback).map { "line\($0)" }.joined(separator: "\r\n") + "\r\n"
        session.feedVT(text)
        return session
    }

    func testScrollToRowUsesAbsoluteRowOffsetAndClamps() throws {
        let session = makeSession(cols: 20, rows: 4)
        defer { session.close() }
        let sb = try XCTUnwrap(session.scrollbarState())
        let maxOffset = Int(sb.total) - Int(sb.len)
        XCTAssertGreaterThan(maxOffset, 10)

        session.scrollToRow(0)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 0)
        session.scrollToRow(1)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 1)
        session.scrollToRow(10)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 10)
        // Row space is offset from the top of scrollback (same as scrollbar
        // offset), not viewport row.
        session.scrollToRow(9_999)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), maxOffset)
        session.scrollToRow(0)
        session.scrollToRow(-4)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 0)
    }

    func testScrollPageUsesGridRowsAndClampsAtEdges() throws {
        let session = makeSession(cols: 20, rows: 4)
        defer { session.close() }
        let sb = try XCTUnwrap(session.scrollbarState())
        let maxOffset = Int(sb.total) - Int(sb.len)
        XCTAssertGreaterThan(maxOffset, 12)

        session.scrollToTop()
        session.scrollPage(up: true)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 0)
        session.scrollPage(up: false)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 4)
        session.scrollPage(up: false)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 8)
        session.scrollPage(up: true)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 4)

        // Partial page at the bottom clamps to total - len.
        let target = max(0, maxOffset - 2)
        session.scrollToRow(target)
        session.scrollPage(up: false)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), maxOffset)
        session.scrollPage(up: true)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), max(0, maxOffset - 4))
    }

    func testScrollPageFractionalTruncatesTowardZeroAndClamps() throws {
        let session = makeSession(cols: 20, rows: 4)
        defer { session.close() }
        let sb = try XCTUnwrap(session.scrollbarState())
        let maxOffset = Int(sb.total) - Int(sb.len)

        session.scrollToRow(10)
        session.scrollPageFractional(0.5)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 12)
        session.scrollPageFractional(-0.25)
        // -0.25 * 4 = -1 exactly
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 11)
        // 0.3 * 4 = 1.2 truncates toward zero to 1.
        session.scrollPageFractional(0.3)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 12)
        // -0.3 * 4 = -1.2 truncates toward zero to -1.
        session.scrollPageFractional(-0.3)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 11)
        // 1.5 pages: 6 rows.
        session.scrollPageFractional(1.5)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 17)
        // Huge values clamp without trapping.
        session.scrollPageFractional(1e12)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), maxOffset)
        session.scrollPageFractional(-1e12)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 0)
        // Non-finite input is ignored.
        session.scrollToRow(5)
        session.scrollPageFractional(.nan)
        session.scrollPageFractional(.infinity)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 5)
    }

    func testScrollPageLinesAndJumpToPromptBounds() throws {
        let session = makeSession(cols: 20, rows: 4)
        defer { session.close() }
        let sb = try XCTUnwrap(session.scrollbarState())
        let maxOffset = Int(sb.total) - Int(sb.len)

        session.scrollToRow(10)
        session.scrollPageLines(3)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 13)
        session.scrollPageLines(-5)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 8)
        session.scrollPageLines(0)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 8)
        session.scrollPageLines(100_000)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), maxOffset)
        session.scrollPageLines(-100_000)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 0)

        // No prompt markers: jump_to_prompt is a no-op.
        session.scrollToRow(7)
        session.jumpToPrompt(delta: -1)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 7)
        session.jumpToPrompt(delta: 1)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 7)
        session.jumpToPrompt(delta: 0)
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 7)
    }

    func testJumpToPromptMatchesLibghosttyVtVectors() throws {
        // Vectors from libghostty-vt src/terminal/c/terminal.zig
        // ("scroll_viewport delta_prompt" and continuation tests).
        let session = GhosttySession(cols: 80, rows: 2, theme: .createDesign(light: false))
        defer { session.close() }
        let transcript =
            "\u{1b}]133;P;k=i\u{07}p1\r\n" +
            "\u{1b}]133;B\u{07}cmd1\r\n" +
            "\u{1b}]133;C\u{07}out1\r\n" +
            "\u{1b}]133;P;k=i\u{07}p2\r\n" +
            "\u{1b}]133;B\u{07}cmd2\r\n" +
            "\u{1b}]133;C\u{07}out2\r\n" +
            "\u{1b}]133;P;k=i\u{07}p3\r\n" +
            "\u{1b}]133;B\u{07}cmd3\r\n" +
            "\u{1b}]133;C\u{07}out3\r\n" +
            "\u{1b}]133;P;k=i\u{07}p4"
        session.feedVT(transcript)

        func offset() throws -> Int {
            Int(try XCTUnwrap(session.scrollbarState()).offset)
        }
        session.jumpToPrompt(delta: -1)
        XCTAssertEqual(try offset(), 6)
        session.jumpToPrompt(delta: -1)
        XCTAssertEqual(try offset(), 3)
        session.jumpToPrompt(delta: 1)
        XCTAssertEqual(try offset(), 6)
        session.jumpToPrompt(delta: 0)
        XCTAssertEqual(try offset(), 6)
        session.jumpToPrompt(delta: 1000)
        XCTAssertEqual(try offset(), 8)
        session.jumpToPrompt(delta: -1000)
        XCTAssertEqual(try offset(), 0)

        let continuation = GhosttySession(cols: 80, rows: 2, theme: .createDesign(light: false))
        defer { continuation.close() }
        let continuedTranscript =
            "\u{1b}]133;P;k=i\u{07}p1\r\n" +
            "\u{1b}]133;P;k=c\u{07}p1-continued\r\n" +
            "\u{1b}]133;B\u{07}cmd1\r\n" +
            "\u{1b}]133;C\u{07}out1\r\n" +
            "\u{1b}]133;P;k=i\u{07}p2\r\n" +
            "\u{1b}]133;B\u{07}cmd2\r\n" +
            "\u{1b}]133;C\u{07}out2"
        continuation.feedVT(continuedTranscript)
        continuation.scrollToRow(0)
        continuation.jumpToPrompt(delta: 1)
        XCTAssertEqual(Int(try XCTUnwrap(continuation.scrollbarState()).offset), 4)
    }

    func testScrollToSelectionScrollsSelectedTopLeftIntoRowZero() throws {
        let session = makeSession(cols: 20, rows: 4, scrollback: 50)
        defer { session.close() }
        let sb = try XCTUnwrap(session.scrollbarState())
        let maxOffset = Int(sb.total) - Int(sb.len)

        session.scrollToRow(0)
        session.clearSelection()
        session.scrollToSelection()
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 0)

        session.setSelectionScreen(startCol: 0, startRow: 20, endCol: 5, endRow: 20)
        session.scrollToSelection()
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 20)
        XCTAssertTrue(try XCTUnwrap(session.copySelection(trimTrailingSpaces: false)).hasPrefix("line20"))

        session.setSelectionScreen(startCol: 0, startRow: 1, endCol: 2, endRow: 1)
        session.scrollToSelection()
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), 1)

        // Selection past the maximum row clamps to the bottom.
        session.setSelectionScreen(startCol: 0, startRow: 10_000, endCol: 2, endRow: 10_000)
        session.scrollToSelection()
        XCTAssertEqual(Int(try XCTUnwrap(session.scrollbarState()).offset), maxOffset)
    }

    func testAllPanesDispatchCoversScrollActions() throws {
        var config = GuiConfig()
        config.command = "/bin/cat"
        config.scrollbackLimitLines = 100_000
        let store = WorkspaceStore(config: config)
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        let tab = try XCTUnwrap(store.activeTab)
        let first = try XCTUnwrap(tableFirstPane(tab))
        store.splitPane(first.id, in: tab, direction: .right)
        let panes = Array(tab.panes.values)
        XCTAssertEqual(panes.count, 2)
        let transcript = (0..<50).map { "line\($0)" }.joined(separator: "\r\n") + "\r\n"
        for pane in panes {
            pane.session.feedVT(transcript)
            pane.session.scrollToBottom()
        }

        store.performActionOnAllPanes("scroll_to_row:7")
        for pane in panes {
            XCTAssertEqual(Int(try XCTUnwrap(pane.session.scrollbarState()).offset), 7)
        }
        store.performActionOnAllPanes("scroll_page_lines:2")
        for pane in panes {
            XCTAssertEqual(Int(try XCTUnwrap(pane.session.scrollbarState()).offset), 9)
        }
        store.performActionOnAllPanes("scroll_page_fractional:0.5")
        for pane in panes {
            let rows = Int(pane.session.rows)
            XCTAssertEqual(Int(try XCTUnwrap(pane.session.scrollbarState()).offset), 9 + rows / 2)
        }
        store.performActionOnAllPanes("scroll_to_top")
        for pane in panes {
            XCTAssertEqual(Int(try XCTUnwrap(pane.session.scrollbarState()).offset), 0)
        }
        store.performActionOnAllPanes("scroll_to_bottom")
        for pane in panes {
            let sb = try XCTUnwrap(pane.session.scrollbarState())
            XCTAssertEqual(Int(sb.offset), Int(sb.total) - Int(sb.len))
        }

        // scroll_to_selection resolves per pane and is performable only with a selection.
        for pane in panes {
            pane.session.scrollToTop()
            pane.session.setSelectionScreen(startCol: 0, startRow: 15, endCol: 2, endRow: 15)
        }
        XCTAssertTrue(store.canPerformAction("scroll_to_selection", pane: panes[0]))
        store.performActionOnAllPanes("scroll_to_selection")
        for pane in panes {
            XCTAssertEqual(Int(try XCTUnwrap(pane.session.scrollbarState()).offset), 15)
        }
        store.performAction("scroll_to_row:-5")
        XCTAssertEqual(Int(try XCTUnwrap(panes[0].session.scrollbarState()).offset), 15)

        // Negative scroll_to_row is rejected by the action path; direct all: too.
        store.performActionOnAllPanes("scroll_to_row:-5")
        for pane in panes {
            XCTAssertEqual(Int(try XCTUnwrap(pane.session.scrollbarState()).offset), 15)
        }
    }

    func testDefaultScrollKeybindsAndActionCatalog() {
        let config = GuiConfig()
        for (spec, expected) in [
            ("shift+home", "scroll_to_top"),
            ("shift+end", "scroll_to_bottom"),
            ("shift+page_up", "scroll_page_up"),
            ("shift+page_down", "scroll_page_down"),
            ("super+home", "scroll_to_top"),
            ("super+end", "scroll_to_bottom"),
            ("super+page_up", "scroll_page_up"),
            ("super+page_down", "scroll_page_down"),
            ("super+shift+arrow_up", "jump_to_prompt:-1"),
            ("super+shift+arrow_down", "jump_to_prompt:1"),
            ("super+j", "scroll_to_selection"),
        ] {
            XCTAssertEqual(config.keybinds.leaf(at: spec)?.actions.map(\.canonical), [expected], spec)
        }

        let ids = Set(ActionCatalog.all(strings: Strings(language: .en)).map(\.id))
        for id in [
            "scroll_to_top", "scroll_to_bottom", "scroll_to_selection",
            "scroll_page_up", "scroll_page_down", "scroll_page_fractional:0.5",
            "scroll_page_fractional:-0.5", "scroll_page_lines:1",
            "scroll_page_lines:-1", "scroll_to_row:0", "jump_to_prompt:-1",
            "jump_to_prompt:1",
        ] {
            XCTAssertTrue(ids.contains(id), "missing scroll action \(id)")
        }
    }
}

@MainActor
private func tableFirstPane(_ tab: TabModel) -> TerminalPaneModel? {
    tab.focusedPane ?? tab.panes.values.first
}

// MARK: - Renderer

final class TerminalScrollbarRendererTests: XCTestCase {
    @MainActor
    func testRendererSnapshotPublishesScrollbarAndDoesNotDrawOverlayThumb() throws {
        guard let device = MTLCreateSystemDefaultDevice(),
              let renderer = TerminalRenderer.make()
        else {
            throw XCTSkip("Metal is unavailable in this environment")
        }

        let theme = TerminalTheme.createDesign(light: false)
        let config = GuiConfig()
        let fonts = TerminalFontSet(config: config, fontSize: 13, scale: 2)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: theme)
        let viewport = CGSize(width: 640, height: 400)
        let metrics = renderer.prepare(
            config: config,
            fontSet: fonts,
            viewportPx: viewport,
            scale: 2,
            tokens: tokens
        )

        let session = GhosttySession(cols: UInt16(metrics.cols), rows: UInt16(metrics.rows), theme: theme)
        defer { session.close() }
        session.applyConfig(config, theme: theme)
        session.resize(
            cols: UInt16(metrics.cols),
            rows: UInt16(metrics.rows),
            cellWidthPx: metrics.cellWidthPx,
            cellHeightPx: metrics.cellHeightPx
        )
        // Short lines leave the right side of the viewport as plain background.
        let text = (0..<80).map { "row\($0)" }.joined(separator: "\r\n") + "\r\n"
        session.feedVT(text)
        session.scrollToRow(0)
        let scrollbar = try XCTUnwrap(session.scrollbarState())
        XCTAssertGreaterThan(scrollbar.total, scrollbar.len)
        XCTAssertEqual(scrollbar.offset, 0)

        let layer = CAMetalLayer()
        layer.device = device
        layer.pixelFormat = .bgra8Unorm
        layer.framebufferOnly = false
        layer.drawableSize = viewport
        layer.frame = CGRect(origin: .zero, size: viewport)
        let drawable1 = try XCTUnwrap(layer.nextDrawable())
        let drawable2 = try XCTUnwrap(layer.nextDrawable())

        let state = TerminalViewRenderState(isFocused: true, cursorBlinkOn: false, preedit: nil)
        let drawReader = TerminalRenderFrameReader(session: session)
        renderer.draw(
            drawable: drawable1,
            reader: drawReader,
            config: config,
            tokens: tokens,
            state: state,
            backgroundImage: nil
        )
        renderer.draw(
            drawable: drawable2,
            reader: drawReader,
            config: config,
            tokens: tokens,
            state: state,
            backgroundImage: nil
        )

        let snapshot = renderer.snapshot()
        XCTAssertEqual(snapshot.scrollbar.total, Int(scrollbar.total))
        XCTAssertEqual(snapshot.scrollbar.offset, 0)
        XCTAssertEqual(snapshot.scrollbar.len, Int(scrollbar.len))

        // The old Metal overlay scrollbar drew a 4pt-wide translucent thumb at
        // x = viewport - 8pt*scale, starting at y = 6pt*scale when scrolled up.
        // With the native scroller replacing it, that area is plain background.
        let width = drawable1.texture.width
        let height = drawable1.texture.height
        var bgra = [UInt8](repeating: 0, count: width * height * 4)
        drawable1.texture.getBytes(
            &bgra,
            bytesPerRow: width * 4,
            from: MTLRegionMake2D(0, 0, width, height),
            mipmapLevel: 0
        )
        func pixel(_ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int) {
            let index = (y * width + x) * 4
            return (Int(bgra[index + 2]), Int(bgra[index + 1]), Int(bgra[index]))
        }
        let background = pixel(width / 2, 4)
        let oldThumbArea = pixel(width - 12, 24)
        XCTAssertEqual(oldThumbArea.r, background.r, accuracy: 3, "old scrollbar thumb area must be background")
        XCTAssertEqual(oldThumbArea.g, background.g, accuracy: 3, "old scrollbar thumb area must be background")
        XCTAssertEqual(oldThumbArea.b, background.b, accuracy: 3, "old scrollbar thumb area must be background")
    }
}
