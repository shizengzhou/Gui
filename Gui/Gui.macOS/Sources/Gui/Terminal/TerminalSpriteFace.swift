import CoreGraphics
import Foundation

struct TerminalSpriteMetrics: Equatable {
    let cellWidth: Int
    let cellHeight: Int
    let boxThickness: Int
    let underlinePosition: Int
    let underlineThickness: Int
    let strikethroughPosition: Int
    let strikethroughThickness: Int
    let overlinePosition: Int
    let overlineThickness: Int
    let cursorThickness: Int
    let cursorHeight: Int
}

/// Non-Unicode sprite codepoints mirroring Ghostty's `font.Sprite` enum.
/// They start one past the maximum Unicode scalar so they can never clash
/// with text returned by the terminal.
enum TerminalSpriteSpecial {
    static let start: UInt32 = 0x110000
    static let underline: UInt32 = start
    static let underlineDouble: UInt32 = start + 1
    static let underlineDotted: UInt32 = start + 2
    static let underlineDashed: UInt32 = start + 3
    static let underlineCurly: UInt32 = start + 4
    static let strikethrough: UInt32 = start + 5
    static let overline: UInt32 = start + 6
    static let cursorRect: UInt32 = start + 7
    static let cursorHollowRect: UInt32 = start + 8
    static let cursorBar: UInt32 = start + 9
    static let cursorUnderline: UInt32 = start + 10
}

struct SpriteBitmap {
    let pixels: [UInt8]
    let width: Int
    let height: Int
    let paddingX: Int
    let paddingY: Int
    let contentHeight: Int
}

enum SpriteCorner {
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
}

enum SpriteEdge {
    case top
    case bottom
    case left
    case right
}

enum SpriteThickness {
    case superLight
    case light
    case heavy

    func pixels(_ base: Int) -> Int {
        switch self {
        case .superLight: return max(base / 2, 1)
        case .light: return max(base, 1)
        case .heavy: return max(base * 2, 2)
        }
    }
}

enum SpriteFraction {
    case zero
    case oneEighth
    case quarter
    case third
    case threeEighths
    case half
    case fiveEighths
    case twoThirds
    case threeQuarters
    case sevenEighths
    case one

    var value: Double {
        switch self {
        case .zero: return 0.0
        case .oneEighth: return 0.125
        case .quarter: return 0.25
        case .third: return 1.0 / 3.0
        case .threeEighths: return 0.375
        case .half: return 0.5
        case .fiveEighths: return 0.625
        case .twoThirds: return 2.0 / 3.0
        case .threeQuarters: return 0.75
        case .sevenEighths: return 0.875
        case .one: return 1.0
        }
    }

    func minValue(_ size: Int) -> Int {
        let s = Double(size)
        return Int(s - ((1.0 - value) * s).rounded())
    }

    func maxValue(_ size: Int) -> Int {
        let s = Double(size)
        return Int((value * s).rounded())
    }
}

enum SpriteShade: UInt8 {
    case off = 0x00
    case light = 0x40
    case medium = 0x80
    case dark = 0xC0
    case on = 0xFF
}

/// Built-in sprite face for characters that terminals draw more crisply
/// than any vector font: box drawing, block elements, braille, powerline,
/// geometric corners, branch drawing, and legacy computing mosaics.
final class TerminalSpriteFace {
    let metrics: TerminalSpriteMetrics

    init(
        cellWidth: Int,
        cellHeight: Int,
        boxThickness: Int,
        underlinePosition: Int? = nil,
        underlineThickness: Int? = nil,
        strikethroughPosition: Int? = nil,
        strikethroughThickness: Int? = nil,
        overlinePosition: Int = 0,
        overlineThickness: Int? = nil,
        cursorThickness: Int = 1,
        cursorHeight: Int? = nil
    ) {
        let cw = max(1, cellWidth)
        let ch = max(1, cellHeight)
        let thickness = max(1, boxThickness)
        self.metrics = TerminalSpriteMetrics(
            cellWidth: cw,
            cellHeight: ch,
            boxThickness: thickness,
            underlinePosition: max(0, underlinePosition ?? max(0, ch - thickness * 2)),
            underlineThickness: max(1, underlineThickness ?? thickness),
            strikethroughPosition: max(0, strikethroughPosition ?? max(0, ch / 2)),
            strikethroughThickness: max(1, strikethroughThickness ?? thickness),
            overlinePosition: overlinePosition,
            overlineThickness: max(1, overlineThickness ?? thickness),
            cursorThickness: max(1, cursorThickness),
            cursorHeight: max(1, cursorHeight ?? ch)
        )
    }

    func spriteID(for text: String) -> UInt32? {
        let scalars = text.unicodeScalars
        guard scalars.count == 1, let scalar = scalars.first else { return nil }
        let cp = scalar.value
        return hasCodepoint(cp) ? cp : nil
    }

    func hasCodepoint(_ cp: UInt32) -> Bool {
        switch cp {
        case TerminalSpriteSpecial.start...TerminalSpriteSpecial.cursorUnderline:
            return true
        case 0x2500...0x257F,
             0x2580...0x259F,
             0x2800...0x28FF,
             0xE0B0...0xE0BF,
             0xF5D0...0xF60D,
             0x1FB00...0x1FB3B,
             0x1FB3C...0x1FB67,
             0x1FB68...0x1FB6F,
             0x1FB70...0x1FB75,
             0x1FB76...0x1FB7B,
             0x1FB7C...0x1FB97,
             0x1FB98...0x1FB99,
             0x1FB9A...0x1FB9F,
             0x1FBA0...0x1FBAE,
             0x1FBAF...0x1FBAF,
             0x1FBBD...0x1FBBF,
             0x1FBCE...0x1FBCF,
             0x1FBD0...0x1FBDF,
             0x1FBE0...0x1FBEF,
             0x1CC1B...0x1CC1E,
             0x1CC21...0x1CC3F,
             0x1CD00...0x1CDE5,
             0x1CE00...0x1CE01,
             0x1CE0B...0x1CE0C,
             0x1CE16...0x1CE19,
             0x1CE51...0x1CE8F,
             0x1CE90...0x1CEAF:
            return true
        case 0x25E2...0x25E5, 0x25F8...0x25FA, 0x25FF, 0xE0D2, 0xE0D4:
            return true
        default:
            return false
        }
    }

    func render(codepoint cp: UInt32, widthCells: Int) -> SpriteBitmap? {
        guard hasCodepoint(cp) else { return nil }
        let cells = max(1, min(2, widthCells))
        let width = metrics.cellWidth * cells
        let usesCursorHeight = cp == TerminalSpriteSpecial.cursorRect
            || cp == TerminalSpriteSpecial.cursorHollowRect
            || cp == TerminalSpriteSpecial.cursorBar
        let height = max(1, usesCursorHeight ? metrics.cursorHeight : metrics.cellHeight)
        let padX = width / 4
        let padY = height / 4
        let canvas = TerminalSpriteCanvas(width: width, height: height, paddingX: padX, paddingY: padY)
        draw(cp, canvas, width, height, metrics)
        return SpriteBitmap(
            pixels: canvas.snapshot(),
            width: canvas.pixelWidth,
            height: canvas.pixelHeight,
            paddingX: padX,
            paddingY: padY,
            contentHeight: height
        )
    }

    private func draw(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ width: Int, _ height: Int, _ m: TerminalSpriteMetrics) {
        if cp >= TerminalSpriteSpecial.start {
            drawSpecial(cp, canvas, width, height, m)
            return
        }
        switch cp {
        case 0x2500...0x257F:
            drawBox(cp, canvas, m)
        case 0x2580...0x259F:
            drawBlock(cp, canvas, m)
        case 0x2800...0x28FF:
            drawBraille(cp, canvas, width, height)
        case 0x25E2...0x25E5, 0x25F8...0x25FA, 0x25FF:
            drawGeometric(cp, canvas, m)
        case 0xE0B0...0xE0BF, 0xE0D2, 0xE0D4:
            drawPowerline(cp, canvas, width, height, m)
        case 0xF5D0...0xF60D:
            drawBranch(cp, canvas, m)
        case 0x1FB00...0x1FB3B:
            drawSextants(cp, canvas, m)
        case 0x1FB3C...0x1FB67, 0x1FB68...0x1FB6F, 0x1FB70...0x1FB75,
             0x1FB76...0x1FB7B, 0x1FB7C...0x1FB97, 0x1FB98...0x1FB99,
             0x1FB9A...0x1FB9F, 0x1FBA0...0x1FBAE, 0x1FBAF...0x1FBAF,
             0x1FBBD...0x1FBBF, 0x1FBCE...0x1FBCF, 0x1FBD0...0x1FBDF,
             0x1FBE0...0x1FBEF:
            drawLegacyComputing(cp, canvas, width, height, m)
        case 0x1CC1B...0x1CC1E, 0x1CC21...0x1CC3F,
             0x1CE00...0x1CE01, 0x1CE0B...0x1CE0C,
             0x1CE16...0x1CE19, 0x1CE51...0x1CE8F, 0x1CE90...0x1CEAF:
            drawLegacySupplement(cp, canvas, width, height, m)
        case 0x1CD00...0x1CDE5:
            drawOctants(cp, canvas, m)
        default:
            break
        }
    }

    // MARK: - Shared primitives

    func hline(_ canvas: TerminalSpriteCanvas, _ x1: Int, _ x2: Int, _ y: Int, _ thickness: Int) {
        canvas.box(x1, y, x2, y + thickness)
    }

    func vline(_ canvas: TerminalSpriteCanvas, _ y1: Int, _ y2: Int, _ x: Int, _ thickness: Int) {
        canvas.box(x, y1, x + thickness, y2)
    }

    func hlineMiddle(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, _ thickness: SpriteThickness) {
        let t = thickness.pixels(m.boxThickness)
        hline(canvas, 0, m.cellWidth, max(0, m.cellHeight - t) / 2, t)
    }

    func vlineMiddle(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, _ thickness: SpriteThickness) {
        let t = thickness.pixels(m.boxThickness)
        vline(canvas, 0, m.cellHeight, max(0, m.cellWidth - t) / 2, t)
    }

    func fillFraction(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        _ x0: SpriteFraction,
        _ x1: SpriteFraction,
        _ y0: SpriteFraction,
        _ y1: SpriteFraction,
        shade: SpriteShade = .on
    ) {
        canvas.box(
            x0.minValue(m.cellWidth),
            y0.minValue(m.cellHeight),
            x1.maxValue(m.cellWidth),
            y1.maxValue(m.cellHeight),
            shade.rawValue
        )
    }
}
