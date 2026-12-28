import AppKit
import Foundation
import GuiCoreFFI
import XCTest
@testable import Gui

private let selectionTestTheme = TerminalTheme.createDesign(light: false)

private func makeSelectionSession(
    cols: UInt16 = 40,
    rows: UInt16 = 10,
    config: GuiConfig? = nil
) -> GhosttySession {
    let session = GhosttySession(cols: cols, rows: rows, theme: selectionTestTheme)
    if let config {
        session.applyConfig(config, theme: selectionTestTheme)
    }
    return session
}

private func selectionTestConfig(_ text: String) -> GuiConfig {
    var config = GuiConfig()
    config.applyText(text)
    return config
}

private func testGeometry(
    columns: Int,
    rows: Int,
    cellWidth: CGFloat = 10,
    cellHeight: CGFloat = 20,
    paddingLeft: CGFloat = 0,
    paddingTop: CGFloat = 0,
    paddingBottom: CGFloat = 0,
    scale: CGFloat = 1
) -> TerminalSelectionGeometry {
    TerminalSelectionGeometry(
        columns: columns,
        rows: rows,
        cellWidthPx: cellWidth * scale,
        cellHeightPx: cellHeight * scale,
        paddingLeftPx: paddingLeft * scale,
        paddingTopPx: paddingTop * scale,
        screenHeightPx: (CGFloat(rows) * cellHeight + paddingTop + paddingBottom) * scale
    )
}

private func cellCenterPoint(
    col: Int,
    row: Int,
    cellWidth: CGFloat = 10,
    cellHeight: CGFloat = 20,
    paddingLeft: CGFloat = 0,
    paddingTop: CGFloat = 0,
    scale: CGFloat = 1
) -> CGPoint {
    CGPoint(
        x: (paddingLeft + CGFloat(col) * cellWidth + cellWidth * 0.5) * scale,
        y: (paddingTop + CGFloat(row) * cellHeight + cellHeight * 0.5) * scale
    )
}

private func cellPoint(
    col: Int,
    row: Int,
    fraction: CGFloat,
    cellWidth: CGFloat = 10,
    cellHeight: CGFloat = 20,
    paddingLeft: CGFloat = 0,
    paddingTop: CGFloat = 0,
    scale: CGFloat = 1
) -> CGPoint {
    CGPoint(
        x: (paddingLeft + CGFloat(col) * cellWidth + cellWidth * fraction) * scale,
        y: (paddingTop + CGFloat(row) * cellHeight + cellHeight * 0.5) * scale
    )
}

private func press(
    _ session: GhosttySession,
    _ point: CGPoint,
    timeNs: UInt64,
    geometry: TerminalSelectionGeometry,
    ctrlOrSuper: Bool = false
) -> SelectionGestureOutcome {
    session.selectionGesturePress(
        positionPx: point,
        timeNs: timeNs,
        ctrlOrSuper: ctrlOrSuper,
        geometry: geometry
    )
}

private func drag(
    _ session: GhosttySession,
    _ point: CGPoint,
    geometry: TerminalSelectionGeometry,
    rectangle: Bool = false
) -> SelectionGestureOutcome {
    session.selectionGestureDrag(
        positionPx: point,
        geometry: geometry,
        rectangle: rectangle
    )
}

private func selectionText(_ session: GhosttySession, trim: Bool = false) -> String? {
    session.copySelection(trimTrailingSpaces: trim)
}

// MARK: - Config & geometry

final class SelectionConfigAndGeometryTests: XCTestCase {
    func testCopyOnSelectEnumParsingDefaultsAndTargets() {
        // Ghostty's macOS default is `.primary`.
        XCTAssertEqual(GuiConfig().copyOnSelect, .primary)
        XCTAssertEqual(CopyOnSelect.parse("none"), CopyOnSelect.none)
        XCTAssertEqual(CopyOnSelect.parse("primary"), CopyOnSelect.primary)
        XCTAssertEqual(CopyOnSelect.parse("clipboard"), CopyOnSelect.clipboard)
        XCTAssertEqual(CopyOnSelect.parse("both"), CopyOnSelect.both)
        // Ghostty compatibility aliases: true -> primary on macOS, false -> none.
        XCTAssertEqual(CopyOnSelect.parse("true"), CopyOnSelect.primary)
        XCTAssertEqual(CopyOnSelect.parse("false"), CopyOnSelect.none)
        XCTAssertEqual(CopyOnSelect.parse("  BOTH  "), CopyOnSelect.both)
        XCTAssertNil(CopyOnSelect.parse("primary-clipboard"))

        XCTAssertEqual(SelectionClipboard.targets(for: .none), [])
        XCTAssertEqual(SelectionClipboard.targets(for: .primary), [.selection])
        XCTAssertEqual(SelectionClipboard.targets(for: .clipboard), [.standard])
        XCTAssertEqual(SelectionClipboard.targets(for: .both), [.standard, .selection])

        var config = GuiConfig()
        config.applyText("copy-on-select = both")
        XCTAssertEqual(config.copyOnSelect, .both)
        config.applyText("copy-on-select = true")
        XCTAssertEqual(config.copyOnSelect, .primary)
        config.applyText("copy-on-select = false")
        XCTAssertEqual(config.copyOnSelect, .none)
        config.applyText("copy-on-select = clipboard")
        XCTAssertEqual(config.copyOnSelect, .clipboard)

        // An invalid value keeps the previous setting and reports an error.
        let bad = GuiConfig.parseWithDiagnostics(text: "copy-on-select = maybe\n")
        XCTAssertEqual(bad.config.copyOnSelect, .primary)
        XCTAssertEqual(bad.diagnostics.count, 1)
        XCTAssertEqual(bad.diagnostics.first?.severity, .error)
        XCTAssertEqual(bad.diagnostics.first?.key, "copy-on-select")
    }

    func testClickRepeatIntervalNanoseconds() {
        XCTAssertEqual(
            GhosttySession.effectiveClickRepeatIntervalNanoseconds(configuredMilliseconds: 350),
            350_000_000
        )
        // Configured 0 uses the platform's double-click interval.
        XCTAssertEqual(
            GhosttySession.effectiveClickRepeatIntervalNanoseconds(
                configuredMilliseconds: 0,
                systemInterval: 0.25
            ),
            250_000_000
        )
        // Fallback is 500ms when the platform has no interval.
        XCTAssertEqual(
            GhosttySession.effectiveClickRepeatIntervalNanoseconds(
                configuredMilliseconds: 0,
                systemInterval: 0
            ),
            500_000_000
        )
    }

    func testSelectionGeometryMapsPixelsWithPaddingScaleAndClamping() {
        // Padding, cell size and a 2x backing scale all live in surface pixels.
        let geometry = testGeometry(
            columns: 10,
            rows: 5,
            cellWidth: 8,
            cellHeight: 16,
            paddingLeft: 5,
            paddingTop: 7,
            scale: 2
        )
        XCTAssertEqual(geometry.cellWidthPx, 16)
        XCTAssertEqual(geometry.cellHeightPx, 32)
        XCTAssertEqual(geometry.paddingLeftPx, 10)
        XCTAssertEqual(geometry.paddingTopPx, 14)
        XCTAssertEqual(geometry.screenHeightPx, 174)

        // Points map to the cell under the pointer with floor semantics.
        let origin = geometry.viewportCell(x: 10 + 3 * 16 + 1, y: 14 + 2 * 32 + 1)
        XCTAssertEqual(origin.col, 3)
        XCTAssertEqual(origin.row, 2)
        // Negative and pre-padding positions clamp to the first cell.
        let topLeft = geometry.viewportCell(x: -100, y: -100)
        XCTAssertEqual(topLeft.col, 0)
        XCTAssertEqual(topLeft.row, 0)
        // Beyond the grid clamps to the last column/row (Ghostty's grid convert).
        let bottomRight = geometry.viewportCell(x: 100_000, y: 100_000)
        XCTAssertEqual(bottomRight.col, 9)
        XCTAssertEqual(bottomRight.row, 4)
        // NaN is treated as the origin instead of trapping.
        let nan = geometry.viewportCell(x: .nan, y: .nan)
        XCTAssertEqual(nan.col, 0)
        XCTAssertEqual(nan.row, 0)
    }

    func testSamePointAtDifferentScaleSelectsSameCell() {
        let scale1 = testGeometry(columns: 20, rows: 4, paddingLeft: 3, paddingTop: 2, scale: 1)
        let scale2 = testGeometry(columns: 20, rows: 4, paddingLeft: 3, paddingTop: 2, scale: 2)
        let logical = cellPoint(col: 6, row: 2, fraction: 0.75, paddingLeft: 3, paddingTop: 2)
        let at1 = scale1.viewportCell(x: Double(logical.x), y: Double(logical.y))
        let at2 = scale2.viewportCell(x: Double(logical.x * 2), y: Double(logical.y * 2))
        XCTAssertEqual(at1.col, 6)
        XCTAssertEqual(at1.row, 2)
        XCTAssertEqual(at2.col, at1.col)
        XCTAssertEqual(at2.row, at1.row)
    }
}

// MARK: - Gesture session behavior

final class SelectionGestureSessionTests: XCTestCase {
    func testSingleDoubleTripleClickAndRepeatRules() {
        let session = makeSelectionSession(cols: 24, rows: 5)
        defer { session.close() }
        session.feedVT("  hello world   \r\nsecond line\r\n")
        let geometry = testGeometry(columns: 24, rows: 5)
        let point = cellCenterPoint(col: 4, row: 0)

        // Single click: no selection is produced; an existing selection clears.
        session.setSelection(startCol: 0, startRow: 0, endCol: 2, endRow: 0)
        let first = press(session, point, timeNs: 1_000_000_000, geometry: geometry)
        XCTAssertEqual(first.clickCount, 1)
        XCTAssertFalse(first.producedSelection)
        XCTAssertTrue(first.clearedSelection)
        XCTAssertFalse(session.hasSelection)

        _ = session.selectionGestureRelease(positionPx: point, geometry: geometry)

        // Second nearby press within the interval selects the word.
        let second = press(session, point, timeNs: 1_100_000_000, geometry: geometry)
        XCTAssertEqual(second.clickCount, 2)
        XCTAssertTrue(second.producedSelection)
        XCTAssertEqual(second.behavior, .word)
        XCTAssertEqual(selectionText(session), "hello")
        let wordGeneration = session.selectionGeneration
        _ = session.selectionGestureRelease(positionPx: point, geometry: geometry)

        // Third nearby press selects the trimmed line.
        let third = press(session, point, timeNs: 1_200_000_000, geometry: geometry)
        XCTAssertEqual(third.clickCount, 3)
        XCTAssertTrue(third.producedSelection)
        XCTAssertEqual(third.behavior, .line)
        XCTAssertEqual(selectionText(session), "hello world")
        XCTAssertGreaterThan(session.selectionGeneration, wordGeneration)
        _ = session.selectionGestureRelease(positionPx: point, geometry: geometry)

        // A press after the repeat interval starts a fresh single click and
        // clears the selection (cell behavior returns no press selection).
        let late = press(session, point, timeNs: 3_000_000_000, geometry: geometry)
        XCTAssertEqual(late.clickCount, 1)
        XCTAssertFalse(late.producedSelection)
        XCTAssertTrue(late.clearedSelection)
        XCTAssertFalse(session.hasSelection)
        _ = session.selectionGestureRelease(positionPx: point, geometry: geometry)
    }

    func testRepeatDistanceUsesCellWidth() {
        let config = selectionTestConfig("click-repeat-interval = 300\n")
        let session = makeSelectionSession(cols: 24, rows: 5, config: config)
        defer { session.close() }
        session.feedVT("one two three four\r\n")
        let geometry = testGeometry(columns: 24, rows: 5, cellWidth: 10)

        let p1 = cellCenterPoint(col: 0, row: 0)
        _ = press(session, p1, timeNs: 1_000_000_000, geometry: geometry)
        _ = session.selectionGestureRelease(positionPx: p1, geometry: geometry)

        // 5 cells away is farther than the cell width (10px), so it restarts.
        let far = cellCenterPoint(col: 5, row: 0)
        let farPress = press(session, far, timeNs: 1_100_000_000, geometry: geometry)
        XCTAssertEqual(farPress.clickCount, 1)
        _ = session.selectionGestureRelease(positionPx: far, geometry: geometry)

        // Within one cell width counts as a repeat.
        let nearby = CGPoint(x: far.x + 4, y: far.y)
        let nearPress = press(session, nearby, timeNs: 1_200_000_000, geometry: geometry)
        XCTAssertEqual(nearPress.clickCount, 2)
        XCTAssertEqual(selectionText(session), "two")
    }

    func testSelectionWordCharsAppliesToGestureDoubleClick() {
        let config = selectionTestConfig("selection-word-chars = -:\n")
        let session = makeSelectionSession(cols: 30, rows: 4, config: config)
        defer { session.close() }
        session.feedVT("foo-bar:baz\r\n")
        let geometry = testGeometry(columns: 30, rows: 4)
        let point = cellCenterPoint(col: 5, row: 0)

        _ = press(session, point, timeNs: 1_000_000_000, geometry: geometry)
        _ = session.selectionGestureRelease(positionPx: point, geometry: geometry)
        let outcome = press(session, point, timeNs: 1_100_000_000, geometry: geometry)
        XCTAssertEqual(outcome.clickCount, 2)
        XCTAssertEqual(selectionText(session), "bar")
    }

    func testDoubleClickDragSelectsWordBetweenAcrossPunctuation() {
        let session = makeSelectionSession(cols: 40, rows: 4)
        defer { session.close() }
        session.feedVT("foo bar,baz qux\r\n")
        let geometry = testGeometry(columns: 40, rows: 4)
        let foo = cellCenterPoint(col: 1, row: 0)
        let baz = cellCenterPoint(col: 10, row: 0)

        _ = press(session, foo, timeNs: 1_000_000_000, geometry: geometry)
        _ = session.selectionGestureRelease(positionPx: foo, geometry: geometry)
        let wordPress = press(session, foo, timeNs: 1_100_000_000, geometry: geometry)
        XCTAssertEqual(wordPress.behavior, .word)
        XCTAssertEqual(selectionText(session), "foo")

        // Dragging across spaces and punctuation keeps both boundary words and
        // everything between them, instead of flickering to the cell under the
        // pointer.
        let dragOutcome = drag(session, baz, geometry: geometry)
        XCTAssertTrue(dragOutcome.producedSelection)
        XCTAssertEqual(selectionText(session), "foo bar,baz")

        // Dragging backwards selects from the current word back to the anchor.
        session.feedVT("\r\n")
        let qux = cellCenterPoint(col: 13, row: 0)
        let reverse = drag(session, qux, geometry: geometry)
        XCTAssertTrue(reverse.producedSelection)
        XCTAssertEqual(selectionText(session), "foo bar,baz qux")

        // The single-call lib API returns the nearest word at the search start.
        let forward = session.selectWordBetween(
            startCol: 1,
            startRow: 0,
            endCol: 10,
            endRow: 0
        )
        XCTAssertTrue(forward)
        XCTAssertEqual(selectionText(session), "foo")
        let backward = session.selectWordBetween(
            startCol: 10,
            startRow: 0,
            endCol: 1,
            endRow: 0
        )
        XCTAssertTrue(backward)
        XCTAssertEqual(selectionText(session), "baz")

        // The combined session wrapper matches the gesture's word drag in both
        // directions.
        XCTAssertTrue(session.selectWordsBetween(startCol: 1, startRow: 0, endCol: 10, endRow: 0))
        XCTAssertEqual(selectionText(session), "foo bar,baz")
        XCTAssertTrue(session.selectWordsBetween(startCol: 13, startRow: 0, endCol: 1, endRow: 0))
        XCTAssertEqual(selectionText(session), "foo bar,baz qux")
    }

    func testDragCellThresholdDirectionAndRectangleSelection() {
        let session = makeSelectionSession(cols: 20, rows: 4)
        defer { session.close() }
        session.feedVT("0123456789abcdefghij\r\nabcdefghijklmnopqrst\r\nklmnopqrstuvwxyz0123\r\n")
        let geometry = testGeometry(columns: 20, rows: 4, cellWidth: 10, cellHeight: 20)

        // Cell selection uses a 60% threshold inside each cell (Ghostty's
        // dragSelection): clicking at 20% and dragging to 70% of col 3 includes
        // through col 3.
        let start = cellPoint(col: 0, row: 0, fraction: 0.2)
        _ = press(session, start, timeNs: 1_000_000_000, geometry: geometry)
        XCTAssertFalse(session.hasSelection, "single press alone has no selection")
        let to70 = drag(session, cellPoint(col: 3, row: 0, fraction: 0.7), geometry: geometry)
        XCTAssertTrue(to70.producedSelection)
        XCTAssertEqual(selectionText(session), "0123")

        // Dragging only to 20% of col 3 excludes col 3.
        _ = drag(session, cellPoint(col: 3, row: 0, fraction: 0.2), geometry: geometry)
        XCTAssertEqual(selectionText(session), "012")
        _ = session.selectionGestureRelease(
            positionPx: cellPoint(col: 3, row: 0, fraction: 0.2),
            geometry: geometry
        )

        // Reverse drag: anchor at 70% of col 3, drag to 20% of col 0.
        let reverseStart = cellPoint(col: 3, row: 0, fraction: 0.7)
        _ = press(session, reverseStart, timeNs: 2_000_000_000, geometry: geometry)
        _ = drag(session, cellPoint(col: 0, row: 0, fraction: 0.2), geometry: geometry)
        XCTAssertEqual(selectionText(session), "0123")
        _ = session.selectionGestureRelease(
            positionPx: cellPoint(col: 0, row: 0, fraction: 0.2),
            geometry: geometry
        )

        // Rectangle selection: cols 1..3 across rows 0..2.
        let rectStart = cellPoint(col: 1, row: 0, fraction: 0.2)
        _ = press(session, rectStart, timeNs: 3_000_000_000, geometry: geometry)
        let rectOutcome = drag(
            session,
            cellPoint(col: 3, row: 2, fraction: 0.7),
            geometry: geometry,
            rectangle: true
        )
        XCTAssertTrue(rectOutcome.producedSelection)
        XCTAssertEqual(selectionText(session), "123\nbcd\nlmn")
        _ = session.selectionGestureRelease(
            positionPx: cellPoint(col: 3, row: 2, fraction: 0.7),
            geometry: geometry
        )
    }

    func testTripleClickLineTrimAndSoftWrap() {
        let session = makeSelectionSession(cols: 10, rows: 4)
        defer { session.close() }
        let geometry = testGeometry(columns: 10, rows: 4)

        // Soft-wrapped line: 15 chars wrap across rows 0 and 1.
        session.feedVT("abcdefghijklmno\r\n")
        let wrapPoint = cellCenterPoint(col: 2, row: 1)
        _ = press(session, wrapPoint, timeNs: 1_000_000_000, geometry: geometry)
        _ = session.selectionGestureRelease(positionPx: wrapPoint, geometry: geometry)
        _ = press(session, wrapPoint, timeNs: 1_100_000_000, geometry: geometry)
        _ = session.selectionGestureRelease(positionPx: wrapPoint, geometry: geometry)
        let triple = press(session, wrapPoint, timeNs: 1_200_000_000, geometry: geometry)
        XCTAssertEqual(triple.behavior, .line)
        XCTAssertEqual(selectionText(session), "abcdefghijklmno")
        _ = session.selectionGestureRelease(positionPx: wrapPoint, geometry: geometry)

        // Leading/trailing whitespace is trimmed by default.
        let padded = makeSelectionSession(cols: 24, rows: 4)
        defer { padded.close() }
        padded.feedVT("   indented line   \r\n")
        let paddedGeometry = testGeometry(columns: 24, rows: 4)
        let p = cellCenterPoint(col: 6, row: 0)
        _ = press(padded, p, timeNs: 1_000_000_000, geometry: paddedGeometry)
        _ = padded.selectionGestureRelease(positionPx: p, geometry: paddedGeometry)
        _ = press(padded, p, timeNs: 1_100_000_000, geometry: paddedGeometry)
        _ = padded.selectionGestureRelease(positionPx: p, geometry: paddedGeometry)
        _ = press(padded, p, timeNs: 1_200_000_000, geometry: paddedGeometry)
        XCTAssertEqual(selectionText(padded), "indented line")
    }

    func testSelectLineWhitespaceAndSemanticPromptBoundary() {
        let session = makeSelectionSession(cols: 24, rows: 4)
        defer { session.close() }

        // Line selection trims trailing/leading whitespace and spans wraps.
        session.feedVT("  hello world  \r\n")
        XCTAssertTrue(session.selectLine(row: 0, col: 6))
        XCTAssertEqual(selectionText(session), "hello world")
        // Explicitly disabling the semantic boundary still trims whitespace by
        // default (whitespace option left at Ghostty's default).
        XCTAssertTrue(session.selectLine(row: 0, col: 6, semanticPromptBoundary: false))
        XCTAssertEqual(selectionText(session), "hello world")

        // Prompt, input and output on the same row are separate semantic
        // regions. Triple-clicking output stops at the prompt/input boundary.
        let semantic = makeSelectionSession(cols: 20, rows: 4)
        defer { semantic.close() }
        semantic.feedVT("\u{1b}]133;A\u{07}$ \u{1b}]133;B\u{07}ls\u{1b}]133;C\u{07}out")
        XCTAssertTrue(semantic.selectOutput(col: 5, row: 0))
        XCTAssertEqual(selectionText(semantic), "out")
        // Clicking the prompt/input area is not selectable output and returns
        // false without replacing the current selection.
        XCTAssertFalse(semantic.selectOutput(col: 0, row: 0))
        XCTAssertEqual(selectionText(semantic), "out")

        XCTAssertTrue(semantic.selectLine(row: 0, col: 5, semanticPromptBoundary: true))
        XCTAssertEqual(selectionText(semantic), "out")
        XCTAssertTrue(semantic.selectLine(row: 0, col: 5, semanticPromptBoundary: false))
        XCTAssertEqual(selectionText(semantic), "$ lsout")

        // Soft-wrapped line selection from the second row selects the whole line.
        let wrapped = makeSelectionSession(cols: 10, rows: 3)
        defer { wrapped.close() }
        wrapped.feedVT("abcdefghijklmno\r\n")
        XCTAssertTrue(wrapped.selectLine(row: 1, col: 2))
        XCTAssertEqual(selectionText(wrapped), "abcdefghijklmno")
    }

    func testSelectAllIncludesScrollbackAndNoContentLeavesSelection() {
        let session = makeSelectionSession(cols: 20, rows: 4)
        defer { session.close() }
        session.feedVT("top line\r\n")
        var lines = ""
        for i in 0..<20 {
            lines += "row \(i)\r\n"
        }
        session.feedVT(lines)
        XCTAssertGreaterThan(session.scrollbackRowCount() ?? 0, 0)
        session.scrollToBottom()
        let bottom = session.copyScreen() ?? ""

        let initialGeneration = session.selectionGeneration
        XCTAssertTrue(session.selectAll())
        XCTAssertGreaterThan(session.selectionGeneration, initialGeneration)
        let all = selectionText(session) ?? ""
        XCTAssertTrue(all.contains("top line"), "select_all must span scrollback")
        XCTAssertTrue(all.contains("row 0"))
        XCTAssertTrue(all.contains("row 19"))
        // The history is selectable even though it is outside the viewport.
        XCTAssertTrue(bottom.contains("row 19"))

        // An empty terminal has nothing selectable; the call must not destroy
        // an existing selection.
        let empty = makeSelectionSession(cols: 10, rows: 3)
        defer { empty.close() }
        XCTAssertFalse(empty.selectAll())
        XCTAssertFalse(empty.hasSelection)

        session.setSelection(startCol: 0, startRow: 0, endCol: 1, endRow: 0)
        let before = selectionText(session)
        let blank = makeSelectionSession(cols: 10, rows: 3)
        defer { blank.close() }
        XCTAssertFalse(blank.selectAll())
        XCTAssertEqual(selectionText(session), before)
    }

    func testSelectOutputTripleClickOutputBehaviorAndNoPrompt() {
        let session = makeSelectionSession(cols: 30, rows: 6)
        defer { session.close() }
        session.feedVT("\u{1b}]133;A\u{07}$ \u{1b}]133;B\u{07}echo hi\u{1b}]133;C\u{07}\r\nhello output\r\nmore output\r\n\u{1b}]133;D;0\u{07}\u{1b}]133;A\u{07}$ ")
        let geometry = testGeometry(columns: 30, rows: 6)
        let outputPoint = cellCenterPoint(col: 3, row: 1)

        // Triple click with Ctrl/Super selects the command output block.
        _ = press(session, outputPoint, timeNs: 1_000_000_000, geometry: geometry, ctrlOrSuper: true)
        _ = session.selectionGestureRelease(positionPx: outputPoint, geometry: geometry)
        let second = press(session, outputPoint, timeNs: 1_100_000_000, geometry: geometry, ctrlOrSuper: true)
        XCTAssertEqual(second.clickCount, 2)
        _ = session.selectionGestureRelease(positionPx: outputPoint, geometry: geometry)
        let third = press(session, outputPoint, timeNs: 1_200_000_000, geometry: geometry, ctrlOrSuper: true)
        XCTAssertEqual(third.clickCount, 3)
        XCTAssertEqual(third.behavior, .output)
        let text = selectionText(session) ?? ""
        XCTAssertTrue(text.contains("hello output"), text)
        XCTAssertTrue(text.contains("more output"), text)
        XCTAssertFalse(text.contains("echo hi"), "output selection must stop above the command")
        _ = session.selectionGestureRelease(positionPx: outputPoint, geometry: geometry)

        // Prompt/input cells are not selectable output and leave the current
        // selection untouched.
        session.setSelection(startCol: 0, startRow: 0, endCol: 2, endRow: 0)
        let existing = selectionText(session)
        XCTAssertFalse(session.selectOutput(col: 0, row: 0))
        XCTAssertEqual(selectionText(session), existing)

        // Without semantic prompt information select_output returns false.
        let plain = makeSelectionSession(cols: 20, rows: 4)
        defer { plain.close() }
        plain.feedVT("plain output\r\n")
        plain.setSelection(startCol: 0, startRow: 0, endCol: 1, endRow: 0)
        let plainExisting = selectionText(plain)
        XCTAssertFalse(plain.selectOutput(col: 2, row: 0))
        XCTAssertEqual(selectionText(plain), plainExisting)
    }

    func testDeepPressSelectsWordAndConsumesGesture() {
        let session = makeSelectionSession(cols: 30, rows: 4)
        defer { session.close() }
        session.feedVT("hello world\r\n")
        let geometry = testGeometry(columns: 30, rows: 4)
        let point = cellCenterPoint(col: 1, row: 0)

        let pressed = press(session, point, timeNs: 1_000_000_000, geometry: geometry)
        XCTAssertEqual(pressed.clickCount, 1)
        let deep = session.selectionGestureDeepPress()
        XCTAssertTrue(deep.producedSelection)
        XCTAssertEqual(selectionText(session), "hello")
        XCTAssertEqual(deep.clickCount, 0)
        XCTAssertTrue(deep.dragged)
        XCTAssertEqual(deep.autoscroll, .none)

        // The drag gesture was consumed: moving the pointer does not change
        // the selection.
        let moved = drag(session, cellCenterPoint(col: 8, row: 0), geometry: geometry)
        XCTAssertFalse(moved.producedSelection)
        XCTAssertEqual(moved.clickCount, 0)
        XCTAssertEqual(selectionText(session), "hello")

        // A deep press without an active left press is a no-op that leaves the
        // selection alone.
        let idle = session.selectionGestureDeepPress()
        XCTAssertFalse(idle.producedSelection)
        XCTAssertEqual(selectionText(session), "hello")
    }

    func testAutoscrollDirectionTicksScrollOneRowAndBoundaries() {
        let session = makeSelectionSession(cols: 12, rows: 3)
        defer { session.close() }
        var text = ""
        for i in 0..<12 {
            text += "line\(String(format: "%02d", i))\r\n"
        }
        session.feedVT(text)
        let geometry = testGeometry(columns: 12, rows: 3, cellWidth: 10, cellHeight: 20)

        session.scrollToTop()
        let topOffset = Int(session.scrollbarState()?.offset ?? 0)
        XCTAssertEqual(topOffset, 0)

        let pressPoint = cellCenterPoint(col: 0, row: 1)
        _ = press(session, pressPoint, timeNs: 1_000_000_000, geometry: geometry)

        // Dragging below the surface edge requests downward autoscroll. Keep
        // the pointer past 60% of a cell so the drag cell itself is included.
        let below = CGPoint(
            x: cellPoint(col: 11, row: 2, fraction: 0.9).x,
            y: CGFloat(geometry.screenHeightPx) + 20
        )
        let dragDown = drag(session, below, geometry: geometry)
        XCTAssertEqual(dragDown.autoscroll, .down)
        XCTAssertFalse(dragDown.shouldStopAutoscroll)
        let beforeTickOffset = Int(session.scrollbarState()?.offset ?? 0)
        XCTAssertEqual(beforeTickOffset, topOffset)

        // Each tick scrolls exactly one row and updates the selection.
        let tick1 = session.selectionGestureAutoscrollTick(
            positionPx: below,
            geometry: geometry,
            rectangle: false
        )
        XCTAssertTrue(tick1.producedSelection)
        XCTAssertEqual(tick1.autoscroll, .down)
        XCTAssertEqual(Int(session.scrollbarState()?.offset ?? 0), topOffset + 1)
        let tick2 = session.selectionGestureAutoscrollTick(
            positionPx: below,
            geometry: geometry,
            rectangle: false
        )
        XCTAssertTrue(tick2.producedSelection)
        XCTAssertEqual(Int(session.scrollbarState()?.offset ?? 0), topOffset + 2)
        let selected = selectionText(session) ?? ""
        XCTAssertTrue(selected.contains("line01"), selected)
        XCTAssertTrue(selected.contains("line04"), selected)

        // Scrolling at the bottom clamps and keeps a valid selection; ticks do
        // not crash or lose the endpoints.
        session.scrollToBottom()
        let bottomOffset = Int(session.scrollbarState()?.offset ?? 0)
        let atBottom = session.selectionGestureAutoscrollTick(
            positionPx: below,
            geometry: geometry,
            rectangle: false
        )
        XCTAssertTrue(atBottom.producedSelection)
        XCTAssertEqual(Int(session.scrollbarState()?.offset ?? 0), bottomOffset)
        XCTAssertTrue(session.hasSelection)

        // Dragging above the top edge requests upward autoscroll.
        let above = CGPoint(x: cellPoint(col: 11, row: 0, fraction: 0.9).x, y: 0)
        let upDrag = drag(session, above, geometry: geometry)
        XCTAssertEqual(upDrag.autoscroll, .up)
        let beforeUp = Int(session.scrollbarState()?.offset ?? 0)
        let upTick = session.selectionGestureAutoscrollTick(
            positionPx: above,
            geometry: geometry,
            rectangle: false
        )
        XCTAssertTrue(upTick.producedSelection)
        XCTAssertEqual(Int(session.scrollbarState()?.offset ?? 0), beforeUp - 1)

        // Moving the pointer back inside clears the autoscroll request; a tick
        // with no direction stops the timer and leaves the selection intact.
        let inside = cellCenterPoint(col: 5, row: 1)
        let insideDrag = drag(session, inside, geometry: geometry)
        XCTAssertEqual(insideDrag.autoscroll, .none)
        XCTAssertTrue(insideDrag.shouldStopAutoscroll)
        let previousSelection = selectionText(session)
        let idleTick = session.selectionGestureAutoscrollTick(
            positionPx: inside,
            geometry: geometry,
            rectangle: false
        )
        XCTAssertEqual(idleTick.autoscroll, .none)
        XCTAssertTrue(idleTick.shouldStopAutoscroll)
        XCTAssertFalse(idleTick.producedSelection)
        XCTAssertEqual(selectionText(session), previousSelection)

        // Cancelling the gesture makes ticks return NO_VALUE and stop the timer
        // without touching the selection.
        session.resetSelectionGesture()
        let cancelledTick = session.selectionGestureAutoscrollTick(
            positionPx: below,
            geometry: geometry,
            rectangle: false
        )
        XCTAssertEqual(cancelledTick.clickCount, 0)
        XCTAssertEqual(cancelledTick.autoscroll, .none)
        XCTAssertTrue(cancelledTick.shouldStopAutoscroll)
        XCTAssertFalse(cancelledTick.producedSelection)
        XCTAssertEqual(selectionText(session), previousSelection)
        _ = session.selectionGestureRelease(positionPx: inside, geometry: geometry)
    }

    func testGestureTrackedPinSurvivesViewportScroll() {
        let session = makeSelectionSession(cols: 12, rows: 3)
        defer { session.close() }
        var text = ""
        for i in 0..<12 {
            text += "line\(String(format: "%02d", i))   \r\n"
        }
        session.feedVT(text)
        session.scrollToTop()
        let geometry = testGeometry(columns: 12, rows: 3, cellWidth: 10, cellHeight: 20)

        // Anchor on the top visible row, then scroll down before dragging.
        let anchor = cellPoint(col: 0, row: 0, fraction: 0.2)
        _ = press(session, anchor, timeNs: 1_000_000_000, geometry: geometry)
        session.scrollViewport(deltaRows: 4)
        XCTAssertEqual(Int(session.scrollbarState()?.offset ?? 0), 4)
        let dragOutcome = drag(session, cellPoint(col: 5, row: 0, fraction: 0.7), geometry: geometry)
        XCTAssertTrue(dragOutcome.producedSelection)
        let selected = selectionText(session) ?? ""
        XCTAssertTrue(selected.hasPrefix("line00"), "anchor must follow the original scrolled cell: \(selected)")
        XCTAssertTrue(selected.contains("line04"), "drag endpoint must use the scrolled viewport: \(selected)")
    }

    func testGestureCoordinateConsistencyAtDifferentScaleAndPadding() {
        let session = makeSelectionSession(cols: 20, rows: 4)
        defer { session.close() }
        session.feedVT("0123456789abcdefghi\r\nklmnopqrstuvwxyz012\r\n")

        for scale in [CGFloat(1), 2, 3] {
            let geometry = testGeometry(
                columns: 20,
                rows: 4,
                cellWidth: 9,
                cellHeight: 18,
                paddingLeft: 7,
                paddingTop: 5,
                paddingBottom: 5,
                scale: scale
            )
            session.resetSelectionGesture()
            let start = cellPoint(
                col: 2,
                row: 0,
                fraction: 0.2,
                cellWidth: 9,
                cellHeight: 18,
                paddingLeft: 7,
                paddingTop: 5,
                scale: scale
            )
            _ = press(session, start, timeNs: 1_000_000_000 * UInt64(scale), geometry: geometry)
            let end = cellPoint(
                col: 5,
                row: 1,
                fraction: 0.7,
                cellWidth: 9,
                cellHeight: 18,
                paddingLeft: 7,
                paddingTop: 5,
                scale: scale
            )
            let outcome = drag(session, end, geometry: geometry)
            XCTAssertTrue(outcome.producedSelection, "scale \(scale)")
            let selected = selectionText(session) ?? ""
            XCTAssertTrue(selected.hasPrefix("23456789"), "scale \(scale) start: \(selected)")
            XCTAssertTrue(selected.contains("klmnop"), "scale \(scale) end: \(selected)")
            _ = session.selectionGestureRelease(positionPx: end, geometry: geometry)
        }
    }

    func testGestureResetTerminalCloseAndRepeatReleaseSafe() {
        let session = makeSelectionSession(cols: 20, rows: 4)
        session.feedVT("hello world\r\nsecond\r\n")
        let geometry = testGeometry(columns: 20, rows: 4)
        let point = cellCenterPoint(col: 1, row: 0)

        _ = press(session, point, timeNs: 1_000_000_000, geometry: geometry)
        _ = drag(session, cellCenterPoint(col: 4, row: 0), geometry: geometry)
        XCTAssertTrue(session.hasSelection)

        // Repeated releases are safe and stop autoscroll state.
        _ = session.selectionGestureRelease(positionPx: point, geometry: geometry)
        _ = session.selectionGestureRelease(positionPx: nil, geometry: nil)

        // RIS resets gesture state and clears the selection without crashing.
        _ = press(session, point, timeNs: 2_000_000_000, geometry: geometry)
        session.resetTerminal()
        XCTAssertEqual(session.selectionGestureState.clickCount, 0)
        XCTAssertFalse(session.hasSelection)
        let afterReset = drag(session, cellCenterPoint(col: 3, row: 0), geometry: geometry)
        XCTAssertEqual(afterReset.clickCount, 0)
        XCTAssertFalse(afterReset.producedSelection)

        // Closing twice and resetting afterwards is safe.
        session.close()
        session.close()
        session.resetSelectionGesture()
        XCTAssertEqual(session.selectionGestureState.clickCount, 0)
    }

    func testGestureSelectionUpdatesGenerationAXRangeAndInViewport() {
        let session = makeSelectionSession(cols: 10, rows: 4)
        defer { session.close() }
        session.feedVT("0123456789\r\nabcdefghij\r\nklmnopqrst\r\nvwxyz01234")
        let geometry = testGeometry(columns: 10, rows: 4)
        let start = cellPoint(col: 0, row: 0, fraction: 0.2)
        let end = cellPoint(col: 4, row: 0, fraction: 0.7)

        let initialGeneration = session.selectionGeneration
        _ = press(session, start, timeNs: 1_000_000_000, geometry: geometry)
        let outcome = drag(session, end, geometry: geometry)
        XCTAssertTrue(outcome.producedSelection)
        XCTAssertGreaterThan(session.selectionGeneration, initialGeneration)
        XCTAssertEqual(session.selectionViewportRange(), NSRange(location: 0, length: 5))
        XCTAssertEqual(session.selectionTopLeftViewportCell()?.col, 0)
        XCTAssertEqual(session.selectionTopLeftViewportCell()?.row, 0)

        session.scrollToSelection()
        session.scrollToTop()
        session.scrollPage(up: true)
        session.scrollPage(up: false)
        session.scrollToBottom()
        XCTAssertTrue(session.hasSelection)
        _ = session.selectionGestureRelease(positionPx: end, geometry: geometry)
    }

    func testConcurrentGestureCallsSerializeWithoutCrash() {
        let session = makeSelectionSession(cols: 24, rows: 6)
        defer { session.close() }
        session.feedVT((0..<20).map { "line \($0) words here\r\n" }.joined())
        let geometry = testGeometry(columns: 24, rows: 6)
        let start = cellCenterPoint(col: 1, row: 0)
        let end = cellCenterPoint(col: 8, row: 3)

        DispatchQueue.concurrentPerform(iterations: 200) { i in
            _ = session.selectionGesturePress(
                positionPx: i % 2 == 0 ? start : end,
                timeNs: UInt64(i) * 1_000_000,
                ctrlOrSuper: false,
                geometry: geometry
            )
            _ = session.selectionGestureDrag(
                positionPx: i % 2 == 0 ? end : start,
                geometry: geometry,
                rectangle: i % 3 == 0
            )
            _ = session.selectionGestureState
            _ = session.hasSelection
            _ = session.selectionGestureRelease(positionPx: end, geometry: geometry)
        }
        // The session is still usable and state is consistent after the storm.
        session.resetSelectionGesture()
        XCTAssertEqual(session.selectionGestureState.clickCount, 0)
        session.feedVT("after storm\r\n")
        XCTAssertTrue(session.copyScreen()?.contains("after storm") == true)
    }
}


// MARK: - Clipboard / view helpers

@MainActor
private func withPasteboardsRestored<T>(_ body: () throws -> T) rethrows -> T {
    let general = NSPasteboard.general
    let selection = GuiClipboardSupport.pasteboard(for: .selection)!
    let generalText = general.string(forType: .string)
    let selectionText = selection.string(forType: .string)
    defer {
        general.clearContents()
        if let generalText { general.setString(generalText, forType: .string) }
        selection.clearContents()
        if let selectionText { selection.setString(selectionText, forType: .string) }
    }
    return try body()
}

@MainActor
private func seedPasteboards(general: String?, selection: String?) {
    let g = NSPasteboard.general
    g.clearContents()
    if let general { g.setString(general, forType: .string) }
    let s = GuiClipboardSupport.pasteboard(for: .selection)!
    s.clearContents()
    if let selection { s.setString(selection, forType: .string) }
}

@MainActor
private func generalText() -> String? {
    NSPasteboard.general.string(forType: .string)
}

@MainActor
private func selectionPasteboardText() -> String? {
    GuiClipboardSupport.pasteboard(for: .selection)?.string(forType: .string)
}

@MainActor
private func makeSelectionStore(_ config: GuiConfig) -> (WorkspaceStore, URL) {
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("gui-selection-store-\(UUID().uuidString)", isDirectory: true)
    let store = WorkspaceStore(
        config: config,
        stateFile: root.appendingPathComponent("state.json"),
        sessionDirectory: root.appendingPathComponent("session", isDirectory: true)
    )
    return (store, root)
}

@MainActor
private final class SelectionViewHarness {
    let pane: TerminalPaneModel
    let view: TerminalNSView
    let window: NSWindow
    let snapshot: TerminalRenderSnapshot
    var actions: [String] = []

    init(config: GuiConfig, columns: Int = 20, rows: Int = 6) {
        var snap = TerminalRenderSnapshot()
        snap.cellWidthPx = 10
        snap.cellHeightPx = 20
        snap.paddingLeftPx = 0
        snap.paddingRightPx = 0
        snap.paddingTopPx = 0
        snap.paddingBottomPx = 0
        snap.scale = 1
        snap.cols = columns
        snap.rows = rows
        snapshot = snap
        pane = TerminalPaneModel(
            config: config,
            theme: selectionTestTheme,
            command: "/bin/cat",
            workingDirectory: "/tmp"
        )
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: selectionTestTheme)
        let createdView = TerminalNSView(pane: pane, config: config, tokens: tokens)
        createdView.testSnapshotOverride = snap
        view = createdView
        let size = NSSize(width: CGFloat(columns) * 10, height: CGFloat(rows) * 20)
        let createdWindow = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window = createdWindow
        createdWindow.contentView = createdView
        createdView.frame = NSRect(origin: .zero, size: size)
        createdView.onAction = { [weak self] action in
            self?.actions.append(action)
        }
        // Keep the terminal grid in sync with the render snapshot geometry so
        // pointer positions, viewport rows and scrollback all agree.
        pane.session.resize(
            cols: UInt16(columns),
            rows: UInt16(rows),
            cellWidthPx: UInt32(snap.cellWidthPx),
            cellHeightPx: UInt32(snap.cellHeightPx)
        )
    }

    func close() {
        pane.close()
    }

    func localPoint(col: Int, row: Int, fx: CGFloat = 0.2, fy: CGFloat = 0.5) -> NSPoint {
        let scale = max(1, snapshot.scale)
        let cw = snapshot.cellWidthPx / scale
        let ch = snapshot.cellHeightPx / scale
        let padL = snapshot.paddingLeftPx / scale
        let padT = snapshot.paddingTopPx / scale
        return NSPoint(
            x: padL + (CGFloat(col) + fx) * cw,
            y: padT + (CGFloat(row) + fy) * ch
        )
    }

    func event(
        _ type: NSEvent.EventType,
        at local: NSPoint,
        timestamp: TimeInterval,
        clickCount: Int = 1,
        modifiers: NSEvent.ModifierFlags = []
    ) -> NSEvent {
        let windowPoint = view.convert(local, to: nil)
        return NSEvent.mouseEvent(
            with: type,
            location: windowPoint,
            modifierFlags: modifiers,
            timestamp: timestamp,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: clickCount,
            pressure: 0
        )!
    }

    func down(
        at local: NSPoint,
        timestamp: TimeInterval = 1.0,
        clickCount: Int = 1,
        modifiers: NSEvent.ModifierFlags = []
    ) {
        view.mouseDown(with: event(
            .leftMouseDown,
            at: local,
            timestamp: timestamp,
            clickCount: clickCount,
            modifiers: modifiers
        ))
    }

    func drag(
        to local: NSPoint,
        timestamp: TimeInterval = 1.05,
        modifiers: NSEvent.ModifierFlags = []
    ) {
        view.mouseDragged(with: event(
            .leftMouseDragged,
            at: local,
            timestamp: timestamp,
            modifiers: modifiers
        ))
    }

    func up(
        at local: NSPoint,
        timestamp: TimeInterval = 1.1,
        clickCount: Int = 1,
        modifiers: NSEvent.ModifierFlags = []
    ) {
        view.mouseUp(with: event(
            .leftMouseUp,
            at: local,
            timestamp: timestamp,
            clickCount: clickCount,
            modifiers: modifiers
        ))
    }
}

// MARK: - Copy-on-select / clipboard semantics

@MainActor
final class CopyOnSelectAndClipboardTests: XCTestCase {
    func testSelectionClipboardTargetsAndPasteboardIsolation() {
        withPasteboardsRestored {
            seedPasteboards(general: "G0", selection: "S0")

            let session = makeSelectionSession(cols: 20, rows: 4)
            defer { session.close() }
            session.feedVT("hello\r\n")
            session.setSelection(startCol: 0, startRow: 0, endCol: 4, endRow: 0)

            var config = GuiConfig()
            config.copyOnSelect = .none
            XCTAssertFalse(SelectionClipboard.copySelectionOnSelect(session: session, config: config))
            XCTAssertEqual(generalText(), "G0")
            XCTAssertEqual(selectionPasteboardText(), "S0")

            config.copyOnSelect = .primary
            XCTAssertTrue(SelectionClipboard.copySelectionOnSelect(session: session, config: config))
            XCTAssertEqual(generalText(), "G0", "primary must not touch the system clipboard")
            XCTAssertEqual(selectionPasteboardText(), "hello")

            seedPasteboards(general: "G1", selection: "S1")
            config.copyOnSelect = .clipboard
            XCTAssertTrue(SelectionClipboard.copySelectionOnSelect(session: session, config: config))
            XCTAssertEqual(generalText(), "hello")
            XCTAssertEqual(selectionPasteboardText(), "S1", "clipboard must not touch the selection pasteboard")

            seedPasteboards(general: "G2", selection: "S2")
            config.copyOnSelect = .both
            XCTAssertTrue(SelectionClipboard.copySelectionOnSelect(session: session, config: config))
            XCTAssertEqual(generalText(), "hello")
            XCTAssertEqual(selectionPasteboardText(), "hello")

            // The private selection pasteboard is shared by name across handles,
            // and macOS has no primary pasteboard.
            let other = NSPasteboard(name: .init("com.mitchellh.ghostty.selection"))
            XCTAssertEqual(other.string(forType: .string), "hello")
            XCTAssertNil(GuiClipboardSupport.pasteboard(for: .primary))
        }
    }

    func testCopyOnSelectAppliesTrimAndCodepointMap() {
        withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            config.clipboardTrimTrailingSpaces = false
            config.applyText("clipboard-codepoint-map = U+0041=XY\n")
            let session = makeSelectionSession(cols: 20, rows: 4, config: config)
            defer { session.close() }
            session.feedVT("A   \r\n")
            session.setSelection(startCol: 0, startRow: 0, endCol: 3, endRow: 0)

            XCTAssertTrue(SelectionClipboard.copySelectionOnSelect(session: session, config: config))
            XCTAssertEqual(generalText(), "XY   ", "codepoint map applies to plain copy and trim is off")

            config.clipboardTrimTrailingSpaces = true
            XCTAssertTrue(SelectionClipboard.copySelectionOnSelect(session: session, config: config))
            XCTAssertEqual(generalText(), "XY")
        }
    }

    func testExplicitCopyWithSelectionClearOnCopyDoesNotApplyToCopyOnSelect() {
        withPasteboardsRestored {
            seedPasteboards(general: "G0", selection: "S0")
            var config = GuiConfig()
            config.command = "/bin/cat"
            config.copyOnSelect = .primary
            config.selectionClearOnCopy = true
            let (store, root) = makeSelectionStore(config)
            defer {
                for tab in store.tabs { for pane in tab.panes.values { pane.close() } }
                try? FileManager.default.removeItem(at: root)
            }
            let pane = store.focusedPane!
            pane.session.feedVT("abc\r\n")
            pane.session.setSelection(startCol: 0, startRow: 0, endCol: 2, endRow: 0)

            // Copy-on-select does not clear the selection even with
            // selection-clear-on-copy enabled.
            XCTAssertTrue(SelectionClipboard.copySelectionOnSelect(session: pane.session, config: store.config))
            XCTAssertTrue(pane.session.hasSelection)
            XCTAssertEqual(selectionPasteboardText(), "abc")
            XCTAssertEqual(generalText(), "G0")

            // Explicit copy writes only the system clipboard and then clears.
            let selectionPasteboard = GuiClipboardSupport.pasteboard(for: .selection)!
            selectionPasteboard.clearContents()
            selectionPasteboard.setString("S-sentinel", forType: .string)
            store.performAction("copy_to_clipboard")
            XCTAssertEqual(generalText(), "abc")
            XCTAssertEqual(selectionPasteboardText(), "S-sentinel", "explicit copy must not write the selection pasteboard")
            XCTAssertFalse(pane.session.hasSelection, "selection-clear-on-copy applies to explicit copy")

            // copy_to_clipboard:mixed writes the plain string and HTML flavours
            // to the system clipboard.
            pane.session.setSelection(startCol: 0, startRow: 0, endCol: 2, endRow: 0)
            store.config.selectionClearOnCopy = false
            store.performAction("copy_to_clipboard:mixed")
            XCTAssertEqual(generalText(), "abc")
            XCTAssertNotNil(NSPasteboard.general.string(forType: .html))
        }
    }

    func testPasteFromSelectionReadsSelectionPasteboardNotCurrentSelectionOrGeneral() {
        withPasteboardsRestored {
            var config = GuiConfig()
            config.command = "/bin/cat"
            let (store, root) = makeSelectionStore(config)
            defer {
                for tab in store.tabs { for pane in tab.panes.values { pane.close() } }
                try? FileManager.default.removeItem(at: root)
            }
            let pane = store.focusedPane!
            var pty = Data()
            pane.session.ptyWrite = { pty.append($0) }
            pane.session.feedVT("current-selection\r\n")
            pane.session.setSelection(startCol: 0, startRow: 0, endCol: 6, endRow: 0)

            seedPasteboards(general: "from-clipboard", selection: "from-selection")
            pty.removeAll()
            store.performAction("paste_from_selection")
            XCTAssertEqual(String(decoding: pty, as: UTF8.self), "from-selection")

            // The system clipboard path still reads the general pasteboard.
            pty.removeAll()
            store.performAction("paste_from_clipboard")
            XCTAssertEqual(String(decoding: pty, as: UTF8.self), "from-clipboard")

            // Empty selection pasteboard pastes nothing.
            seedPasteboards(general: "general", selection: nil)
            pty.removeAll()
            store.performAction("paste_from_selection")
            XCTAssertTrue(pty.isEmpty)

            // performable: tracks the selection pasteboard, not the terminal selection.
            XCTAssertFalse(store.canPerformAction("paste_from_selection"))
            seedPasteboards(general: nil, selection: "sel")
            XCTAssertTrue(store.canPerformAction("paste_from_selection"))
            pane.isReadOnly = true
            XCTAssertFalse(store.canPerformAction("paste_from_selection"))
        }
    }

    func testSelectAllActionCopiesPerCopyOnSelect() {
        withPasteboardsRestored {
            seedPasteboards(general: "G0", selection: "S0")

            @MainActor
            func run(mode: CopyOnSelect, clearOnCopy: Bool = false) -> (String?, String?, Bool, Bool) {
                seedPasteboards(general: "G0", selection: "S0")
                var config = GuiConfig()
                config.command = "/bin/cat"
                config.copyOnSelect = mode
                config.selectionClearOnCopy = clearOnCopy
                let (store, root) = makeSelectionStore(config)
                defer {
                    for tab in store.tabs { for pane in tab.panes.values { pane.close() } }
                    try? FileManager.default.removeItem(at: root)
                }
                let pane = store.focusedPane!
                var text = ""
                for i in 0..<20 {
                    text += "all-line-\(i)\r\n"
                }
                pane.session.feedVT("first-line\r\n" + text)
                store.performAction("select_all")
                let hasSelection = pane.session.hasSelection
                let general = generalText()
                let selection = selectionPasteboardText()
                let all = pane.session.copySelection(trimTrailingSpaces: false) ?? ""
                XCTAssertTrue(all.contains("first-line"))
                XCTAssertTrue(all.contains("all-line-19"))
                return (general, selection, hasSelection, true)
            }

            let none = run(mode: .none)
            XCTAssertEqual(none.0, "G0")
            XCTAssertEqual(none.1, "S0")
            XCTAssertTrue(none.2)

            let primary = run(mode: .primary, clearOnCopy: true)
            XCTAssertEqual(primary.0, "G0")
            XCTAssertTrue(primary.1?.contains("first-line") == true)
            XCTAssertTrue(primary.2, "selection-clear-on-copy does not apply to select_all copy-on-select")

            let clipboard = run(mode: .clipboard)
            XCTAssertTrue(clipboard.0?.contains("first-line") == true)
            XCTAssertEqual(clipboard.1, "S0")

            let both = run(mode: .both)
            XCTAssertTrue(both.0?.contains("first-line") == true)
            XCTAssertTrue(both.1?.contains("first-line") == true)
        }
    }

    func testViewDragReleaseCopyOnSelectAcrossModes() {
        withPasteboardsRestored {
            for mode in CopyOnSelect.allCases {
                seedPasteboards(general: "G0", selection: "S0")
                var config = GuiConfig()
                config.copyOnSelect = mode
                config.selectionClearOnCopy = true
                let harness = SelectionViewHarness(config: config, columns: 12, rows: 4)
                defer { harness.close() }
                harness.pane.session.feedVT("0123456789ab\r\n")
                let start = harness.localPoint(col: 0, row: 0, fx: 0.2)
                let end = harness.localPoint(col: 3, row: 0, fx: 0.7)
                harness.down(at: start)
                harness.drag(to: end)
                harness.up(at: end)

                switch mode {
                case .none:
                    XCTAssertEqual(generalText(), "G0", "none")
                    XCTAssertEqual(selectionPasteboardText(), "S0", "none")
                case .primary:
                    XCTAssertEqual(generalText(), "G0", "primary")
                    XCTAssertEqual(selectionPasteboardText(), "0123", "primary")
                case .clipboard:
                    XCTAssertEqual(generalText(), "0123", "clipboard")
                    XCTAssertEqual(selectionPasteboardText(), "S0", "clipboard")
                case .both:
                    XCTAssertEqual(generalText(), "0123", "both")
                    XCTAssertEqual(selectionPasteboardText(), "0123", "both")
                }
                XCTAssertTrue(harness.pane.session.hasSelection, "copy-on-select must not clear \(mode)")
            }
        }
    }

    func testViewDoubleTripleClickCopyOnSelectAndWordChars() {
        withPasteboardsRestored {
            seedPasteboards(general: "G0", selection: "S0")
            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            let harness = SelectionViewHarness(config: config, columns: 24, rows: 4)
            defer { harness.close() }
            harness.pane.session.feedVT("  hello world   \r\nsecond line\r\n")
            let point = harness.localPoint(col: 4, row: 0, fx: 0.5)

            // Double click selects and copies the word on release.
            harness.down(at: point, timestamp: 1.0)
            harness.up(at: point, timestamp: 1.0)
            harness.down(at: point, timestamp: 1.1)
            harness.up(at: point, timestamp: 1.1)
            XCTAssertEqual(generalText(), "hello")
            XCTAssertEqual(harness.pane.session.copySelection(trimTrailingSpaces: false), "hello")

            // Triple click selects and copies the trimmed line.
            harness.down(at: point, timestamp: 1.2)
            XCTAssertEqual(harness.pane.session.copySelection(trimTrailingSpaces: false), "hello world")
            harness.up(at: point, timestamp: 1.2)
            XCTAssertEqual(generalText(), "hello world")

            // Custom selection-word-chars affects the gesture's word boundary.
            var colonConfig = config
            colonConfig.applyText("selection-word-chars = -:\n")
            let colon = SelectionViewHarness(config: colonConfig, columns: 24, rows: 4)
            defer { colon.close() }
            colon.pane.session.feedVT("foo-bar:baz\r\n")
            let bar = colon.localPoint(col: 5, row: 0, fx: 0.5)
            colon.down(at: bar, timestamp: 1.0)
            colon.up(at: bar, timestamp: 1.0)
            colon.down(at: bar, timestamp: 1.1)
            colon.up(at: bar, timestamp: 1.1)
            XCTAssertEqual(generalText(), "bar")
        }
    }

    func testViewSingleClickClearsSelectionWithoutCopying() {
        withPasteboardsRestored {
            seedPasteboards(general: "sentinel", selection: "S0")
            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            let harness = SelectionViewHarness(config: config, columns: 20, rows: 4)
            defer { harness.close() }
            harness.pane.session.feedVT("first line\r\nsecond line\r\n")
            harness.pane.session.setSelection(startCol: 0, startRow: 0, endCol: 4, endRow: 0)
            XCTAssertTrue(harness.pane.session.hasSelection)

            let elsewhere = harness.localPoint(col: 2, row: 1, fx: 0.5)
            harness.down(at: elsewhere, timestamp: 10.0)
            XCTAssertFalse(harness.pane.session.hasSelection)
            harness.up(at: elsewhere, timestamp: 10.0)
            XCTAssertEqual(generalText(), "sentinel", "single click clear must not copy")
            XCTAssertEqual(selectionPasteboardText(), "S0")
        }
    }

    func testViewRectangleSelectionUsesOptionModifier() {
        withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            let harness = SelectionViewHarness(config: config, columns: 20, rows: 4)
            defer { harness.close() }
            harness.pane.session.feedVT("0123456789abcdefghij\r\nabcdefghijklmnopqrst\r\nklmnopqrstuvwxyz0123\r\n")
            let start = harness.localPoint(col: 1, row: 0, fx: 0.2)
            let end = harness.localPoint(col: 3, row: 2, fx: 0.7)
            harness.down(at: start)
            harness.drag(to: end, modifiers: [.option])
            harness.up(at: end, modifiers: [.option])
            XCTAssertEqual(harness.pane.session.copySelection(trimTrailingSpaces: false), "123\nbcd\nlmn")
            XCTAssertEqual(generalText(), "123\nbcd\nlmn")

            // Without Option it is a linear cell selection.
            harness.down(at: start, timestamp: 5.0)
            harness.drag(to: end, timestamp: 5.05)
            harness.up(at: end, timestamp: 5.1)
            let linear = harness.pane.session.copySelection(trimTrailingSpaces: false) ?? ""
            XCTAssertTrue(linear.contains("123456789abcdefghij"))
            XCTAssertTrue(linear.contains("abcdefghijkl"))
        }
    }

    func testViewAutoscrollReleaseCopiesAndStopsTimer() {
        withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            let harness = SelectionViewHarness(config: config, columns: 12, rows: 3)
            defer { harness.close() }
            var text = ""
            for i in 0..<12 {
                text += "line\(String(format: "%02d", i))\r\n"
            }
            harness.pane.session.feedVT(text)
            harness.pane.session.scrollToTop()
            XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), 0)

            let start = harness.localPoint(col: 0, row: 1, fx: 0.2)
            // x reaches the last column, y is below the 3-row surface (60pt).
            let below = NSPoint(x: harness.localPoint(col: 11, row: 2, fx: 0.9).x, y: 70)
            harness.down(at: start)
            harness.drag(to: below)
            XCTAssertTrue(harness.view.isSelectionAutoScrollActive, "drag past bottom starts autoscroll")
            XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), 0)

            harness.view.stepSelectionAutoScroll()
            XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), 1)
            harness.view.stepSelectionAutoScroll()
            XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), 2)
            let selected = harness.pane.session.copySelection(trimTrailingSpaces: false) ?? ""
            XCTAssertTrue(selected.contains("line01"), selected)
            XCTAssertTrue(selected.contains("line03"), selected)

            harness.up(at: below)
            XCTAssertFalse(harness.view.isSelectionAutoScrollActive, "release stops autoscroll")
            XCTAssertEqual(generalText(), selected)
            XCTAssertTrue(harness.pane.session.hasSelection)

            // The timer stays off after release.
            let offsetAfterRelease = Int(harness.pane.session.scrollbarState()?.offset ?? 99)
            harness.view.stepSelectionAutoScroll()
            XCTAssertEqual(Int(harness.pane.session.scrollbarState()?.offset ?? 99), offsetAfterRelease)
        }
    }

    func testViewDeepPressSelectsWordConsumesDragStopsAutoscrollAndCopies() {
        withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            let harness = SelectionViewHarness(config: config, columns: 20, rows: 4)
            defer { harness.close() }
            harness.pane.session.feedVT("hello world\r\nsecond line\r\n")
            let word = harness.localPoint(col: 1, row: 0, fx: 0.2)
            harness.down(at: word, timestamp: 1.0)
            let below = NSPoint(
                x: harness.localPoint(col: 5, row: 3, fx: 0.9).x,
                y: CGFloat(harness.snapshot.rows * 20) + 10
            )
            harness.drag(to: below)
            XCTAssertTrue(harness.view.isSelectionAutoScrollActive)

            // Deep press selects the pressed word and stops the drag/autoscroll.
            harness.view.handleDeepPress()
            XCTAssertFalse(harness.view.isSelectionAutoScrollActive)
            XCTAssertEqual(harness.pane.session.copySelection(trimTrailingSpaces: false), "hello")

            // Further motion does not drag the selection.
            harness.drag(to: harness.localPoint(col: 15, row: 1, fx: 0.5))
            XCTAssertEqual(harness.pane.session.copySelection(trimTrailingSpaces: false), "hello")

            harness.up(at: harness.localPoint(col: 15, row: 1, fx: 0.5))
            XCTAssertEqual(generalText(), "hello")
            XCTAssertTrue(harness.pane.session.hasSelection)
        }
    }

    func testViewDoubleClickLinkSelectsLink() {
        withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            let harness = SelectionViewHarness(config: config, columns: 32, rows: 4)
            defer { harness.close() }
            // An OSC 8 hyperlink resolves through the terminal grid without
            // needing the render worker's row cache.
            harness.pane.session.feedVT(
                "\u{1b}]8;;https://example.com\u{07}https://example.com\u{1b}]8;;\u{07} now\r\n"
            )
            let point = harness.localPoint(col: 8, row: 0, fx: 0.5)
            harness.down(at: point, timestamp: 1.0)
            harness.up(at: point, timestamp: 1.0)
            harness.down(at: point, timestamp: 1.1)
            harness.up(at: point, timestamp: 1.1)
            XCTAssertEqual(generalText(), "https://example.com")
        }
    }

    func testViewScalePaddingAndScrollCoordinateMapping() {
        withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            let harness = SelectionViewHarness(config: config, columns: 12, rows: 4)
            defer { harness.close() }
            // 2x backing scale with non-zero padding in pixels: the view frame
            // is logical points, while gestures work in surface pixels.
            var snap = TerminalRenderSnapshot()
            snap.cellWidthPx = 16
            snap.cellHeightPx = 32
            snap.paddingLeftPx = 10
            snap.paddingTopPx = 14
            snap.paddingBottomPx = 6
            snap.scale = 2
            snap.cols = 12
            snap.rows = 4
            harness.view.testSnapshotOverride = snap
            let size = NSSize(
                width: CGFloat(12 * 16 + 10) / 2,
                height: CGFloat(4 * 32 + 14 + 6) / 2
            )
            harness.window.setContentSize(size)
            harness.view.frame = NSRect(origin: .zero, size: size)
            harness.pane.session.feedVT("0123456789ab\r\ncdefghijklmn\r\n")

            // Logical cell centers computed from pixel geometry / scale.
            func localCell(_ col: Int, _ row: Int, fx: CGFloat) -> NSPoint {
                NSPoint(
                    x: (CGFloat(14 + col * 16) + 16 * fx) / 2,
                    y: (CGFloat(14 + row * 32) + 32 * 0.5) / 2
                )
            }
            let start = localCell(0, 0, fx: 0.2)
            let end = localCell(3, 0, fx: 0.7)
            harness.down(at: start)
            harness.drag(to: end)
            harness.up(at: end)
            XCTAssertEqual(generalText(), "0123")

            // Scrolled viewport: scrolling after press should keep the tracked
            // anchor while the drag lands on the new visible row.
            harness.pane.session.feedVT((0..<12).map { "row\($0)\r\n" }.joined())
            harness.pane.session.scrollToTop()
            harness.view.testSnapshotOverride = snap
            let start2 = localCell(0, 0, fx: 0.2)
            harness.down(at: start2, timestamp: 5.0)
            harness.pane.session.scrollViewport(deltaRows: 3)
            let end2 = localCell(3, 0, fx: 0.7)
            harness.drag(to: end2, timestamp: 5.05, modifiers: [])
            harness.up(at: end2, timestamp: 5.1)
            let selected = harness.pane.session.copySelection(trimTrailingSpaces: false) ?? ""
            XCTAssertTrue(selected.contains("row"), selected)
            XCTAssertTrue(selected.contains("0123"), selected)
        }
    }

    func testViewMiddleClickRoutesPrimaryPasteToSelectionPasteboard() {
        withPasteboardsRestored {
            for (action, expected) in [
                ("primary-paste", "paste_from_selection"),
                ("clipboard-paste", "paste_from_clipboard"),
            ] {
                var config = GuiConfig()
                config.middleClickAction = action
                let harness = SelectionViewHarness(config: config, columns: 20, rows: 6)
                defer { harness.close() }
                let cg = CGEvent(
                    mouseEventSource: nil,
                    mouseType: .otherMouseDown,
                    mouseCursorPosition: .zero,
                    mouseButton: .center
                )!
                let event = NSEvent(cgEvent: cg)!
                XCTAssertEqual(event.buttonNumber, 2)
                harness.view.otherMouseDown(with: event)
                XCTAssertEqual(harness.actions, [expected], action)
            }

            var ignoreConfig = GuiConfig()
            ignoreConfig.middleClickAction = "ignore"
            let ignoreHarness = SelectionViewHarness(config: ignoreConfig, columns: 20, rows: 6)
            defer { ignoreHarness.close() }
            let cg = CGEvent(
                mouseEventSource: nil,
                mouseType: .otherMouseDown,
                mouseCursorPosition: .zero,
                mouseButton: .center
            )!
            ignoreHarness.view.otherMouseDown(with: NSEvent(cgEvent: cg)!)
            XCTAssertTrue(ignoreHarness.actions.isEmpty)
        }
    }

    func testViewAutoscrollTimerStopsOnGestureResetAndPaneChange() {
        withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.copyOnSelect = .clipboard
            let harness = SelectionViewHarness(config: config, columns: 12, rows: 3)
            defer { harness.close() }
            harness.pane.session.feedVT((0..<12).map { "line\(String(format: "%02d", $0))\r\n" }.joined())
            harness.pane.session.scrollToTop()

            let start = harness.localPoint(col: 0, row: 1, fx: 0.2)
            let below = NSPoint(x: harness.localPoint(col: 11, row: 2, fx: 0.9).x, y: 70)
            harness.down(at: start)
            harness.drag(to: below)
            XCTAssertTrue(harness.view.isSelectionAutoScrollActive)

            // A cancelled gesture (for example terminal reset) stops ticks.
            harness.pane.session.resetSelectionGesture()
            harness.view.stepSelectionAutoScroll()
            XCTAssertFalse(harness.view.isSelectionAutoScrollActive)
            let selected = harness.pane.session.copySelection(trimTrailingSpaces: false)
            harness.up(at: below)
            XCTAssertEqual(generalText(), selected)

            // Switching panes also stops the timer and clears the active flag.
            harness.down(at: start, timestamp: 5.0)
            harness.drag(to: below, timestamp: 5.05)
            XCTAssertTrue(harness.view.isSelectionAutoScrollActive)
            let other = TerminalPaneModel(
                config: config,
                theme: selectionTestTheme,
                command: "/bin/cat",
                workingDirectory: "/tmp"
            )
            defer { other.close() }
            harness.view.updateState(pane: other, config: config, tokens: ThemeTokens(light: false, windowLight: false, terminal: selectionTestTheme), isFocused: true)
            XCTAssertFalse(harness.view.isSelectionAutoScrollActive)
        }
    }
}

// MARK: - write_*_file semantics

@MainActor
final class WriteFileActionTests: XCTestCase {
    func testWriteActionParameterParsingMatchesGhostty() {
        XCTAssertEqual(WorkspaceStore.parseWriteAction("copy")?.mode, "copy")
        XCTAssertEqual(WorkspaceStore.parseWriteAction("copy")?.format, "plain")
        XCTAssertEqual(WorkspaceStore.parseWriteAction("copy,html")?.mode, "copy")
        XCTAssertEqual(WorkspaceStore.parseWriteAction("copy,html")?.format, "html")
        XCTAssertEqual(WorkspaceStore.parseWriteAction("paste,vt")?.format, "vt")
        XCTAssertEqual(WorkspaceStore.parseWriteAction("open,plain")?.format, "plain")
        // Ghostty's Binding.zig rejects an empty action/format and extra commas.
        for invalid in ["", ",", "copy,", ",html", "copy,html,extra", "bogus", "copy,plain,vt", "copy,unknown"] {
            XCTAssertNil(WorkspaceStore.parseWriteAction(invalid), invalid)
        }
    }

    func testWriteSelectionFileNoSelectionIsNoOp() {
        withPasteboardsRestored {
            seedPasteboards(general: "G0", selection: "S0")
            var config = GuiConfig()
            config.command = "/bin/cat"
            let (store, root) = makeSelectionStore(config)
            defer {
                for tab in store.tabs { for pane in tab.panes.values { pane.close() } }
                try? FileManager.default.removeItem(at: root)
            }
            let pane = store.focusedPane!
            var pty = Data()
            pane.session.ptyWrite = { pty.append($0) }
            var opened: [URL] = []
            store.openFileURLHandler = { opened.append($0) }
            let before = Set(
                (try? FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path)) ?? []
            )

            for action in [
                "write_selection_file:copy",
                "write_selection_file:paste",
                "write_selection_file:open",
                "write_selection_file:copy,vt",
                "write_selection_file:paste,html",
                "write_selection_file:open,plain",
            ] {
                store.performAction(action)
            }
            XCTAssertEqual(generalText(), "G0")
            XCTAssertEqual(selectionPasteboardText(), "S0")
            XCTAssertTrue(pty.isEmpty)
            XCTAssertTrue(opened.isEmpty)
            let after = Set(
                (try? FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path)) ?? []
            )
            XCTAssertTrue(after.subtracting(before).filter { $0.hasPrefix("gui-write-selection-") }.isEmpty)
        }
    }

    func testWriteSelectionFileModesFormatsContentAndPermissions() throws {
        try withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.command = "/bin/cat"
            let (store, root) = makeSelectionStore(config)
            var createdDirs: [URL] = []
            defer {
                for tab in store.tabs { for pane in tab.panes.values { pane.close() } }
                createdDirs.forEach { try? FileManager.default.removeItem(at: $0) }
                try? FileManager.default.removeItem(at: root)
            }
            let pane = store.focusedPane!
            var pty = Data()
            pane.session.ptyWrite = { pty.append($0) }
            var opened: [URL] = []
            store.openFileURLHandler = { opened.append($0) }
            pane.session.feedVT("\u{1b}[31mred\u{1b}[0m\r\n")
            pane.session.setSelection(startCol: 0, startRow: 0, endCol: 2, endRow: 0)

            func writtenFile(path: String) -> URL {
                let url = URL(fileURLWithPath: path)
                createdDirs.append(url.deletingLastPathComponent())
                return url
            }

            // plain copy: file named selection.txt in a unique 0700 directory,
            // 0600 file, plain text path on the system clipboard.
            store.performAction("write_selection_file:copy,plain")
            let plainPath = generalText()!
            let plainURL = writtenFile(path: plainPath)
            XCTAssertEqual(plainURL.lastPathComponent, "selection.txt")
            XCTAssertTrue(plainURL.deletingLastPathComponent().lastPathComponent.hasPrefix("gui-write-selection-"))
            XCTAssertEqual(try String(contentsOf: plainURL, encoding: .utf8), "red")
            let fileAttrs = try FileManager.default.attributesOfItem(atPath: plainURL.path)
            XCTAssertEqual((fileAttrs[.posixPermissions] as? NSNumber)?.intValue, 0o600)
            let dirAttrs = try FileManager.default.attributesOfItem(atPath: plainURL.deletingLastPathComponent().path)
            XCTAssertEqual((dirAttrs[.posixPermissions] as? NSNumber)?.intValue, 0o700)

            // vt format keeps escape sequences in selection.txt.
            store.performAction("write_selection_file:copy,vt")
            let vtPath = generalText()!
            let vtURL = writtenFile(path: vtPath)
            XCTAssertEqual(vtURL.lastPathComponent, "selection.txt")
            let vt = try String(contentsOf: vtURL, encoding: .utf8)
            XCTAssertTrue(vt.contains("\u{1b}["), vt)
            XCTAssertTrue(vt.contains("red"), vt)

            // html format uses selection.html and contains markup.
            store.performAction("write_selection_file:copy,html")
            let htmlPath = generalText()!
            let htmlURL = writtenFile(path: htmlPath)
            XCTAssertEqual(htmlURL.lastPathComponent, "selection.html")
            let html = try String(contentsOf: htmlURL, encoding: .utf8)
            XCTAssertTrue(html.contains("<"), html)
            XCTAssertTrue(html.contains("red"), html)

            // paste writes the raw path bytes to the PTY without shell quoting.
            pty.removeAll()
            store.performAction("write_selection_file:paste,plain")
            let pasted = String(decoding: pty, as: UTF8.self)
            XCTAssertFalse(pasted.isEmpty)
            XCTAssertFalse(pasted.contains("'"), "Ghostty writes the path raw: \(pasted)")
            XCTAssertFalse(pasted.hasPrefix("\u{1b}[200~"))
            let pasteURL = writtenFile(path: pasted)
            XCTAssertEqual(try String(contentsOf: pasteURL, encoding: .utf8), "red")

            // open hands the written file URL to the system opener.
            store.performAction("write_selection_file:open,html")
            let openURL = try XCTUnwrap(opened.last)
            createdDirs.append(openURL.deletingLastPathComponent())
            XCTAssertEqual(openURL.lastPathComponent, "selection.html")
            XCTAssertTrue(FileManager.default.fileExists(atPath: openURL.path))

            // performable: tracks the live selection.
            XCTAssertTrue(store.canPerformAction("write_selection_file:copy,vt"))
            pane.session.clearSelection()
            XCTAssertFalse(store.canPerformAction("write_selection_file:copy,vt"))
        }
    }

    func testWriteScreenAndScrollbackFilesCoverRangesAndFormats() throws {
        try withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.command = "/bin/cat"
            config.applyText("scrollback-limit = 5000000\n")
            let (store, root) = makeSelectionStore(config)
            var createdDirs: [URL] = []
            defer {
                for tab in store.tabs { for pane in tab.panes.values { pane.close() } }
                createdDirs.forEach { try? FileManager.default.removeItem(at: $0) }
                try? FileManager.default.removeItem(at: root)
            }
            let pane = store.focusedPane!
            var lines = ""
            for i in 0..<40 {
                lines += "scroll line \(i)\r\n"
            }
            pane.session.feedVT(lines)
            let rows = Int(pane.session.rows)

            // screen file covers the full active screen including scrollback.
            store.performAction("write_screen_file:copy,plain")
            let screenPath = try XCTUnwrap(generalText())
            let screenURL = URL(fileURLWithPath: screenPath)
            createdDirs.append(screenURL.deletingLastPathComponent())
            XCTAssertEqual(screenURL.lastPathComponent, "screen.txt")
            let screen = try String(contentsOf: screenURL, encoding: .utf8)
            XCTAssertTrue(screen.contains("scroll line 0"), "screen includes history")
            XCTAssertTrue(screen.contains("scroll line 39"), "screen includes active area")

            // scrollback file covers history only (before the active viewport).
            store.performAction("write_scrollback_file:copy,plain")
            let historyPath = try XCTUnwrap(generalText())
            let historyURL = URL(fileURLWithPath: historyPath)
            createdDirs.append(historyURL.deletingLastPathComponent())
            XCTAssertEqual(historyURL.lastPathComponent, "history.txt")
            let history = try String(contentsOf: historyURL, encoding: .utf8)
            XCTAssertTrue(history.contains("scroll line 0"), "history includes scrollback")
            let expectedHistory = max(0, 40 - rows)
            if expectedHistory > 0 {
                XCTAssertTrue(history.contains("scroll line \(expectedHistory - 1)"))
            }
            XCTAssertFalse(history.contains("scroll line 39"), "history excludes the active area")

            // VT and HTML variants use the requested formatter and extension.
            pane.session.setSelection(startCol: 0, startRow: 0, endCol: 5, endRow: 0)
            store.performAction("write_selection_file:copy,vt")
            let vtURL = URL(fileURLWithPath: try XCTUnwrap(generalText()))
            createdDirs.append(vtURL.deletingLastPathComponent())
            XCTAssertEqual(vtURL.lastPathComponent, "selection.txt")
            XCTAssertFalse(try String(contentsOf: vtURL, encoding: .utf8).isEmpty)

            store.performAction("write_screen_file:copy,html")
            let htmlURL = URL(fileURLWithPath: try XCTUnwrap(generalText()))
            createdDirs.append(htmlURL.deletingLastPathComponent())
            XCTAssertEqual(htmlURL.lastPathComponent, "screen.html")
            let html = try String(contentsOf: htmlURL, encoding: .utf8)
            XCTAssertTrue(html.contains("<"), html)
            XCTAssertTrue(html.contains("scroll line 39"), html)
        }
    }

    func testWriteScrollbackFileNoHistoryAndAlternateScreenAreNoOps() {
        withPasteboardsRestored {
            seedPasteboards(general: "G0", selection: "S0")
            var config = GuiConfig()
            config.command = "/bin/cat"
            let (store, root) = makeSelectionStore(config)
            defer {
                for tab in store.tabs { for pane in tab.panes.values { pane.close() } }
                try? FileManager.default.removeItem(at: root)
            }
            let pane = store.focusedPane!
            var pty = Data()
            pane.session.ptyWrite = { pty.append($0) }
            var opened: [URL] = []
            store.openFileURLHandler = { opened.append($0) }
            let before = Set(
                (try? FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path)) ?? []
            )

            // No scrollback yet: nothing is created or written anywhere.
            store.performAction("write_scrollback_file:copy")
            store.performAction("write_scrollback_file:paste")
            store.performAction("write_scrollback_file:open")
            XCTAssertEqual(generalText(), "G0")
            XCTAssertEqual(selectionPasteboardText(), "S0")
            XCTAssertTrue(pty.isEmpty)
            XCTAssertTrue(opened.isEmpty)

            // With scrollback present, entering the alternate screen makes the
            // history action a no-op again.
            pane.session.feedVT((0..<30).map { "line \($0)\r\n" }.joined())
            pane.session.feedVT("\u{1b}[?1049h")
            store.performAction("write_scrollback_file:copy")
            store.performAction("write_scrollback_file:paste,vt")
            store.performAction("write_scrollback_file:open,html")
            XCTAssertEqual(generalText(), "G0")
            XCTAssertTrue(pty.isEmpty)
            XCTAssertTrue(opened.isEmpty)
            let after = Set(
                (try? FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path)) ?? []
            )
            XCTAssertTrue(after.subtracting(before).filter { $0.hasPrefix("gui-write-history-") }.isEmpty)
        }
    }

    func testWriteScreenVTAndSelectionPasteOpenModes() throws {
        try withPasteboardsRestored {
            seedPasteboards(general: nil, selection: nil)
            var config = GuiConfig()
            config.command = "/bin/cat"
            let (store, root) = makeSelectionStore(config)
            var createdDirs: [URL] = []
            defer {
                for tab in store.tabs { for pane in tab.panes.values { pane.close() } }
                createdDirs.forEach { try? FileManager.default.removeItem(at: $0) }
                try? FileManager.default.removeItem(at: root)
            }
            let pane = store.focusedPane!
            var pty = Data()
            pane.session.ptyWrite = { pty.append($0) }
            var opened: [URL] = []
            store.openFileURLHandler = { opened.append($0) }
            pane.session.feedVT("\u{1b}[31mhello\u{1b}[0m\r\n")
            pane.session.setSelection(startCol: 0, startRow: 0, endCol: 4, endRow: 0)

            store.performAction("write_screen_file:copy,vt")
            let vtURL = URL(fileURLWithPath: try XCTUnwrap(generalText()))
            createdDirs.append(vtURL.deletingLastPathComponent())
            XCTAssertEqual(vtURL.lastPathComponent, "screen.txt")
            let vt = try String(contentsOf: vtURL, encoding: .utf8)
            XCTAssertTrue(vt.contains("\u{1b}["), vt)
            XCTAssertTrue(vt.contains("hello"), vt)

            pty.removeAll()
            store.performAction("write_selection_file:paste,vt")
            let pasted = String(decoding: pty, as: UTF8.self)
            let pasteURL = URL(fileURLWithPath: pasted)
            createdDirs.append(pasteURL.deletingLastPathComponent())
            XCTAssertEqual(pasteURL.lastPathComponent, "selection.txt")
            XCTAssertTrue(try String(contentsOf: pasteURL, encoding: .utf8).contains("\u{1b}["))

            store.performAction("write_selection_file:open,plain")
            let openURL = try XCTUnwrap(opened.last)
            createdDirs.append(openURL.deletingLastPathComponent())
            XCTAssertEqual(openURL.lastPathComponent, "selection.txt")
            XCTAssertEqual(try String(contentsOf: openURL, encoding: .utf8), "hello")

            // Keybind and palette paths use the same canonical action string.
            XCTAssertEqual(
                selectionTestConfig("keybind = ctrl+shift+3=write_selection_file:copy,vt\n")
                    .keybinds.leaf(at: "ctrl+shift+3")?.actions.first?.canonical,
                "write_selection_file:copy,vt"
            )
            let paletteIDs = Set(ActionCatalog.all(strings: Strings(language: .en)).map(\.id))
            for id in [
                "write_screen_file:copy", "write_screen_file:paste", "write_screen_file:open",
                "write_scrollback_file:copy", "write_scrollback_file:paste", "write_scrollback_file:open",
                "write_selection_file:copy", "write_selection_file:paste", "write_selection_file:open",
            ] {
                XCTAssertTrue(paletteIDs.contains(id), id)
            }
        }
    }
}
