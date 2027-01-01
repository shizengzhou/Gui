import CoreGraphics
import Foundation

private enum LegacyAnchor {
    case upperLeft
    case upperCenter
    case upperRight
    case middleLeft
    case middleCenter
    case middleRight
    case lowerLeft
    case lowerCenter
    case lowerRight
}

private enum LegacyEdge {
    case top
    case left
    case bottom
    case right
}

private enum LegacyCirclePosition {
    case top
    case right
    case bottom
    case left
    case topRight
    case bottomLeft
    case bottomRight
    case topLeft
}

extension TerminalSpriteFace {
    // MARK: - Symbols for Legacy Computing (U+1FB3C...U+1FBEF)

    func drawLegacyComputing(
        _ cp: UInt32,
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int,
        _ m: TerminalSpriteMetrics
    ) {
        switch cp {
        case 0x1FB3C...0x1FB67:
            drawSmoothMosaic(cp, canvas, m)
        case 0x1FB68...0x1FB6F:
            drawEdgeTriangleRange(cp, canvas, m)
        case 0x1FB70...0x1FB75:
            let n = Int(cp + 1 - 0x1FB70)
            fillFraction(canvas, m, eighthFraction(n), eighthFraction(n + 1), .zero, .one)
        case 0x1FB76...0x1FB7B:
            let n = Int(cp + 1 - 0x1FB76)
            fillFraction(canvas, m, .zero, .one, eighthFraction(n), eighthFraction(n + 1))
        case 0x1FB7C...0x1FB97:
            drawLegacyBlocksAndMosaics(cp, canvas, width, height, m)
        case 0x1FB98:
            drawDiagonalFill(canvas, m, reverse: false)
        case 0x1FB99:
            drawDiagonalFill(canvas, m, reverse: true)
        case 0x1FB9A...0x1FB9F:
            drawLegacyTriangles(cp, canvas, m)
        case 0x1FBA0...0x1FBAE:
            drawCornerDiagonalRange(cp, canvas, m)
        case 0x1FBAF:
            linesChar(canvas, m, BoxLines(up: .heavy, right: .light, down: .heavy, left: .light))
        case 0x1FBBD:
            diagonalUpperRightToLowerLeft(canvas, m)
            diagonalUpperLeftToLowerRight(canvas, m)
            canvas.invertContent()
            canvas.clearOutsideContent()
        case 0x1FBBE:
            cornerDiagonalLines(canvas, m, tl: false, tr: false, bl: false, br: true)
            canvas.invertContent()
            canvas.clearOutsideContent()
        case 0x1FBBF:
            cornerDiagonalLines(canvas, m, tl: true, tr: true, bl: true, br: true)
            canvas.invertContent()
            canvas.clearOutsideContent()
        case 0x1FBCE:
            block(canvas, m, .left, .middle, .twoThirds, .one)
        case 0x1FBCF:
            block(canvas, m, .left, .middle, .third, .one)
        case 0x1FBD0...0x1FBDF:
            drawCellDiagonalRange(cp, canvas, m)
        case 0x1FBE0...0x1FBEF:
            drawLegacyCircles(cp, canvas, m)
        default:
            break
        }
    }

    private func eighthFraction(_ n: Int) -> SpriteFraction {
        switch n {
        case 0: return .zero
        case 1: return .oneEighth
        case 2: return .quarter
        case 3: return .threeEighths
        case 4: return .half
        case 5: return .fiveEighths
        case 6: return .threeQuarters
        case 7: return .sevenEighths
        default: return .one
        }
    }

    private func drawSmoothMosaic(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        let idx = Int(cp - 0x1FB3C)
        guard idx >= 0, idx < Self.smoothMosaicTable.count else { return }
        let mask = Self.smoothMosaicTable[idx]
        func bit(_ i: Int) -> Bool { (mask & (UInt16(1) << UInt16(i))) != 0 }

        let top = 0.0
        let upper = Double(m.cellHeight) / 3.0
        let lower = Double(m.cellHeight) * 2.0 / 3.0
        let bottom = Double(m.cellHeight)
        let left = 0.0
        let center = Double(m.cellWidth) / 2.0
        let right = Double(m.cellWidth)

        let path = CGMutablePath()
        var started = false
        func point(_ x: Double, _ y: Double) {
            let p = CGPoint(x: x, y: y)
            if started {
                path.addLine(to: p)
            } else {
                path.move(to: p)
                started = true
            }
        }
        if bit(0) { point(left, top) }
        if bit(1) { point(left, upper) }
        if bit(2) { point(left, lower) }
        if bit(3) { point(left, bottom) }
        if bit(4) { point(center, bottom) }
        if bit(5) { point(right, bottom) }
        if bit(6) { point(right, lower) }
        if bit(7) { point(right, upper) }
        if bit(8) { point(right, top) }
        if bit(9) { point(center, top) }
        path.closeSubpath()
        canvas.fillPath(path)
    }

    private func drawEdgeTriangleRange(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        let inverted: Bool
        let edge: LegacyEdge
        switch cp {
        case 0x1FB68: inverted = true; edge = .left
        case 0x1FB69: inverted = true; edge = .top
        case 0x1FB6A: inverted = true; edge = .right
        case 0x1FB6B: inverted = true; edge = .bottom
        case 0x1FB6C: inverted = false; edge = .left
        case 0x1FB6D: inverted = false; edge = .top
        case 0x1FB6E: inverted = false; edge = .right
        default: inverted = false; edge = .bottom
        }
        edgeTriangle(canvas, m, edge)
        if inverted {
            canvas.invertContent()
            canvas.clearOutsideContent()
        }
    }

    private func edgeTriangle(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, _ edge: LegacyEdge) {
        let w = Double(m.cellWidth)
        let h = Double(m.cellHeight)
        let middle = (h / 2).rounded()
        let center = (w / 2).rounded()
        let p0: CGPoint
        let p1: CGPoint
        switch edge {
        case .top:
            p0 = CGPoint(x: w, y: 0)
            p1 = CGPoint(x: 0, y: 0)
        case .left:
            p0 = CGPoint(x: 0, y: 0)
            p1 = CGPoint(x: 0, y: h)
        case .bottom:
            p0 = CGPoint(x: 0, y: h)
            p1 = CGPoint(x: w, y: h)
        case .right:
            p0 = CGPoint(x: w, y: h)
            p1 = CGPoint(x: w, y: 0)
        }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: center, y: middle))
        path.addLine(to: p0)
        path.addLine(to: p1)
        path.closeSubpath()
        canvas.fillPath(path)
    }

    private func drawLegacyBlocksAndMosaics(
        _ cp: UInt32,
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int,
        _ m: TerminalSpriteMetrics
    ) {
        switch cp {
        case 0x1FB7C:
            block(canvas, m, .left, .middle, .oneEighth, .one)
            block(canvas, m, .center, .bottom, .one, .oneEighth)
        case 0x1FB7D:
            block(canvas, m, .left, .middle, .oneEighth, .one)
            block(canvas, m, .center, .top, .one, .oneEighth)
        case 0x1FB7E:
            block(canvas, m, .right, .middle, .oneEighth, .one)
            block(canvas, m, .center, .top, .one, .oneEighth)
        case 0x1FB7F:
            block(canvas, m, .right, .middle, .oneEighth, .one)
            block(canvas, m, .center, .bottom, .one, .oneEighth)
        case 0x1FB80:
            block(canvas, m, .center, .top, .one, .oneEighth)
            block(canvas, m, .center, .bottom, .one, .oneEighth)
        case 0x1FB81:
            for row in [0, 2, 4, 7] {
                fillFraction(canvas, m, .zero, .one, eighthFraction(row), eighthFraction(row + 1))
            }
        case 0x1FB82: block(canvas, m, .center, .top, .one, .quarter)
        case 0x1FB83: block(canvas, m, .center, .top, .one, .threeEighths)
        case 0x1FB84: block(canvas, m, .center, .top, .one, .fiveEighths)
        case 0x1FB85: block(canvas, m, .center, .top, .one, .threeQuarters)
        case 0x1FB86: block(canvas, m, .center, .top, .one, .sevenEighths)
        case 0x1FB87: block(canvas, m, .right, .middle, .quarter, .one)
        case 0x1FB88: block(canvas, m, .right, .middle, .threeEighths, .one)
        case 0x1FB89: block(canvas, m, .right, .middle, .fiveEighths, .one)
        case 0x1FB8A: block(canvas, m, .right, .middle, .threeQuarters, .one)
        case 0x1FB8B: block(canvas, m, .right, .middle, .sevenEighths, .one)
        case 0x1FB8C: blockShade(canvas, m, .left, .middle, .half, .one, .medium)
        case 0x1FB8D: blockShade(canvas, m, .right, .middle, .half, .one, .medium)
        case 0x1FB8E: blockShade(canvas, m, .center, .top, .one, .half, .medium)
        case 0x1FB8F: blockShade(canvas, m, .center, .bottom, .one, .half, .medium)
        case 0x1FB90: fullBlockShade(canvas, m, .medium)
        case 0x1FB91:
            fullBlockShade(canvas, m, .medium)
            block(canvas, m, .center, .top, .one, .half)
        case 0x1FB92:
            fullBlockShade(canvas, m, .medium)
            block(canvas, m, .center, .bottom, .one, .half)
        case 0x1FB93:
            break
        case 0x1FB94:
            fullBlockShade(canvas, m, .medium)
            block(canvas, m, .right, .middle, .half, .one)
        case 0x1FB95:
            checkerboardFill(canvas, m, parity: 0)
        case 0x1FB96:
            checkerboardFill(canvas, m, parity: 1)
        case 0x1FB97:
            canvas.box(0, height / 4, width, 2 * height / 4)
            canvas.box(0, 3 * height / 4, width, height)
        default:
            break
        }
    }

    private func checkerboardFill(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, parity: Int) {
        let floatWidth = Double(m.cellWidth)
        let floatHeight = Double(m.cellHeight)
        let xSize = 4
        let ySize = max(1, Int((4.0 * (floatHeight / floatWidth)).rounded()))
        for x in 0..<xSize {
            let x0 = m.cellWidth * x / xSize
            let x1 = m.cellWidth * (x + 1) / xSize
            for y in 0..<ySize {
                let y0 = m.cellHeight * y / ySize
                let y1 = m.cellHeight * (y + 1) / ySize
                if (x + y) % 2 == parity {
                    canvas.fillRect(x0: x0, y0: y0, x1: x1, y1: y1)
                }
            }
        }
    }

    private func drawDiagonalFill(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, reverse: Bool) {
        let thickPx = SpriteThickness.light.pixels(m.boxThickness)
        let lineCount = max(1, m.cellWidth / (2 * thickPx))
        let floatWidth = CGFloat(m.cellWidth)
        let floatHeight = CGFloat(m.cellHeight)
        let floatThick = CGFloat(thickPx)
        let stride = (floatWidth / CGFloat(lineCount)).rounded()
        for index in 0...(lineCount * 2) {
            let i = index - lineCount
            let offset = CGFloat(i) * stride
            if reverse {
                canvas.line(
                    from: CGPoint(x: floatWidth + offset, y: 0),
                    to: CGPoint(x: offset, y: floatHeight),
                    thickness: floatThick
                )
            } else {
                canvas.line(
                    from: CGPoint(x: offset, y: 0),
                    to: CGPoint(x: floatWidth + offset, y: floatHeight),
                    thickness: floatThick
                )
            }
        }
        canvas.clearOutsideContent()
    }

    private func drawLegacyTriangles(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        switch cp {
        case 0x1FB9A:
            edgeTriangle(canvas, m, .top)
            edgeTriangle(canvas, m, .bottom)
        case 0x1FB9B:
            edgeTriangle(canvas, m, .left)
            edgeTriangle(canvas, m, .right)
        case 0x1FB9C:
            fillCornerTriangle(canvas, m, .topLeft, .medium)
        case 0x1FB9D:
            fillCornerTriangle(canvas, m, .topRight, .medium)
        case 0x1FB9E:
            fillCornerTriangle(canvas, m, .bottomRight, .medium)
        case 0x1FB9F:
            fillCornerTriangle(canvas, m, .bottomLeft, .medium)
        default:
            break
        }
    }

    private func fillCornerTriangle(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        _ corner: SpriteCorner,
        _ shade: SpriteShade
    ) {
        let w = Double(m.cellWidth)
        let h = Double(m.cellHeight)
        let p0: CGPoint
        let p1: CGPoint
        let p2: CGPoint
        switch corner {
        case .topLeft:
            p0 = CGPoint(x: 0, y: 0)
            p1 = CGPoint(x: 0, y: h)
            p2 = CGPoint(x: w, y: 0)
        case .topRight:
            p0 = CGPoint(x: 0, y: 0)
            p1 = CGPoint(x: w, y: h)
            p2 = CGPoint(x: w, y: 0)
        case .bottomLeft:
            p0 = CGPoint(x: 0, y: 0)
            p1 = CGPoint(x: 0, y: h)
            p2 = CGPoint(x: w, y: h)
        case .bottomRight:
            p0 = CGPoint(x: 0, y: h)
            p1 = CGPoint(x: w, y: h)
            p2 = CGPoint(x: w, y: 0)
        }
        canvas.triangle(p0, p1, p2, value: shade.rawValue)
    }

    private func drawCornerDiagonalRange(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        let flags: (Bool, Bool, Bool, Bool)
        switch cp {
        case 0x1FBA0: flags = (true, false, false, false)
        case 0x1FBA1: flags = (false, true, false, false)
        case 0x1FBA2: flags = (false, false, true, false)
        case 0x1FBA3: flags = (false, false, false, true)
        case 0x1FBA4: flags = (true, false, true, false)
        case 0x1FBA5: flags = (false, true, false, true)
        case 0x1FBA6: flags = (false, false, true, true)
        case 0x1FBA7: flags = (true, true, false, false)
        case 0x1FBA8: flags = (true, false, false, true)
        case 0x1FBA9: flags = (false, true, true, false)
        case 0x1FBAA: flags = (false, true, true, true)
        case 0x1FBAB: flags = (true, false, true, true)
        case 0x1FBAC: flags = (true, true, false, true)
        case 0x1FBAD: flags = (true, true, true, false)
        default: flags = (true, true, true, true)
        }
        cornerDiagonalLines(canvas, m, tl: flags.0, tr: flags.1, bl: flags.2, br: flags.3)
    }

    private func cornerDiagonalLines(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        tl: Bool,
        tr: Bool,
        bl: Bool,
        br: Bool
    ) {
        let thick = CGFloat(SpriteThickness.light.pixels(m.boxThickness))
        let w = CGFloat(m.cellWidth)
        let h = CGFloat(m.cellHeight)
        let centerX = CGFloat(m.cellWidth / 2 + m.cellWidth % 2)
        let centerY = CGFloat(m.cellHeight / 2 + m.cellHeight % 2)
        if tl { canvas.line(from: CGPoint(x: centerX, y: 0), to: CGPoint(x: 0, y: centerY), thickness: thick) }
        if tr { canvas.line(from: CGPoint(x: centerX, y: 0), to: CGPoint(x: w, y: centerY), thickness: thick) }
        if bl { canvas.line(from: CGPoint(x: centerX, y: h), to: CGPoint(x: 0, y: centerY), thickness: thick) }
        if br { canvas.line(from: CGPoint(x: centerX, y: h), to: CGPoint(x: w, y: centerY), thickness: thick) }
    }

    private func anchorPoint(_ anchor: LegacyAnchor, _ m: TerminalSpriteMetrics) -> CGPoint {
        let w = CGFloat(m.cellWidth)
        let h = CGFloat(m.cellHeight)
        switch anchor {
        case .upperLeft: return CGPoint(x: 0, y: 0)
        case .upperCenter: return CGPoint(x: w / 2, y: 0)
        case .upperRight: return CGPoint(x: w, y: 0)
        case .middleLeft: return CGPoint(x: 0, y: h / 2)
        case .middleCenter: return CGPoint(x: w / 2, y: h / 2)
        case .middleRight: return CGPoint(x: w, y: h / 2)
        case .lowerLeft: return CGPoint(x: 0, y: h)
        case .lowerCenter: return CGPoint(x: w / 2, y: h)
        case .lowerRight: return CGPoint(x: w, y: h)
        }
    }

    private func cellDiagonal(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        _ from: LegacyAnchor,
        _ to: LegacyAnchor
    ) {
        canvas.line(
            from: anchorPoint(from, m),
            to: anchorPoint(to, m),
            thickness: CGFloat(SpriteThickness.light.pixels(m.boxThickness))
        )
    }

    private func drawCellDiagonalRange(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        switch cp {
        case 0x1FBD0: cellDiagonal(canvas, m, .middleRight, .lowerLeft)
        case 0x1FBD1: cellDiagonal(canvas, m, .upperRight, .middleLeft)
        case 0x1FBD2: cellDiagonal(canvas, m, .upperLeft, .middleRight)
        case 0x1FBD3: cellDiagonal(canvas, m, .middleLeft, .lowerRight)
        case 0x1FBD4: cellDiagonal(canvas, m, .upperLeft, .lowerCenter)
        case 0x1FBD5: cellDiagonal(canvas, m, .upperCenter, .lowerRight)
        case 0x1FBD6: cellDiagonal(canvas, m, .upperRight, .lowerCenter)
        case 0x1FBD7: cellDiagonal(canvas, m, .upperCenter, .lowerLeft)
        case 0x1FBD8:
            cellDiagonal(canvas, m, .upperLeft, .middleCenter)
            cellDiagonal(canvas, m, .middleCenter, .upperRight)
        case 0x1FBD9:
            cellDiagonal(canvas, m, .upperRight, .middleCenter)
            cellDiagonal(canvas, m, .middleCenter, .lowerRight)
        case 0x1FBDA:
            cellDiagonal(canvas, m, .lowerLeft, .middleCenter)
            cellDiagonal(canvas, m, .middleCenter, .lowerRight)
        case 0x1FBDB:
            cellDiagonal(canvas, m, .upperLeft, .middleCenter)
            cellDiagonal(canvas, m, .middleCenter, .lowerLeft)
        case 0x1FBDC:
            cellDiagonal(canvas, m, .upperLeft, .lowerCenter)
            cellDiagonal(canvas, m, .lowerCenter, .upperRight)
        case 0x1FBDD:
            cellDiagonal(canvas, m, .upperRight, .middleLeft)
            cellDiagonal(canvas, m, .middleLeft, .lowerRight)
        case 0x1FBDE:
            cellDiagonal(canvas, m, .lowerLeft, .upperCenter)
            cellDiagonal(canvas, m, .upperCenter, .lowerRight)
        default:
            cellDiagonal(canvas, m, .upperLeft, .middleRight)
            cellDiagonal(canvas, m, .middleRight, .lowerLeft)
        }
    }

    private func drawLegacyCircles(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        switch cp {
        case 0x1FBE0: drawLegacyCircle(canvas, m, .top, filled: false)
        case 0x1FBE1: drawLegacyCircle(canvas, m, .right, filled: false)
        case 0x1FBE2: drawLegacyCircle(canvas, m, .bottom, filled: false)
        case 0x1FBE3: drawLegacyCircle(canvas, m, .left, filled: false)
        case 0x1FBE4: block(canvas, m, .center, .top, .half, .half)
        case 0x1FBE5: block(canvas, m, .center, .bottom, .half, .half)
        case 0x1FBE6: block(canvas, m, .left, .middle, .half, .half)
        case 0x1FBE7: block(canvas, m, .right, .middle, .half, .half)
        case 0x1FBE8: drawLegacyCircle(canvas, m, .top, filled: true)
        case 0x1FBE9: drawLegacyCircle(canvas, m, .right, filled: true)
        case 0x1FBEA: drawLegacyCircle(canvas, m, .bottom, filled: true)
        case 0x1FBEB: drawLegacyCircle(canvas, m, .left, filled: true)
        case 0x1FBEC: drawLegacyCircle(canvas, m, .topRight, filled: true)
        case 0x1FBED: drawLegacyCircle(canvas, m, .bottomLeft, filled: true)
        case 0x1FBEE: drawLegacyCircle(canvas, m, .bottomRight, filled: true)
        default: drawLegacyCircle(canvas, m, .topLeft, filled: true)
        }
    }

    private func drawLegacyCircle(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        _ position: LegacyCirclePosition,
        filled: Bool
    ) {
        let w = CGFloat(m.cellWidth)
        let h = CGFloat(m.cellHeight)
        let x: CGFloat
        let y: CGFloat
        switch position {
        case .top: x = w / 2; y = 0
        case .right: x = w; y = h / 2
        case .bottom: x = w / 2; y = h
        case .left: x = 0; y = h / 2
        case .topRight: x = w; y = 0
        case .bottomLeft: x = 0; y = h
        case .bottomRight: x = w; y = h
        case .topLeft: x = 0; y = 0
        }
        let radius = 0.5 * min(w, h)
        let lineWidth = CGFloat(SpriteThickness.light.pixels(m.boxThickness))
        if filled {
            canvas.fillCircle(cx: x, cy: y, radius: radius)
        } else {
            canvas.strokeCircle(cx: x, cy: y, radius: radius - lineWidth / 2, lineWidth: lineWidth)
        }
        canvas.clearOutsideContent()
    }

    // MARK: - Symbols for Legacy Computing Supplement (U+1CC1B...U+1CEAF)

    func drawLegacySupplement(
        _ cp: UInt32,
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int,
        _ m: TerminalSpriteMetrics
    ) {
        switch cp {
        case 0x1CC1B...0x1CC1E:
            drawSupplementBoxLines(cp, canvas, width, height, m)
        case 0x1CC21...0x1CC2F:
            drawSeparatedQuadrants(cp, canvas, width, height)
        case 0x1CC30...0x1CC3F:
            drawCirclePieces(cp, canvas, width, height, m)
        case 0x1CE00...0x1CE0C:
            drawSupplementCircles(cp, canvas, width, height, m)
        case 0x1CE16...0x1CE19:
            drawSupplementBoxLines(cp, canvas, width, height, m)
        case 0x1CE51...0x1CE8F:
            drawSeparatedSextants(cp, canvas, width, height)
        case 0x1CE90...0x1CEAF:
            drawSixteenthBlocks(cp, canvas, m)
        default:
            break
        }
    }

    private func drawSupplementBoxLines(
        _ cp: UInt32,
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int,
        _ m: TerminalSpriteMetrics
    ) {
        let w = width
        let h = height
        let t = max(1, m.boxThickness)
        switch cp {
        case 0x1CC1B:
            linesChar(canvas, m, BoxLines(right: .light, left: .light))
            canvas.box(w - t, 0, w, h / 2)
        case 0x1CC1C:
            linesChar(canvas, m, BoxLines(right: .light, left: .light))
            canvas.box(w - t, h / 2, w, h)
        case 0x1CC1D:
            canvas.box(0, 0, w, t)
            canvas.box(0, 0, t, h / 2)
        case 0x1CC1E:
            canvas.box(0, h - t, w, h)
            canvas.box(0, h / 2, t, h)
        case 0x1CE16:
            linesChar(canvas, m, BoxLines(up: .light, down: .light))
            canvas.box(w / 2, 0, w, t)
        case 0x1CE17:
            linesChar(canvas, m, BoxLines(up: .light, down: .light))
            canvas.box(w / 2, h - t, w, h)
        case 0x1CE18:
            linesChar(canvas, m, BoxLines(up: .light, down: .light))
            canvas.box(0, 0, w / 2, t)
        default:
            linesChar(canvas, m, BoxLines(up: .light, down: .light))
            canvas.box(0, h - t, w / 2, h)
        }
    }

    private func drawSeparatedQuadrants(
        _ cp: UInt32,
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int
    ) {
        let bits = Int(cp - 0x1CC20) & 0xF
        let gap = max(1, width / 12)
        let midGapX = gap * 2 + width % 2
        let midGapY = gap * 2 + height % 2
        let w = (width - gap * 2 - midGapX) / 2
        let h = (height - gap * 2 - midGapY) / 2
        if bits & 1 != 0 { canvas.box(gap, gap, gap + w, gap + h) }
        if bits & 2 != 0 { canvas.box(gap + w + midGapX, gap, gap + w + midGapX + w, gap + h) }
        if bits & 4 != 0 { canvas.box(gap, gap + h + midGapY, gap + w, gap + h + midGapY + h) }
        if bits & 8 != 0 {
            canvas.box(
                gap + w + midGapX,
                gap + h + midGapY,
                gap + w + midGapX + w,
                gap + h + midGapY + h
            )
        }
    }

    private func drawCirclePieces(
        _ cp: UInt32,
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int,
        _ m: TerminalSpriteMetrics
    ) {
        switch cp {
        case 0x1CC30: circlePiece(canvas, width, height, m, x: 0, y: 0, w: 2, h: 2, .topLeft)
        case 0x1CC31: circlePiece(canvas, width, height, m, x: 1, y: 0, w: 2, h: 2, .topLeft)
        case 0x1CC32: circlePiece(canvas, width, height, m, x: 2, y: 0, w: 2, h: 2, .topRight)
        case 0x1CC33: circlePiece(canvas, width, height, m, x: 3, y: 0, w: 2, h: 2, .topRight)
        case 0x1CC34: circlePiece(canvas, width, height, m, x: 0, y: 1, w: 2, h: 2, .topLeft)
        case 0x1CC35: circlePiece(canvas, width, height, m, x: 0, y: 0, w: 1, h: 1, .topLeft)
        case 0x1CC36: circlePiece(canvas, width, height, m, x: 1, y: 0, w: 1, h: 1, .topRight)
        case 0x1CC37: circlePiece(canvas, width, height, m, x: 3, y: 1, w: 2, h: 2, .topRight)
        case 0x1CC38: circlePiece(canvas, width, height, m, x: 0, y: 2, w: 2, h: 2, .bottomLeft)
        case 0x1CC39: circlePiece(canvas, width, height, m, x: 0, y: 1, w: 1, h: 1, .bottomLeft)
        case 0x1CC3A: circlePiece(canvas, width, height, m, x: 1, y: 1, w: 1, h: 1, .bottomRight)
        case 0x1CC3B: circlePiece(canvas, width, height, m, x: 3, y: 2, w: 2, h: 2, .bottomRight)
        case 0x1CC3C: circlePiece(canvas, width, height, m, x: 0, y: 3, w: 2, h: 2, .bottomLeft)
        case 0x1CC3D: circlePiece(canvas, width, height, m, x: 1, y: 3, w: 2, h: 2, .bottomLeft)
        case 0x1CC3E: circlePiece(canvas, width, height, m, x: 2, y: 3, w: 2, h: 2, .bottomRight)
        default: circlePiece(canvas, width, height, m, x: 3, y: 3, w: 2, h: 2, .bottomRight)
        }
    }

    private func drawSupplementCircles(
        _ cp: UInt32,
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int,
        _ m: TerminalSpriteMetrics
    ) {
        switch cp {
        case 0x1CE00:
            drawLegacyCircle(canvas, m, .left, filled: false)
            drawLegacyCircle(canvas, m, .right, filled: false)
        case 0x1CE01:
            drawLegacyCircle(canvas, m, .top, filled: false)
            drawLegacyCircle(canvas, m, .bottom, filled: false)
        case 0x1CE0B:
            circlePiece(canvas, width, height, m, x: 0, y: 0, w: 1, h: 0.5, .topLeft)
            circlePiece(canvas, width, height, m, x: 0, y: 0, w: 1, h: 0.5, .bottomLeft)
        case 0x1CE0C:
            circlePiece(canvas, width, height, m, x: 1, y: 0, w: 1, h: 0.5, .topRight)
            circlePiece(canvas, width, height, m, x: 1, y: 0, w: 1, h: 0.5, .bottomRight)
        default:
            break
        }
    }

    private func circlePiece(
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int,
        _ m: TerminalSpriteMetrics,
        x: Double,
        y: Double,
        w: Double,
        h: Double,
        _ corner: SpriteCorner
    ) {
        let wdth = Double(width) * w
        let hght = Double(height) * h
        let xp = Double(width) * x
        let yp = Double(height) * y
        let c = (Double(2).squareRoot() - 1.0) * 4.0 / 3.0
        let cw = c * wdth
        let ch = c * hght
        let thick = Double(m.boxThickness)
        let ht = thick * 0.5

        let path = CGMutablePath()
        switch corner {
        case .topLeft:
            path.move(to: CGPoint(x: wdth - xp, y: ht - yp))
            path.addCurve(
                to: CGPoint(x: ht - xp, y: hght - yp),
                control1: CGPoint(x: wdth - cw - xp, y: ht - yp),
                control2: CGPoint(x: ht - xp, y: hght - ch - yp)
            )
        case .topRight:
            path.move(to: CGPoint(x: wdth - xp, y: ht - yp))
            path.addCurve(
                to: CGPoint(x: wdth * 2 - ht - xp, y: hght - yp),
                control1: CGPoint(x: wdth + cw - xp, y: ht - yp),
                control2: CGPoint(x: wdth * 2 - ht - xp, y: hght - ch - yp)
            )
        case .bottomLeft:
            path.move(to: CGPoint(x: ht - xp, y: hght - yp))
            path.addCurve(
                to: CGPoint(x: wdth - xp, y: hght * 2 - ht - yp),
                control1: CGPoint(x: ht - xp, y: hght + ch - yp),
                control2: CGPoint(x: wdth - cw - xp, y: hght * 2 - ht - yp)
            )
        case .bottomRight:
            path.move(to: CGPoint(x: wdth * 2 - ht - xp, y: hght - yp))
            path.addCurve(
                to: CGPoint(x: wdth - xp, y: hght * 2 - ht - yp),
                control1: CGPoint(x: wdth * 2 - ht - xp, y: hght + ch - yp),
                control2: CGPoint(x: wdth + cw - xp, y: hght * 2 - ht - yp)
            )
        }
        canvas.strokePath(path, lineWidth: CGFloat(m.boxThickness), cap: .butt)
        canvas.clearOutsideContent()
    }

    private func drawSeparatedSextants(
        _ cp: UInt32,
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int
    ) {
        let bits = Int(cp - 0x1CE50) & 0x3F
        let gap = max(1, width / 12)
        let midGapX = gap * 2 + width % 2
        let yExtra = height % 3
        let midGapY = gap * 2 + yExtra / 2
        let w = (width - gap * 2 - midGapX) / 2
        let h = (height - gap * 2 - midGapY * 2) / 3
        let hMid = height - gap * 2 - midGapY * 2 - h * 2
        if bits & 1 != 0 { canvas.box(gap, gap, gap + w, gap + h) }
        if bits & 2 != 0 { canvas.box(gap + w + midGapX, gap, gap + w + midGapX + w, gap + h) }
        if bits & 4 != 0 { canvas.box(gap, gap + h + midGapY, gap + w, gap + h + midGapY + hMid) }
        if bits & 8 != 0 {
            canvas.box(gap + w + midGapX, gap + h + midGapY, gap + w + midGapX + w, gap + h + midGapY + hMid)
        }
        if bits & 16 != 0 {
            let top = gap + h + midGapY + hMid + midGapY
            canvas.box(gap, top, gap + w, top + h)
        }
        if bits & 32 != 0 {
            let top = gap + h + midGapY + hMid + midGapY
            canvas.box(gap + w + midGapX, top, gap + w + midGapX + w, top + h)
        }
    }

    private func drawSixteenthBlocks(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        let table: [(Int, Int, Int, Int)] = [
            (0, 1, 0, 1), (1, 2, 0, 1), (2, 3, 0, 1), (3, 4, 0, 1),
            (0, 1, 1, 2), (1, 2, 1, 2), (2, 3, 1, 2), (3, 4, 1, 2),
            (0, 1, 2, 3), (1, 2, 2, 3), (2, 3, 2, 3), (3, 4, 2, 3),
            (0, 1, 3, 4), (1, 2, 3, 4), (2, 3, 3, 4), (3, 4, 3, 4),
            (2, 4, 3, 4), (1, 4, 3, 4), (0, 3, 3, 4), (0, 2, 3, 4),
            (0, 1, 2, 4), (0, 1, 1, 4), (0, 1, 0, 3), (0, 1, 0, 2),
            (0, 2, 0, 1), (0, 3, 0, 1), (1, 4, 0, 1), (2, 4, 0, 1),
            (3, 4, 0, 2), (3, 4, 0, 3), (3, 4, 1, 4), (3, 4, 2, 4),
        ]
        let idx = Int(cp - 0x1CE90)
        guard idx >= 0, idx < table.count else { return }
        let quarters: [SpriteFraction] = [.zero, .quarter, .half, .threeQuarters, .one]
        let entry = table[idx]
        fillFraction(canvas, m, quarters[entry.0], quarters[entry.1], quarters[entry.2], quarters[entry.3])
    }

    static let smoothMosaicTable: [UInt16] = [
        0x01C, 0x02C, 0x01A, 0x02A, 0x019, 0x32A, 0x12A, 0x32C, 0x12C, 0x328, 0x0AC, 0x070,
        0x068, 0x0B0, 0x0A8, 0x130, 0x2A9, 0x0A9, 0x269, 0x069, 0x229, 0x06A, 0x135, 0x125,
        0x133, 0x123, 0x131, 0x203, 0x103, 0x205, 0x105, 0x209, 0x185, 0x159, 0x149, 0x199,
        0x189, 0x119, 0x380, 0x181, 0x340, 0x141, 0x320, 0x143,
    ]
}
