import AppKit
import CoreText
import GuiCoreFFI
import XCTest
@testable import Gui

private let testDefaultBg = Rgb(11, 13, 17)
private let testDefaultFg = Rgb(230, 232, 235)

private func testCell(
    fg: Rgb = testDefaultFg,
    bg: Rgb? = nil,
    bold: Bool = false,
    selected: Bool = false,
    fgExplicit: Bool = false,
    inverse: Bool = false
) -> TerminalCell {
    TerminalCell(
        text: "x",
        col: 0,
        width: 1,
        fg: fg,
        bg: bg,
        underlineColor: nil,
        bold: bold,
        italic: false,
        faint: false,
        strikethrough: false,
        overline: false,
        invisible: false,
        underlineStyle: 0,
        selected: selected,
        fgExplicit: fgExplicit,
        inverse: inverse
    )
}

private func unpackPackedColor(_ packed: UInt32) -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
    (
        UInt8(packed & 0xFF),
        UInt8((packed >> 8) & 0xFF),
        UInt8((packed >> 16) & 0xFF),
        UInt8((packed >> 24) & 0xFF)
    )
}

private func testTokens() -> ThemeTokens {
    ThemeTokens(light: false, windowLight: false, terminal: .createDesign(light: false))
}

final class SearchHighlightAndOpacityTests: XCTestCase {
    func testSearchColorConfigDefaultsAndParsing() {
        let defaults = GuiConfig()
        XCTAssertEqual(defaults.searchForeground, .color(Rgb(0x00, 0x00, 0x00)))
        XCTAssertEqual(defaults.searchBackground, .color(Rgb(0xFF, 0xE0, 0x82)))
        XCTAssertEqual(defaults.searchSelectedForeground, .color(Rgb(0x00, 0x00, 0x00)))
        XCTAssertEqual(defaults.searchSelectedBackground, .color(Rgb(0xF2, 0xA5, 0x7E)))

        XCTAssertEqual(TerminalColorChoice.parse("cell-foreground"), .cellForeground)
        XCTAssertEqual(TerminalColorChoice.parse("Cell-Background"), .cellBackground)
        XCTAssertEqual(TerminalColorChoice.parse("#102030"), .color(Rgb(0x10, 0x20, 0x30)))
        XCTAssertNil(TerminalColorChoice.parse("not-a-color"))

        var config = GuiConfig()
        config.applyText("""
        search-foreground = #102030
        search-background = cell-foreground
        search-selected-foreground = cell-background
        search-selected-background = #FF0080
        """)
        XCTAssertEqual(config.searchForeground, .color(Rgb(0x10, 0x20, 0x30)))
        XCTAssertEqual(config.searchBackground, .cellForeground)
        XCTAssertEqual(config.searchSelectedForeground, .cellBackground)
        XCTAssertEqual(config.searchSelectedBackground, .color(Rgb(0xFF, 0x00, 0x80)))

        config.applyText("search-foreground = bogus")
        XCTAssertEqual(config.searchForeground, .color(Rgb(0x10, 0x20, 0x30)))
    }

    @MainActor
    func testRealSearchHighlightsSeparateSelectedMatch() throws {
        let session = GhosttySession(cols: 30, rows: 6, theme: .createDesign(light: false))
        defer { session.close() }
        session.feedVT("alpha beta alpha\r\n")

        let initial = session.updateSearch(needle: "alpha")
        XCTAssertEqual(initial.total, 2)
        XCTAssertEqual(initial.selectedIndex, 0)

        let frame = session.extractFrame()
        let firstOccurrence = Set(0..<5)
        let secondOccurrence = Set(11..<16)
        let allOccurrences = firstOccurrence.union(secondOccurrence)
        let matchColumns = Set(frame.searchMatchCells.filter { $0 / 65536 == 0 }.map { $0 % 65536 })
        let activeColumns = Set(frame.activeSearchCells.filter { $0 / 65536 == 0 }.map { $0 % 65536 })
        XCTAssertTrue(matchColumns.isSuperset(of: allOccurrences))
        XCTAssertFalse(activeColumns.isEmpty)
        XCTAssertTrue(activeColumns.isSubset(of: allOccurrences))
        XCTAssertTrue(activeColumns == firstOccurrence || activeColumns == secondOccurrence)
        XCTAssertTrue(frame.activeSearchCells.isSubset(of: frame.searchMatchCells))

        let next = session.searchNext()
        XCTAssertEqual(next.selectedIndex, 1)
        let moved = session.extractFrame()
        let movedActive = Set(moved.activeSearchCells.filter { $0 / 65536 == 0 }.map { $0 % 65536 })
        XCTAssertFalse(movedActive.isEmpty)
        XCTAssertTrue(movedActive.isSubset(of: allOccurrences))
        XCTAssertNotEqual(movedActive, activeColumns)

        let previous = session.searchPrevious()
        XCTAssertEqual(previous.selectedIndex, 0)
        let cleared = session.updateSearch(needle: "")
        XCTAssertNil(cleared.selectedIndex)
        XCTAssertEqual(cleared.total, 0)
        let empty = session.extractFrame()
        XCTAssertTrue(empty.searchMatchCells.isEmpty)
        XCTAssertTrue(empty.activeSearchCells.isEmpty)
    }

    func testSearchForegroundPrecedenceMatchesGhostty() {
        var config = GuiConfig()
        config.searchForeground = .color(Rgb(255, 0, 0))
        config.searchSelectedForeground = .color(Rgb(0, 255, 0))
        let cell = testCell(fg: Rgb(200, 200, 200))
        let selectionFg = Rgb(0, 0, 255)
        let cursorFg = Rgb(255, 255, 0)

        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: cell,
                search: .selectedMatch,
                selectionForeground: selectionFg,
                isBlockCursor: true,
                blockCursorForeground: cursorFg,
                defaultBg: testDefaultBg,
                config: config
            ),
            cursorFg
        )
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: testCell(selected: true),
                search: .selectedMatch,
                selectionForeground: selectionFg,
                isBlockCursor: false,
                blockCursorForeground: cursorFg,
                defaultBg: testDefaultBg,
                config: config
            ),
            selectionFg
        )
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: cell,
                search: .selectedMatch,
                selectionForeground: selectionFg,
                isBlockCursor: false,
                blockCursorForeground: cursorFg,
                defaultBg: testDefaultBg,
                config: config
            ),
            Rgb(0, 255, 0)
        )
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: cell,
                search: .match,
                selectionForeground: selectionFg,
                isBlockCursor: false,
                blockCursorForeground: cursorFg,
                defaultBg: testDefaultBg,
                config: config
            ),
            Rgb(255, 0, 0)
        )
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: cell,
                search: .none,
                selectionForeground: selectionFg,
                isBlockCursor: false,
                blockCursorForeground: cursorFg,
                defaultBg: testDefaultBg,
                config: config
            ),
            Rgb(200, 200, 200)
        )
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: testCell(selected: true),
                search: .none,
                selectionForeground: nil,
                isBlockCursor: false,
                blockCursorForeground: cursorFg,
                defaultBg: testDefaultBg,
                config: config
            ),
            testDefaultFg
        )
    }

    func testSearchCellColorChoicesWithInverseCellModel() throws {
        let cellFg = Rgb(200, 200, 200)
        let cellBg = Rgb(20, 40, 60)

        var fgChoice = GuiConfig()
        fgChoice.searchForeground = .cellForeground
        fgChoice.searchSelectedForeground = .cellBackground
        var bgChoice = GuiConfig()
        bgChoice.searchBackground = .cellForeground
        bgChoice.searchSelectedBackground = .cellBackground

        let plain = testCell(fg: cellFg, bg: cellBg)
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: plain,
                search: .match,
                selectionForeground: nil,
                isBlockCursor: false,
                blockCursorForeground: Rgb(1, 2, 3),
                defaultBg: testDefaultBg,
                config: fgChoice
            ),
            cellFg
        )
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: plain,
                search: .selectedMatch,
                selectionForeground: nil,
                isBlockCursor: false,
                blockCursorForeground: Rgb(1, 2, 3),
                defaultBg: testDefaultBg,
                config: fgChoice
            ),
            cellBg
        )
        let plainMatchBg = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: plain,
            defaultBg: testDefaultBg,
            search: .match,
            selectionOverlay: nil,
            accent: Rgba(255, 1, 2, 3),
            config: bgChoice
        ))
        XCTAssertEqual(unpackPackedColor(plainMatchBg).r, cellFg.r)
        XCTAssertEqual(unpackPackedColor(plainMatchBg).g, cellFg.g)
        XCTAssertEqual(unpackPackedColor(plainMatchBg).b, cellFg.b)
        let plainSelectedBg = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: plain,
            defaultBg: testDefaultBg,
            search: .selectedMatch,
            selectionOverlay: nil,
            accent: Rgba(255, 1, 2, 3),
            config: bgChoice
        ))
        XCTAssertEqual(unpackPackedColor(plainSelectedBg).r, cellBg.r)
        XCTAssertEqual(unpackPackedColor(plainSelectedBg).g, cellBg.g)
        XCTAssertEqual(unpackPackedColor(plainSelectedBg).b, cellBg.b)

        // No explicit background resolves cell-background to the default background.
        let noBg = testCell(fg: cellFg, bg: nil)
        let defaultBgFill = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: noBg,
            defaultBg: testDefaultBg,
            search: .selectedMatch,
            selectionOverlay: nil,
            accent: Rgba(255, 1, 2, 3),
            config: bgChoice
        ))
        XCTAssertEqual(unpackPackedColor(defaultBgFill).r, testDefaultBg.r)
        XCTAssertEqual(unpackPackedColor(defaultBgFill).g, testDefaultBg.g)
        XCTAssertEqual(unpackPackedColor(defaultBgFill).b, testDefaultBg.b)

        // A real inverse cell: SGR 7 swaps fg/bg in the GhosttySession cell
        // model, so raw fg=red and raw bg=blue become cell.fg=blue, cell.bg=red.
        let session = GhosttySession(cols: 10, rows: 2, theme: .createDesign(light: false))
        defer { session.close() }
        session.feedVT("\u{1B}[7;38;2;255;0;0;48;2;0;0;255mX")
        let cells = session.extractFrame().cellsByRow.first ?? []
        let inverseCell = try XCTUnwrap(cells.first(where: { $0.text == "X" }))
        XCTAssertTrue(inverseCell.inverse)
        XCTAssertEqual(inverseCell.fg, Rgb(0, 0, 255))
        XCTAssertEqual(inverseCell.bg, Rgb(255, 0, 0))

        // Ghostty: inverse + cell-foreground uses final_bg (raw bg = blue),
        // inverse + cell-background uses fg_style (raw fg = red).
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: inverseCell,
                search: .match,
                selectionForeground: nil,
                isBlockCursor: false,
                blockCursorForeground: Rgb(1, 2, 3),
                defaultBg: testDefaultBg,
                config: fgChoice
            ),
            Rgb(0, 0, 255)
        )
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: inverseCell,
                search: .selectedMatch,
                selectionForeground: nil,
                isBlockCursor: false,
                blockCursorForeground: Rgb(1, 2, 3),
                defaultBg: testDefaultBg,
                config: fgChoice
            ),
            Rgb(255, 0, 0)
        )
        let inverseMatchBg = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: inverseCell,
            defaultBg: testDefaultBg,
            search: .match,
            selectionOverlay: nil,
            accent: Rgba(255, 1, 2, 3),
            config: bgChoice
        ))
        XCTAssertEqual(unpackPackedColor(inverseMatchBg).r, 0)
        XCTAssertEqual(unpackPackedColor(inverseMatchBg).g, 0)
        XCTAssertEqual(unpackPackedColor(inverseMatchBg).b, 255)
        let inverseSelectedBg = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: inverseCell,
            defaultBg: testDefaultBg,
            search: .selectedMatch,
            selectionOverlay: nil,
            accent: Rgba(255, 1, 2, 3),
            config: bgChoice
        ))
        XCTAssertEqual(unpackPackedColor(inverseSelectedBg).r, 255)
        XCTAssertEqual(unpackPackedColor(inverseSelectedBg).g, 0)
        XCTAssertEqual(unpackPackedColor(inverseSelectedBg).b, 0)
    }

    func testBoldColorFollowsGhosttyForegroundPrecedence() {
        var config = GuiConfig()
        config.boldColor = Rgb(255, 255, 0)
        config.searchForeground = .color(Rgb(255, 0, 0))

        let boldDefault = testCell(fg: testDefaultFg, bold: true, fgExplicit: false)
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: boldDefault,
                search: .none,
                selectionForeground: nil,
                isBlockCursor: false,
                blockCursorForeground: Rgb(1, 2, 3),
                defaultBg: testDefaultBg,
                config: config
            ),
            Rgb(255, 255, 0)
        )
        // An explicit search color wins over bold-color.
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: boldDefault,
                search: .match,
                selectionForeground: nil,
                isBlockCursor: false,
                blockCursorForeground: Rgb(1, 2, 3),
                defaultBg: testDefaultBg,
                config: config
            ),
            Rgb(255, 0, 0)
        )

        // Inverse bold cell with default raw fg: normal foreground is final_bg
        // (the raw background), not bold-color.
        let inverseBold = testCell(
            fg: Rgb(0, 0, 255),
            bg: testDefaultFg,
            bold: true,
            fgExplicit: false,
            inverse: true
        )
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: inverseBold,
                search: .none,
                selectionForeground: nil,
                isBlockCursor: false,
                blockCursorForeground: Rgb(1, 2, 3),
                defaultBg: testDefaultBg,
                config: config
            ),
            Rgb(0, 0, 255)
        )
        // cell-background on an inverse cell is fg_style, which includes bold-color.
        var cellBgConfig = config
        cellBgConfig.searchForeground = .cellBackground
        XCTAssertEqual(
            TerminalRenderer.resolveForeground(
                cell: inverseBold,
                search: .match,
                selectionForeground: nil,
                isBlockCursor: false,
                blockCursorForeground: Rgb(1, 2, 3),
                defaultBg: testDefaultBg,
                config: cellBgConfig
            ),
            Rgb(255, 255, 0)
        )
    }

    func testSearchBackgroundPrecedenceAndSelection() throws {
        var config = GuiConfig()
        config.searchBackground = .color(Rgb(255, 128, 0))
        config.searchSelectedBackground = .color(Rgb(0, 192, 255))
        let selectionOverlay = Rgb(80, 40, 120)
        let accent = Rgba(255, 1, 2, 3)

        let selectedBg = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: testCell(selected: true),
            defaultBg: testDefaultBg,
            search: .selectedMatch,
            selectionOverlay: selectionOverlay,
            accent: accent,
            config: config
        ))
        let sel = unpackPackedColor(selectedBg)
        XCTAssertEqual(sel.r, selectionOverlay.r)
        XCTAssertEqual(sel.g, selectionOverlay.g)
        XCTAssertEqual(sel.b, selectionOverlay.b)
        XCTAssertEqual(sel.a, 255)

        let activeBg = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: testCell(),
            defaultBg: testDefaultBg,
            search: .selectedMatch,
            selectionOverlay: selectionOverlay,
            accent: accent,
            config: config
        ))
        let active = unpackPackedColor(activeBg)
        XCTAssertEqual(active.r, 0)
        XCTAssertEqual(active.g, 192)
        XCTAssertEqual(active.b, 255)
        XCTAssertEqual(active.a, 255)

        let matchBg = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: testCell(),
            defaultBg: testDefaultBg,
            search: .match,
            selectionOverlay: selectionOverlay,
            accent: accent,
            config: config
        ))
        let match = unpackPackedColor(matchBg)
        XCTAssertEqual(match.r, 255)
        XCTAssertEqual(match.g, 128)
        XCTAssertEqual(match.b, 0)
        XCTAssertEqual(match.a, 255)
    }

    func testBackgroundOpacityCellsConfigAndComposition() throws {
        var defaults = GuiConfig()
        XCTAssertFalse(defaults.backgroundOpacityCells)
        defaults.applyText("background-opacity-cells = true")
        XCTAssertTrue(defaults.backgroundOpacityCells)
        defaults.applyText("background-opacity-cells = false")
        XCTAssertFalse(defaults.backgroundOpacityCells)

        var config = GuiConfig()
        config.backgroundOpacity = 0.5
        let explicit = testCell(bg: Rgb(200, 10, 20))
        let accent = Rgba(255, 1, 2, 3)

        config.backgroundOpacityCells = true
        let translucent = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: explicit,
            defaultBg: testDefaultBg,
            search: .none,
            selectionOverlay: Rgb(80, 40, 120),
            accent: accent,
            config: config
        ))
        let translucentColor = unpackPackedColor(translucent)
        XCTAssertEqual(translucentColor.r, 200)
        XCTAssertEqual(translucentColor.g, 10)
        XCTAssertEqual(translucentColor.b, 20)
        XCTAssertLessThanOrEqual(abs(Int(translucentColor.a) - 128), 1)

        config.backgroundOpacityCells = false
        let opaque = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: explicit,
            defaultBg: testDefaultBg,
            search: .none,
            selectionOverlay: Rgb(80, 40, 120),
            accent: accent,
            config: config
        ))
        XCTAssertEqual(unpackPackedColor(opaque).a, 255)

        config.backgroundOpacityCells = true
        XCTAssertNil(TerminalRenderer.composeBackground(
            cell: testCell(bg: nil),
            defaultBg: testDefaultBg,
            search: .none,
            selectionOverlay: Rgb(80, 40, 120),
            accent: accent,
            config: config
        ))

        // Selection, search highlights and inverse cells stay opaque.
        let selected = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: testCell(bg: Rgb(200, 10, 20), selected: true),
            defaultBg: testDefaultBg,
            search: .selectedMatch,
            selectionOverlay: Rgb(80, 40, 120),
            accent: accent,
            config: config
        ))
        XCTAssertEqual(unpackPackedColor(selected).a, 255)
        let match = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: explicit,
            defaultBg: testDefaultBg,
            search: .match,
            selectionOverlay: Rgb(80, 40, 120),
            accent: accent,
            config: config
        ))
        XCTAssertEqual(unpackPackedColor(match).a, 255)
        let selectedMatch = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: explicit,
            defaultBg: testDefaultBg,
            search: .selectedMatch,
            selectionOverlay: Rgb(80, 40, 120),
            accent: accent,
            config: config
        ))
        XCTAssertEqual(unpackPackedColor(selectedMatch).a, 255)
        let inverse = try XCTUnwrap(TerminalRenderer.composeBackground(
            cell: testCell(fg: testDefaultBg, bg: Rgb(200, 10, 20), inverse: true),
            defaultBg: testDefaultBg,
            search: .none,
            selectionOverlay: Rgb(80, 40, 120),
            accent: accent,
            config: config
        ))
        let inverseColor = unpackPackedColor(inverse)
        XCTAssertEqual(inverseColor.a, 255)
        XCTAssertEqual(inverseColor.r, 200)
        XCTAssertEqual(inverseColor.g, 10)
        XCTAssertEqual(inverseColor.b, 20)
    }

    func testSearchAndOpacityChangesEnterStyleHash() {
        let tokens = testTokens()
        var base = GuiConfig()
        let baseHash = TerminalRenderer.styleHash(config: base, tokens: tokens)
        XCTAssertEqual(baseHash, TerminalRenderer.styleHash(config: base, tokens: tokens))

        var changed = base
        changed.searchForeground = .color(Rgb(1, 2, 3))
        XCTAssertNotEqual(TerminalRenderer.styleHash(config: changed, tokens: tokens), baseHash)
        changed = base
        changed.searchBackground = .color(Rgb(4, 5, 6))
        XCTAssertNotEqual(TerminalRenderer.styleHash(config: changed, tokens: tokens), baseHash)
        changed = base
        changed.searchSelectedForeground = .color(Rgb(7, 8, 9))
        XCTAssertNotEqual(TerminalRenderer.styleHash(config: changed, tokens: tokens), baseHash)
        changed = base
        changed.searchSelectedBackground = .cellBackground
        XCTAssertNotEqual(TerminalRenderer.styleHash(config: changed, tokens: tokens), baseHash)
        changed = base
        changed.backgroundOpacityCells = true
        XCTAssertNotEqual(TerminalRenderer.styleHash(config: changed, tokens: tokens), baseHash)
    }
}

final class BoxThicknessAndEmojiTests: XCTestCase {
    func testAdjustBoxThicknessConfigParsing() {
        var config = GuiConfig()
        XCTAssertEqual(config.adjustBoxThickness, .zero)
        config.applyText("adjust-box-thickness = 3")
        XCTAssertEqual(config.adjustBoxThickness, MetricAdjust(isPercent: false, amount: 3))
        config.applyText("adjust-box-thickness = 200%")
        XCTAssertEqual(config.adjustBoxThickness, MetricAdjust(isPercent: true, amount: 200))
        config.applyText("adjust-box-thickness = nope")
        XCTAssertEqual(config.adjustBoxThickness, MetricAdjust(isPercent: true, amount: 200))
    }

    func testAdjustBoxThicknessFollowsGhosttyMetricModifier() throws {
        let baseConfig = GuiConfig()
        let baseFonts = TerminalFontSet(config: baseConfig, fontSize: 13, scale: 2)
        let rawUnderline = CTFontGetUnderlineThickness(baseFonts.regular)
        let xHeight = CTFontGetXHeight(baseFonts.regular)
        let exHeight = xHeight > 0 ? xHeight : 0.75 * baseFonts.capHeight
        let ghosttyBase = max(1, Int(ceil(rawUnderline > 0 ? rawUnderline : 0.15 * exHeight)))
        XCTAssertEqual(baseFonts.boxThickness, ghosttyBase)
        XCTAssertEqual(baseFonts.spriteFace.metrics.boxThickness, ghosttyBase)

        var pxConfig = baseConfig
        pxConfig.applyText("adjust-box-thickness = 3")
        let pxFonts = TerminalFontSet(config: pxConfig, fontSize: 13, scale: 2)
        XCTAssertEqual(pxFonts.boxThickness, ghosttyBase + 3)
        XCTAssertEqual(pxFonts.spriteFace.metrics.boxThickness, ghosttyBase + 3)

        var pctConfig = baseConfig
        pctConfig.applyText("adjust-box-thickness = 200%")
        let pctFonts = TerminalFontSet(config: pctConfig, fontSize: 13, scale: 2)
        let expectedPercent = Int(round(Double(ghosttyBase) * 3.0))
        XCTAssertEqual(pctFonts.boxThickness, expectedPercent)
        XCTAssertEqual(pctFonts.spriteFace.metrics.boxThickness, expectedPercent)

        var negativeConfig = baseConfig
        negativeConfig.applyText("adjust-box-thickness = -50%")
        let negativeFonts = TerminalFontSet(config: negativeConfig, fontSize: 13, scale: 2)
        XCTAssertEqual(negativeFonts.boxThickness, max(1, Int(round(Double(ghosttyBase) * 0.5))))

        let baseSignature = TerminalFontSet.signature(config: baseConfig, fontSize: 13, scale: 2)
        let pxSignature = TerminalFontSet.signature(config: pxConfig, fontSize: 13, scale: 2)
        let pctSignature = TerminalFontSet.signature(config: pctConfig, fontSize: 13, scale: 2)
        XCTAssertNotEqual(baseSignature, pxSignature)
        XCTAssertNotEqual(baseSignature, pctSignature)
        XCTAssertNotEqual(pxSignature, pctSignature)
        XCTAssertEqual(pxSignature, TerminalFontSet.signature(config: pxConfig, fontSize: 13, scale: 2))

        let baselineBox = try XCTUnwrap(baseFonts.spriteFace.render(codepoint: 0x2500, widthCells: 1))
        let thickBox = try XCTUnwrap(pctFonts.spriteFace.render(codepoint: 0x2500, widthCells: 1))
        let baselinePixels = baselineBox.pixels.filter { $0 != 0 }.count
        let thickPixels = thickBox.pixels.filter { $0 != 0 }.count
        XCTAssertGreaterThan(baselinePixels, 0)
        XCTAssertGreaterThan(thickPixels, baselinePixels * 2)
    }

    func testEmojiConstraintMatchesGhosttySharedGrid() {
        XCTAssertEqual(
            TerminalTextShaper.emojiConstraint,
            NerdFontConstraint(
                size: .cover,
                alignVertical: .center,
                alignHorizontal: .center,
                padLeft: 0.025,
                padRight: 0.025
            )
        )
        XCTAssertEqual(TerminalTextShaper.emojiConstraint.padTop, 0)
        XCTAssertEqual(TerminalTextShaper.emojiConstraint.padBottom, 0)
        XCTAssertEqual(TerminalTextShaper.emojiConstraint.maxConstraintWidth, 2)
    }

    func testColorEmojiRasterFollowsCoverConstraintAndPadding() throws {
        let fonts = TerminalFontSet(config: GuiConfig(), fontSize: 13, scale: 2)
        let shaper = TerminalTextShaper(fonts: fonts)
        let shaped = shaper.shape(
            cells: [TerminalShapeCell(col: 0, text: "😀", width: 2)],
            variant: .regular
        )
        XCTAssertEqual(shaped.count, 1)
        XCTAssertTrue(shaped[0].isColor)
        let shapedGlyph = shaped[0]
        let font = try XCTUnwrap(shaper.ctFont(forID: shapedGlyph.fontID))
        XCTAssertTrue(CTFontGetSymbolicTraits(font).contains(.traitColorGlyphs))
        var glyph = shapedGlyph.glyphID
        let raw = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)
        XCTAssertGreaterThan(raw.width, 0)
        XCTAssertGreaterThan(raw.height, 0)

        let wide = try XCTUnwrap(shaper.rasterGlyph(
            fontID: shapedGlyph.fontID,
            glyphID: shapedGlyph.glyphID,
            icon: shapedGlyph.isIcon,
            codepoint: shapedGlyph.codepoint,
            widthCells: 2
        ))
        XCTAssertFalse(wide.empty)
        XCTAssertEqual(wide.atlas, 1)

        let faceWidth = Double(fonts.faceWidth)
        let faceHeight = Double(fonts.faceHeight)
        let targetWidth = (2.0 - 0.05) * faceWidth
        let targetHeight = faceHeight
        let factor = min(targetWidth / Double(raw.width), targetHeight / Double(raw.height))
        let expectedWidth = Double(raw.width) * factor
        let expectedHeight = Double(raw.height) * factor

        // The color raster pads the bitmap by 1px per side.
        XCTAssertLessThanOrEqual(Double(wide.width), ceil(targetWidth) + 3)
        XCTAssertLessThanOrEqual(Double(wide.height), ceil(targetHeight) + 3)
        XCTAssertEqual(Double(wide.width - 2), expectedWidth, accuracy: 2.5)
        XCTAssertEqual(Double(wide.height - 2), expectedHeight, accuracy: 2.5)
        XCTAssertEqual(
            Double(wide.width - 2) / Double(wide.height - 2),
            Double(raw.width) / Double(raw.height),
            accuracy: 0.05
        )
        // Ghostty cover scales the 1em emoji up to faceHeight, so this is
        // visibly larger than the raw glyph.
        XCTAssertGreaterThan(Double(wide.height - 2), Double(raw.height) + 1)

        XCTAssertEqual(
            CGFloat(wide.left) + CGFloat(wide.width) / 2,
            fonts.cellWidth,
            accuracy: 2
        )
        let faceCenterFromTop = fonts.cellHeight
            - (fonts.cellBaseline - (fonts.descent + fonts.leading / 2) + fonts.faceHeight / 2)
        XCTAssertEqual(
            fonts.baselineFromTop + CGFloat(wide.top) + CGFloat(wide.height) / 2,
            faceCenterFromTop,
            accuracy: 2
        )
        // The side padding keeps the glyph from touching the 2-cell edges.
        XCTAssertGreaterThanOrEqual(Double(wide.left) + 1.0, -0.5)
        XCTAssertLessThanOrEqual(Double(wide.left + wide.width) - 1.0, Double(2 * fonts.cellWidth) + 0.5)

        // A single-cell emoji constraint is width-limited and clearly smaller
        // than the unconstrained glyph.
        let narrow = try XCTUnwrap(shaper.rasterGlyph(
            fontID: shapedGlyph.fontID,
            glyphID: shapedGlyph.glyphID,
            icon: shapedGlyph.isIcon,
            codepoint: shapedGlyph.codepoint,
            widthCells: 1
        ))
        let narrowTargetWidth = (1.0 - 0.05) * faceWidth
        let narrowFactor = min(narrowTargetWidth / Double(raw.width), faceHeight / Double(raw.height))
        XCTAssertEqual(
            Double(narrow.width - 2),
            Double(raw.width) * narrowFactor,
            accuracy: 2.5
        )
        XCTAssertLessThan(Double(narrow.width - 2), Double(raw.width) * 0.7)
        XCTAssertLessThan(Double(narrow.height - 2), Double(raw.height) * 0.7)
        XCTAssertEqual(
            CGFloat(narrow.left) + CGFloat(narrow.width) / 2,
            fonts.cellWidth / 2,
            accuracy: 2
        )
    }
}

private extension GhosttyTerminalScrollbar {
    var testIsAtBottom: Bool {
        let total = Int(total)
        let len = Int(len)
        let offset = Int(offset)
        return total <= len || offset + len >= total
    }
}

final class InteractionRegressionTests: XCTestCase {
    func testMouseHideWhileTypingConfigParsing() {
        var config = GuiConfig()
        XCTAssertFalse(config.mouseHideWhileTyping)
        config.applyText("mouse-hide-while-typing = true")
        XCTAssertTrue(config.mouseHideWhileTyping)
        config.applyText("mouse-hide-while-typing = false")
        XCTAssertFalse(config.mouseHideWhileTyping)
    }

    @MainActor
    func testMouseVisibilityStateTransitionsMatchGhostty() {
        var applied: [Bool] = []
        let visibility = TerminalMouseVisibility(apply: { applied.append($0) })
        XCTAssertFalse(visibility.isHidden)

        visibility.show()
        XCTAssertEqual(applied, [])
        visibility.hide()
        XCTAssertTrue(visibility.isHidden)
        XCTAssertEqual(applied, [true])
        visibility.hide()
        XCTAssertEqual(applied, [true])
        visibility.show()
        XCTAssertFalse(visibility.isHidden)
        XCTAssertEqual(applied, [true, false])
        visibility.show()
        XCTAssertEqual(applied, [true, false])
    }

    @MainActor
    func testViewTypingHidesMouseAndMouseMovesRestoreIt() {
        let shared = TerminalMouseVisibility.shared
        defer {
            shared.show()
            NSCursor.arrow.set()
        }
        shared.show()
        var config = GuiConfig()
        config.mouseHideWhileTyping = true
        config.command = "/bin/cat"
        let theme = TerminalTheme.createDesign(light: false)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: theme)
        let pane = TerminalPaneModel(config: config, theme: theme, command: "/bin/cat", workingDirectory: "/tmp")
        defer { pane.close() }
        let view = TerminalNSView(pane: pane, config: config, tokens: tokens)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 220),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.contentView = view
        view.frame = NSRect(x: 0, y: 0, width: 420, height: 220)

        view.insertText("a", replacementRange: NSRange(location: 0, length: 0))
        XCTAssertTrue(shared.isHidden)

        let move = NSEvent.mouseEvent(
            with: .mouseMoved,
            location: NSPoint(x: 24, y: 24),
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            eventNumber: 0,
            clickCount: 0,
            pressure: 0
        )
        if let move {
            view.mouseMoved(with: move)
        }
        XCTAssertFalse(shared.isHidden)

        let key = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: "b",
            charactersIgnoringModifiers: "b",
            isARepeat: false,
            keyCode: 11
        )
        if let key {
            view.keyDown(with: key)
        }
        XCTAssertTrue(shared.isHidden)

        // Turning the option off restores the pointer.
        var disabled = config
        disabled.mouseHideWhileTyping = false
        view.updateState(pane: pane, config: disabled, tokens: tokens, isFocused: true)
        XCTAssertFalse(shared.isHidden)
    }

    @MainActor
    func testNewTabSplitAndNewWindowRestoreMouseVisibility() {
        let shared = TerminalMouseVisibility.shared
        defer { shared.show() }
        var config = GuiConfig()
        config.command = "/bin/cat"
        let store = WorkspaceStore(config: config)
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        let manager = FakeWindowManager()
        store.windowManager = manager

        shared.show()
        shared.hide()
        XCTAssertTrue(shared.isHidden)
        _ = store.newTab(command: "/bin/cat", workingDirectory: "/tmp")
        XCTAssertFalse(shared.isHidden)

        shared.hide()
        if let tab = store.activeTab, let pane = tab.focusedPane {
            store.splitPane(pane.id, in: tab, direction: .right)
        }
        XCTAssertFalse(shared.isHidden)

        shared.hide()
        store.performAction("new_window")
        XCTAssertFalse(shared.isHidden)
        XCTAssertEqual(manager.detached.count, 1)
    }

    func testScrollToBottomConfigTokensAndDefaults() {
        var config = GuiConfig()
        XCTAssertEqual(config.scrollToBottom, ScrollToBottomOption(keystroke: true, output: false))
        XCTAssertEqual(ScrollToBottomOption.parse("keystroke, no-output"), ScrollToBottomOption(keystroke: true, output: false))

        config.applyText("scroll-to-bottom = output")
        XCTAssertEqual(config.scrollToBottom, ScrollToBottomOption(keystroke: true, output: true))
        config.applyText("scroll-to-bottom = no-keystroke")
        XCTAssertEqual(config.scrollToBottom, ScrollToBottomOption(keystroke: false, output: false))
        config.applyText("scroll-to-bottom = no-keystroke, output")
        XCTAssertEqual(config.scrollToBottom, ScrollToBottomOption(keystroke: false, output: true))
        config.applyText("scroll-to-bottom = OUTPUT , No-Keystroke")
        XCTAssertEqual(config.scrollToBottom, ScrollToBottomOption(keystroke: false, output: true))
        config.applyText("scroll-to-bottom = keystroke")
        XCTAssertEqual(config.scrollToBottom, ScrollToBottomOption(keystroke: true, output: false))
        config.applyText("scroll-to-bottom = false")
        XCTAssertEqual(config.scrollToBottom, ScrollToBottomOption(keystroke: false, output: false))
        config.applyText("scroll-to-bottom = true")
        XCTAssertEqual(config.scrollToBottom, ScrollToBottomOption(keystroke: true, output: true))
        config.applyText("scroll-to-bottom = no-output, bogus")
        XCTAssertEqual(config.scrollToBottom, ScrollToBottomOption(keystroke: true, output: false))
    }

    @MainActor
    private func makeScrollbackSession(output: Bool) -> GhosttySession {
        let session = GhosttySession(cols: 24, rows: 4, theme: .createDesign(light: false))
        var config = GuiConfig()
        config.scrollToBottom = ScrollToBottomOption(keystroke: true, output: output)
        session.applyConfig(config, theme: .createDesign(light: false))
        let lines = (0..<30).map { "scroll line \($0)\r\n" }.joined()
        session.feedVT(lines)
        return session
    }

    @MainActor
    func testScrollToBottomOutputScrollsViewportOnNewOutput() throws {
        let disabled = makeScrollbackSession(output: false)
        defer { disabled.close() }
        disabled.scrollToTop()
        let topDisabled = try XCTUnwrap(disabled.scrollbarState())
        XCTAssertEqual(topDisabled.offset, 0)
        XCTAssertFalse(topDisabled.testIsAtBottom)
        disabled.feedVT("more output\r\n")
        let afterDisabled = try XCTUnwrap(disabled.scrollbarState())
        XCTAssertFalse(afterDisabled.testIsAtBottom)
        XCTAssertEqual(afterDisabled.offset, 0)

        let enabled = makeScrollbackSession(output: true)
        defer { enabled.close() }
        enabled.scrollToTop()
        let topEnabled = try XCTUnwrap(enabled.scrollbarState())
        XCTAssertEqual(topEnabled.offset, 0)
        XCTAssertFalse(topEnabled.testIsAtBottom)
        // A control sequence that does not change the bottom-right grid ref
        // must not move the viewport (Ghostty's output pin comparison).
        enabled.feedVT("\u{1B}[?25l")
        let afterNoise = try XCTUnwrap(enabled.scrollbarState())
        XCTAssertEqual(afterNoise.offset, 0)
        XCTAssertFalse(afterNoise.testIsAtBottom)
        enabled.feedVT("new output line\r\n")
        let afterOutput = try XCTUnwrap(enabled.scrollbarState())
        XCTAssertTrue(afterOutput.testIsAtBottom)
    }

    @MainActor
    func testScrollToBottomOutputToggleAndResize() throws {
        let session = makeScrollbackSession(output: false)
        defer { session.close() }
        var config = GuiConfig()
        config.scrollToBottom = ScrollToBottomOption(keystroke: true, output: false)
        session.applyConfig(config, theme: .createDesign(light: false))
        session.scrollToTop()
        session.feedVT("while disabled\r\n")
        XCTAssertFalse(try XCTUnwrap(session.scrollbarState()).testIsAtBottom)

        config.scrollToBottom = ScrollToBottomOption(keystroke: true, output: true)
        session.applyConfig(config, theme: .createDesign(light: false))
        session.feedVT("while enabled\r\n")
        XCTAssertTrue(try XCTUnwrap(session.scrollbarState()).testIsAtBottom)

        config.scrollToBottom = ScrollToBottomOption(keystroke: true, output: false)
        session.applyConfig(config, theme: .createDesign(light: false))
        session.scrollToTop()
        session.feedVT("disabled again\r\n")
        XCTAssertFalse(try XCTUnwrap(session.scrollbarState()).testIsAtBottom)
    }

    @MainActor
    func testScrollToBottomKeystrokeViaViewInsertText() throws {
        let theme = TerminalTheme.createDesign(light: false)
        let tokens = ThemeTokens(light: false, windowLight: false, terminal: theme)
        var config = GuiConfig()
        config.command = "/bin/cat"
        config.scrollToBottom = ScrollToBottomOption(keystroke: true, output: false)
        let pane = TerminalPaneModel(config: config, theme: theme, command: "/bin/cat", workingDirectory: "/tmp")
        defer { pane.close() }
        pane.session.feedVT((0..<30).map { "keystroke line \($0)\r\n" }.joined())
        pane.session.scrollToTop()
        XCTAssertFalse(try XCTUnwrap(pane.session.scrollbarState()).testIsAtBottom)
        let view = TerminalNSView(pane: pane, config: config, tokens: tokens)
        view.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        XCTAssertTrue(try XCTUnwrap(pane.session.scrollbarState()).testIsAtBottom)

        var disabled = config
        disabled.scrollToBottom = ScrollToBottomOption(keystroke: false, output: false)
        let pane2 = TerminalPaneModel(config: disabled, theme: theme, command: "/bin/cat", workingDirectory: "/tmp")
        defer { pane2.close() }
        pane2.session.feedVT((0..<30).map { "keystroke line \($0)\r\n" }.joined())
        pane2.session.scrollToTop()
        XCTAssertFalse(try XCTUnwrap(pane2.session.scrollbarState()).testIsAtBottom)
        let view2 = TerminalNSView(pane: pane2, config: disabled, tokens: tokens)
        view2.insertText("y", replacementRange: NSRange(location: 0, length: 0))
        XCTAssertFalse(try XCTUnwrap(pane2.session.scrollbarState()).testIsAtBottom)
    }

    func testWorkingDirectoryInheritanceConfigParsing() {
        var config = GuiConfig()
        XCTAssertTrue(config.tabInheritWorkingDirectory)
        XCTAssertTrue(config.splitInheritWorkingDirectory)
        XCTAssertTrue(config.windowInheritWorkingDirectory)
        config.applyText("tab-inherit-working-directory = false")
        XCTAssertFalse(config.tabInheritWorkingDirectory)
        config.applyText("split-inherit-working-directory = false")
        XCTAssertFalse(config.splitInheritWorkingDirectory)
        config.applyText("window-inherit-working-directory = false")
        XCTAssertFalse(config.windowInheritWorkingDirectory)
        config.applyText("tab-inherit-working-directory = true")
        XCTAssertTrue(config.tabInheritWorkingDirectory)
    }

    @MainActor
    func testInheritedWorkingDirectoryMatrix() {
        var config = GuiConfig()
        XCTAssertEqual(
            WorkspaceStore.inheritedWorkingDirectory(kind: .window, source: "/tmp/window", config: config),
            "/tmp/window"
        )
        XCTAssertEqual(
            WorkspaceStore.inheritedWorkingDirectory(kind: .tab, source: "/tmp/tab", config: config),
            "/tmp/tab"
        )
        XCTAssertNil(WorkspaceStore.inheritedWorkingDirectory(kind: .window, source: nil, config: config))
        XCTAssertNil(WorkspaceStore.inheritedWorkingDirectory(kind: .tab, source: "", config: config))

        config.windowInheritWorkingDirectory = false
        XCTAssertNil(WorkspaceStore.inheritedWorkingDirectory(kind: .window, source: "/tmp/window", config: config))
        XCTAssertEqual(
            WorkspaceStore.inheritedWorkingDirectory(kind: .tab, source: "/tmp/tab", config: config),
            "/tmp/tab"
        )

        config.windowInheritWorkingDirectory = true
        config.tabInheritWorkingDirectory = false
        XCTAssertNil(WorkspaceStore.inheritedWorkingDirectory(kind: .tab, source: "/tmp/tab", config: config))
        XCTAssertEqual(
            WorkspaceStore.inheritedWorkingDirectory(kind: .window, source: "/tmp/window", config: config),
            "/tmp/window"
        )
    }

    @MainActor
    func testNewTabNewWindowInheritFocusedPaneWorkingDirectory() {
        var config = GuiConfig()
        config.command = "/bin/cat"
        config.tabInheritWorkingDirectory = true
        config.windowInheritWorkingDirectory = true
        let store = WorkspaceStore(config: config)
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        let manager = FakeWindowManager()
        store.windowManager = manager

        store.focusedPane?.workingDirectory = "/tmp/gui-inherit-source"
        let windowTab = store.newTab(command: "/bin/cat", inheritance: .window)
        XCTAssertEqual(windowTab.focusedPane?.workingDirectory, "/tmp/gui-inherit-source")

        store.focusedPane?.workingDirectory = "/tmp/gui-inherit-tab"
        let tab = store.newTab(command: "/bin/cat", inheritance: .tab)
        XCTAssertEqual(tab.focusedPane?.workingDirectory, "/tmp/gui-inherit-tab")

        store.config.tabInheritWorkingDirectory = false
        store.focusedPane?.workingDirectory = "/tmp/gui-no-tab-inherit"
        let rejectedTab = store.newTab(command: "/bin/cat", inheritance: .tab)
        XCTAssertNotEqual(rejectedTab.focusedPane?.workingDirectory, "/tmp/gui-no-tab-inherit")
        XCTAssertEqual(rejectedTab.focusedPane?.workingDirectory, store.config.effectiveWorkingDirectory)

        store.config.tabInheritWorkingDirectory = true
        store.config.windowInheritWorkingDirectory = false
        store.focusedPane?.workingDirectory = "/tmp/gui-no-window-inherit"
        let rejectedWindowTab = store.newTab(command: "/bin/cat", inheritance: .window)
        XCTAssertNotEqual(rejectedWindowTab.focusedPane?.workingDirectory, "/tmp/gui-no-window-inherit")
        XCTAssertEqual(rejectedWindowTab.focusedPane?.workingDirectory, store.config.effectiveWorkingDirectory)

        store.config.windowInheritWorkingDirectory = true
        store.focusedPane?.workingDirectory = "/tmp/gui-new-window-cwd"
        let tabsBefore = store.tabs.count
        store.performAction("new_window")
        XCTAssertEqual(store.tabs.count, tabsBefore + 1)
        let newWindowTab = store.tabs.last
        XCTAssertEqual(newWindowTab?.focusedPane?.workingDirectory, "/tmp/gui-new-window-cwd")
        if let newWindowTab {
            XCTAssertEqual(manager.detached.last, newWindowTab.id)
        }

        store.config.windowInheritWorkingDirectory = false
        store.focusedPane?.workingDirectory = "/tmp/gui-new-window-rejected"
        store.performAction("new_window")
        let rejectedWindowTab2 = store.tabs.last
        XCTAssertNotEqual(rejectedWindowTab2?.focusedPane?.workingDirectory, "/tmp/gui-new-window-rejected")
        XCTAssertEqual(rejectedWindowTab2?.focusedPane?.workingDirectory, store.config.effectiveWorkingDirectory)
    }
}

@MainActor
private final class FakeWindowManager: WorkspaceWindowManaging {
    var opened: [UUID] = []
    var activated: [UUID] = []
    var closed: [UUID] = []
    var detached: [UUID] = []
    var windows: [UUID: NSWindow] = [:]

    func openTabWindow(for tab: TabModel, atIndex index: Int, select: Bool) {
        opened.append(tab.id)
        if windows[tab.id] == nil {
            windows[tab.id] = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
                styleMask: [.titled, .closable, .resizable],
                backing: .buffered,
                defer: false
            )
        }
    }

    func activateTabWindow(_ id: UUID) {
        activated.append(id)
    }

    func closeTabWindow(_ id: UUID) {
        closed.append(id)
        windows.removeValue(forKey: id)
    }

    func windowForTab(_ id: UUID) -> NSWindow? {
        windows[id]
    }

    func detachTabToNewWindow(_ id: UUID) {
        detached.append(id)
    }
}

final class WindowStepResizeTests: XCTestCase {
    func testCellSizePointsConversion() {
        XCTAssertEqual(
            WindowStepResize.cellSizePoints(cellWidthPx: 16, cellHeightPx: 32, scale: 2),
            NSSize(width: 8, height: 16)
        )
        XCTAssertEqual(
            WindowStepResize.cellSizePoints(cellWidthPx: 9, cellHeightPx: 18, scale: 1),
            NSSize(width: 9, height: 18)
        )
        XCTAssertEqual(
            WindowStepResize.cellSizePoints(cellWidthPx: 21, cellHeightPx: 42, scale: 3),
            NSSize(width: 7, height: 14)
        )
        XCTAssertNil(WindowStepResize.cellSizePoints(cellWidthPx: 0, cellHeightPx: 32, scale: 2))
        XCTAssertNil(WindowStepResize.cellSizePoints(cellWidthPx: 16, cellHeightPx: -1, scale: 2))
        XCTAssertNil(WindowStepResize.cellSizePoints(cellWidthPx: 16, cellHeightPx: 32, scale: 0))
    }

    func testTargetIncrementsAndConfigParsing() {
        var config = GuiConfig()
        XCTAssertFalse(config.windowStepResize)
        config.applyText("window-step-resize = true")
        XCTAssertTrue(config.windowStepResize)
        config.applyText("window-step-resize = false")
        XCTAssertFalse(config.windowStepResize)

        XCTAssertEqual(
            WindowStepResize.targetIncrements(enabled: true, cellSize: NSSize(width: 8, height: 16)),
            NSSize(width: 8, height: 16)
        )
        XCTAssertNil(WindowStepResize.targetIncrements(enabled: true, cellSize: nil))
        XCTAssertNil(WindowStepResize.targetIncrements(enabled: true, cellSize: .zero))
        XCTAssertNil(WindowStepResize.targetIncrements(enabled: true, cellSize: NSSize(width: 8, height: 0)))
        XCTAssertNil(WindowStepResize.targetIncrements(enabled: true, cellSize: NSSize(width: -8, height: 16)))
        XCTAssertEqual(
            WindowStepResize.targetIncrements(enabled: false, cellSize: NSSize(width: 8, height: 16)),
            NSSize(width: 1, height: 1)
        )
        XCTAssertEqual(
            WindowStepResize.targetIncrements(enabled: false, cellSize: nil),
            NSSize(width: 1, height: 1)
        )
    }

    @MainActor
    func testApplyToWindowSetsClearsAndIgnoresZeroSize() {
        _ = NSApplication.shared
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 400),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        XCTAssertEqual(window.contentResizeIncrements, NSSize(width: 1, height: 1))

        WindowStepResize.apply(to: window, enabled: true, cellSize: NSSize(width: 8, height: 16))
        XCTAssertEqual(window.contentResizeIncrements, NSSize(width: 8, height: 16))

        WindowStepResize.apply(to: window, enabled: true, cellSize: .zero)
        XCTAssertEqual(window.contentResizeIncrements, NSSize(width: 8, height: 16))

        WindowStepResize.apply(to: window, enabled: true, cellSize: NSSize(width: 0, height: 16))
        XCTAssertEqual(window.contentResizeIncrements, NSSize(width: 8, height: 16))

        WindowStepResize.apply(to: window, enabled: false, cellSize: NSSize(width: 8, height: 16))
        XCTAssertEqual(window.contentResizeIncrements, NSSize(width: 1, height: 1))

        WindowStepResize.apply(to: window, enabled: true, cellSize: nil)
        XCTAssertEqual(window.contentResizeIncrements, NSSize(width: 1, height: 1))
        XCTAssertNil(WindowStepResize.targetIncrements(enabled: true, cellSize: nil))
    }

    @MainActor
    func testStoreTracksFocusedPaneTabAndConfigForStepResize() {
        var config = GuiConfig()
        config.command = "/bin/cat"
        config.windowStepResize = true
        let store = WorkspaceStore(config: config)
        defer {
            for tab in store.tabs {
                for pane in tab.panes.values { pane.close() }
            }
        }
        let manager = FakeWindowManager()
        store.windowManager = manager

        let firstTab = store.activeTab!
        manager.openTabWindow(for: firstTab, atIndex: 0, select: true)
        let firstWindow = manager.windows[firstTab.id]!
        let firstPane = firstTab.focusedPane!
        firstPane.updateCellSizePoints(CGSize(width: 8, height: 16))
        XCTAssertEqual(firstWindow.contentResizeIncrements, NSSize(width: 8, height: 16))

        store.splitPane(firstPane.id, in: firstTab, direction: .right)
        let secondPane = firstTab.focusedPane!
        XCTAssertNotEqual(secondPane.id, firstPane.id)
        secondPane.updateCellSizePoints(CGSize(width: 7, height: 14))
        XCTAssertEqual(firstWindow.contentResizeIncrements, NSSize(width: 7, height: 14))

        store.focusPane(firstPane.id, in: firstTab)
        XCTAssertEqual(firstWindow.contentResizeIncrements, NSSize(width: 8, height: 16))

        firstPane.updateCellSizePoints(CGSize(width: 9, height: 18))
        XCTAssertEqual(firstWindow.contentResizeIncrements, NSSize(width: 9, height: 18))
        firstPane.updateCellSizePoints(CGSize(width: 0, height: 0))
        XCTAssertEqual(firstWindow.contentResizeIncrements, NSSize(width: 9, height: 18))

        let secondTab = store.newTab(command: "/bin/cat", workingDirectory: "/tmp")
        let secondWindow = manager.windows[secondTab.id]!
        secondTab.focusedPane?.updateCellSizePoints(CGSize(width: 10, height: 20))
        XCTAssertEqual(secondWindow.contentResizeIncrements, NSSize(width: 10, height: 20))

        store.selectTab(firstTab.id)
        XCTAssertEqual(firstWindow.contentResizeIncrements, NSSize(width: 9, height: 18))
        store.selectTab(secondTab.id)
        XCTAssertEqual(secondWindow.contentResizeIncrements, NSSize(width: 10, height: 20))
        store.windowDidBecomeKey(for: firstTab.id)
        XCTAssertEqual(firstWindow.contentResizeIncrements, NSSize(width: 9, height: 18))

        var disabled = store.config
        disabled.windowStepResize = false
        store.applyConfig(disabled)
        XCTAssertEqual(firstWindow.contentResizeIncrements, NSSize(width: 1, height: 1))
        XCTAssertEqual(secondWindow.contentResizeIncrements, NSSize(width: 1, height: 1))

        var enabled = store.config
        enabled.windowStepResize = true
        store.applyConfig(enabled)
        XCTAssertEqual(firstWindow.contentResizeIncrements, NSSize(width: 9, height: 18))
        XCTAssertEqual(secondWindow.contentResizeIncrements, NSSize(width: 10, height: 20))
    }
}
