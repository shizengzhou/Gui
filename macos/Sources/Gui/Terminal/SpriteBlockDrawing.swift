import CoreGraphics
import Foundation

enum SpriteHorizontalAlign {
    case left
    case right
    case center
}

enum SpriteVerticalAlign {
    case top
    case bottom
    case middle
}

extension TerminalSpriteFace {
    // MARK: - Block Elements (U+2580...U+259F)

    func drawBlock(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        switch cp {
        case 0x2580: block(canvas, m, .center, .top, .one, .half)
        case 0x2581: block(canvas, m, .center, .bottom, .one, .oneEighth)
        case 0x2582: block(canvas, m, .center, .bottom, .one, .quarter)
        case 0x2583: block(canvas, m, .center, .bottom, .one, .threeEighths)
        case 0x2584: block(canvas, m, .center, .bottom, .one, .half)
        case 0x2585: block(canvas, m, .center, .bottom, .one, .fiveEighths)
        case 0x2586: block(canvas, m, .center, .bottom, .one, .threeQuarters)
        case 0x2587: block(canvas, m, .center, .bottom, .one, .sevenEighths)
        case 0x2588: fullBlockShade(canvas, m, .on)
        case 0x2589: block(canvas, m, .left, .middle, .sevenEighths, .one)
        case 0x258A: block(canvas, m, .left, .middle, .threeQuarters, .one)
        case 0x258B: block(canvas, m, .left, .middle, .fiveEighths, .one)
        case 0x258C: block(canvas, m, .left, .middle, .half, .one)
        case 0x258D: block(canvas, m, .left, .middle, .threeEighths, .one)
        case 0x258E: block(canvas, m, .left, .middle, .quarter, .one)
        case 0x258F: block(canvas, m, .left, .middle, .oneEighth, .one)
        case 0x2590: block(canvas, m, .right, .middle, .half, .one)
        case 0x2591: fullBlockShade(canvas, m, .light)
        case 0x2592: fullBlockShade(canvas, m, .medium)
        case 0x2593: fullBlockShade(canvas, m, .dark)
        case 0x2594: block(canvas, m, .center, .top, .one, .oneEighth)
        case 0x2595: block(canvas, m, .right, .middle, .oneEighth, .one)
        case 0x2596: quadrant(canvas, m, tl: false, tr: false, bl: true, br: false)
        case 0x2597: quadrant(canvas, m, tl: false, tr: false, bl: false, br: true)
        case 0x2598: quadrant(canvas, m, tl: true, tr: false, bl: false, br: false)
        case 0x2599: quadrant(canvas, m, tl: true, tr: false, bl: true, br: true)
        case 0x259A: quadrant(canvas, m, tl: true, tr: false, bl: false, br: true)
        case 0x259B: quadrant(canvas, m, tl: true, tr: true, bl: true, br: false)
        case 0x259C: quadrant(canvas, m, tl: true, tr: true, bl: false, br: true)
        case 0x259D: quadrant(canvas, m, tl: false, tr: true, bl: false, br: false)
        case 0x259E: quadrant(canvas, m, tl: false, tr: true, bl: true, br: false)
        case 0x259F: quadrant(canvas, m, tl: false, tr: true, bl: true, br: true)
        default: break
        }
    }

    func block(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        _ halign: SpriteHorizontalAlign,
        _ valign: SpriteVerticalAlign,
        _ width: SpriteFraction,
        _ height: SpriteFraction
    ) {
        blockShade(canvas, m, halign, valign, width, height, .on)
    }

    func blockShade(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        _ halign: SpriteHorizontalAlign,
        _ valign: SpriteVerticalAlign,
        _ width: SpriteFraction,
        _ height: SpriteFraction,
        _ shade: SpriteShade
    ) {
        let w = Int((Double(m.cellWidth) * width.value).rounded())
        let h = Int((Double(m.cellHeight) * height.value).rounded())
        let x: Int
        switch halign {
        case .left: x = 0
        case .right: x = m.cellWidth - w
        case .center: x = (m.cellWidth - w) / 2
        }
        let y: Int
        switch valign {
        case .top: y = 0
        case .bottom: y = m.cellHeight - h
        case .middle: y = (m.cellHeight - h) / 2
        }
        canvas.fillRect(x0: x, y0: y, x1: x + w, y1: y + h, value: shade.rawValue)
    }

    func fullBlockShade(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, _ shade: SpriteShade) {
        canvas.box(0, 0, m.cellWidth, m.cellHeight, shade.rawValue)
    }

    private func quadrant(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        tl: Bool,
        tr: Bool,
        bl: Bool,
        br: Bool
    ) {
        if tl { fillFraction(canvas, m, .zero, .half, .zero, .half) }
        if tr { fillFraction(canvas, m, .half, .one, .zero, .half) }
        if bl { fillFraction(canvas, m, .zero, .half, .half, .one) }
        if br { fillFraction(canvas, m, .half, .one, .half, .one) }
    }

    // MARK: - Braille Patterns (U+2800...U+28FF)

    func drawBraille(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ width: Int, _ height: Int) {
        var w = max(0, min(width / 4, height / 8))
        var xSpacing = width / 4
        var ySpacing = height / 8
        var xMargin = xSpacing / 2
        var yMargin = ySpacing / 2

        var xPxLeft = width - 2 * xMargin - xSpacing - 2 * w
        var yPxLeft = height - 2 * yMargin - 3 * ySpacing - 4 * w

        if xPxLeft >= 2, yPxLeft >= 4, w == 0 {
            w += 1
            xPxLeft -= 2
            yPxLeft -= 4
        }
        if xPxLeft >= 2, xMargin == 0 {
            xMargin = 1
            xPxLeft -= 2
        }
        if yPxLeft >= 2, yMargin == 0 {
            yMargin = 1
            yPxLeft -= 2
        }
        if xPxLeft >= 1 {
            xSpacing += 1
            xPxLeft -= 1
        }
        if yPxLeft >= 3 {
            ySpacing += 1
            yPxLeft -= 3
        }
        if xPxLeft >= 2 {
            xMargin += 1
            xPxLeft -= 2
        }
        if yPxLeft >= 2 {
            yMargin += 1
            yPxLeft -= 2
        }
        if xPxLeft >= 2, yPxLeft >= 4 {
            w += 1
            xPxLeft -= 2
            yPxLeft -= 4
        }

        let x = [xMargin, xMargin + w + xSpacing]
        let y = [
            yMargin,
            yMargin + w + ySpacing,
            yMargin + 2 * (w + ySpacing),
            yMargin + 3 * (w + ySpacing),
        ]

        let bits = UInt8(cp & 0xFF)
        func bit(_ index: Int) -> Bool { (bits & (1 << UInt8(index))) != 0 }
        // Pattern layout matches Unicode braille bit ordering:
        // tl, ul, ll, tr, ur, lr, bl, br.
        if bit(0) { canvas.box(x[0], y[0], x[0] + w, y[0] + w) }
        if bit(1) { canvas.box(x[0], y[1], x[0] + w, y[1] + w) }
        if bit(2) { canvas.box(x[0], y[2], x[0] + w, y[2] + w) }
        if bit(6) { canvas.box(x[0], y[3], x[0] + w, y[3] + w) }
        if bit(3) { canvas.box(x[1], y[0], x[1] + w, y[0] + w) }
        if bit(4) { canvas.box(x[1], y[1], x[1] + w, y[1] + w) }
        if bit(5) { canvas.box(x[1], y[2], x[1] + w, y[2] + w) }
        if bit(7) { canvas.box(x[1], y[3], x[1] + w, y[3] + w) }
    }

    // MARK: - Geometric Shapes (U+25E2...U+25E5, U+25F8...U+25FA, U+25FF)

    func drawGeometric(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        switch cp {
        case 0x25E2: cornerTriangleShade(canvas, m, .bottomRight)
        case 0x25E3: cornerTriangleShade(canvas, m, .bottomLeft)
        case 0x25E4: cornerTriangleShade(canvas, m, .topLeft)
        case 0x25E5: cornerTriangleShade(canvas, m, .topRight)
        case 0x25F8: cornerTriangleOutline(canvas, m, .topLeft)
        case 0x25F9: cornerTriangleOutline(canvas, m, .topRight)
        case 0x25FA: cornerTriangleOutline(canvas, m, .bottomLeft)
        case 0x25FF: cornerTriangleOutline(canvas, m, .bottomRight)
        default: break
        }
    }

    private func cornerTrianglePoints(_ m: TerminalSpriteMetrics, _ corner: SpriteCorner) -> (CGPoint, CGPoint, CGPoint) {
        let w = CGFloat(m.cellWidth)
        let h = CGFloat(m.cellHeight)
        switch corner {
        case .topLeft:
            return (CGPoint(x: 0, y: 0), CGPoint(x: 0, y: h), CGPoint(x: w, y: 0))
        case .topRight:
            return (CGPoint(x: 0, y: 0), CGPoint(x: w, y: h), CGPoint(x: w, y: 0))
        case .bottomLeft:
            return (CGPoint(x: 0, y: 0), CGPoint(x: 0, y: h), CGPoint(x: w, y: h))
        case .bottomRight:
            return (CGPoint(x: 0, y: h), CGPoint(x: w, y: h), CGPoint(x: w, y: 0))
        }
    }

    private func cornerTriangleShade(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, _ corner: SpriteCorner) {
        let (p0, p1, p2) = cornerTrianglePoints(m, corner)
        canvas.triangle(p0, p1, p2)
    }

    private func cornerTriangleOutline(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, _ corner: SpriteCorner) {
        let (p0, p1, p2) = cornerTrianglePoints(m, corner)
        let path = CGMutablePath()
        path.move(to: p0)
        path.addLine(to: p1)
        path.addLine(to: p2)
        path.closeSubpath()
        canvas.innerStrokePath(path, lineWidth: CGFloat(SpriteThickness.light.pixels(m.boxThickness)))
    }

    // MARK: - Legacy Computing mosaics

    func drawSextants(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        let idx = cp - 0x1FB00
        let pattern = UInt32(idx + idx / 0x14 + 1)
        func bit(_ i: UInt32) -> Bool { (pattern & (1 << i)) != 0 }
        if bit(0) { fillFraction(canvas, m, .zero, .half, .zero, .third) }
        if bit(1) { fillFraction(canvas, m, .half, .one, .zero, .third) }
        if bit(2) { fillFraction(canvas, m, .zero, .half, .third, .twoThirds) }
        if bit(3) { fillFraction(canvas, m, .half, .one, .third, .twoThirds) }
        if bit(4) { fillFraction(canvas, m, .zero, .half, .twoThirds, .one) }
        if bit(5) { fillFraction(canvas, m, .half, .one, .twoThirds, .one) }
    }

    func drawOctants(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        let idx = Int(cp - 0x1CD00)
        guard idx >= 0, idx < Self.octantTable.count else { return }
        let mask = Self.octantTable[idx]
        func bit(_ i: UInt8) -> Bool { (mask & (1 << i)) != 0 }
        if bit(0) { fillFraction(canvas, m, .zero, .half, .zero, .quarter) }
        if bit(1) { fillFraction(canvas, m, .half, .one, .zero, .quarter) }
        if bit(2) { fillFraction(canvas, m, .zero, .half, .quarter, .half) }
        if bit(3) { fillFraction(canvas, m, .half, .one, .quarter, .half) }
        if bit(4) { fillFraction(canvas, m, .zero, .half, .half, .threeQuarters) }
        if bit(5) { fillFraction(canvas, m, .half, .one, .half, .threeQuarters) }
        if bit(6) { fillFraction(canvas, m, .zero, .half, .threeQuarters, .one) }
        if bit(7) { fillFraction(canvas, m, .half, .one, .threeQuarters, .one) }
    }
}
