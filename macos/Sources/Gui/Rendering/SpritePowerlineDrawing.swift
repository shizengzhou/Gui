import CoreGraphics
import Foundation

extension TerminalSpriteFace {
    // MARK: - Powerline (U+E0B0...U+E0D4)

    func drawPowerline(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ width: Int, _ height: Int, _ m: TerminalSpriteMetrics) {
        let w = CGFloat(width)
        let h = CGFloat(height)
        switch cp {
        case 0xE0B0:
            canvas.triangle(CGPoint(x: 0, y: 0), CGPoint(x: w, y: h / 2), CGPoint(x: 0, y: h))
        case 0xE0B2:
            canvas.triangle(CGPoint(x: w, y: 0), CGPoint(x: 0, y: h / 2), CGPoint(x: w, y: h))
        case 0xE0B8:
            canvas.triangle(CGPoint(x: 0, y: 0), CGPoint(x: w, y: h), CGPoint(x: 0, y: h))
        case 0xE0BA:
            canvas.triangle(CGPoint(x: w, y: 0), CGPoint(x: w, y: h), CGPoint(x: 0, y: h))
        case 0xE0BC:
            canvas.triangle(CGPoint(x: 0, y: 0), CGPoint(x: w, y: 0), CGPoint(x: 0, y: h))
        case 0xE0BE:
            canvas.triangle(CGPoint(x: 0, y: 0), CGPoint(x: w, y: 0), CGPoint(x: w, y: h))
        case 0xE0B1:
            powerlineChevron(canvas, width: width, height: height, m: m)
        case 0xE0B3:
            powerlineChevron(canvas, width: width, height: height, m: m)
            canvas.flipHorizontal()
        case 0xE0B9:
            diagonalUpperLeftToLowerRight(canvas, m)
        case 0xE0BB, 0xE0BD:
            diagonalUpperRightToLowerLeft(canvas, m)
        case 0xE0BF:
            diagonalUpperLeftToLowerRight(canvas, m)
        case 0xE0B4:
            powerlineRound(canvas, width: width, height: height)
        case 0xE0B6:
            powerlineRound(canvas, width: width, height: height)
            canvas.flipHorizontal()
        case 0xE0B5:
            powerlineRoundStroke(canvas, width: width, height: height, m: m)
        case 0xE0B7:
            powerlineRoundStroke(canvas, width: width, height: height, m: m)
            canvas.flipHorizontal()
        case 0xE0D2:
            powerlineDoubleChevron(canvas, width: width, height: height, m: m)
        case 0xE0D4:
            powerlineDoubleChevron(canvas, width: width, height: height, m: m)
            canvas.flipHorizontal()
        default:
            break
        }
    }

    private func powerlineChevron(_ canvas: TerminalSpriteCanvas, width: Int, height: Int, m: TerminalSpriteMetrics) {
        let w = CGFloat(width)
        let h = CGFloat(height)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: w, y: h / 2))
        path.addLine(to: CGPoint(x: 0, y: h))
        canvas.strokePath(path, lineWidth: CGFloat(SpriteThickness.light.pixels(m.boxThickness)))
    }

    private func powerlineRound(_ canvas: TerminalSpriteCanvas, width: Int, height: Int) {
        let w = CGFloat(width)
        let h = CGFloat(height)
        let c = (sqrt(2.0) - 1.0) * 4.0 / 3.0
        let radius = min(w, h / 2)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addCurve(
            to: CGPoint(x: radius, y: radius),
            control1: CGPoint(x: radius * c, y: 0),
            control2: CGPoint(x: radius, y: radius - radius * c)
        )
        path.addLine(to: CGPoint(x: radius, y: h - radius))
        path.addCurve(
            to: CGPoint(x: 0, y: h),
            control1: CGPoint(x: radius, y: h - radius + radius * c),
            control2: CGPoint(x: radius * c, y: h)
        )
        path.closeSubpath()
        canvas.fillPath(path)
    }

    private func powerlineRoundStroke(_ canvas: TerminalSpriteCanvas, width: Int, height: Int, m: TerminalSpriteMetrics) {
        let w = CGFloat(width)
        let h = CGFloat(height)
        let c = (sqrt(2.0) - 1.0) * 4.0 / 3.0
        let radius = min(w, h / 2)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: 1, y: 0))
        path.addCurve(
            to: CGPoint(x: radius, y: radius),
            control1: CGPoint(x: radius * c, y: 0),
            control2: CGPoint(x: radius, y: radius - radius * c)
        )
        path.addLine(to: CGPoint(x: radius, y: h - radius))
        path.addCurve(
            to: CGPoint(x: 1, y: h),
            control1: CGPoint(x: radius, y: h - radius + radius * c),
            control2: CGPoint(x: radius * c, y: h)
        )
        path.addLine(to: CGPoint(x: 0, y: h))
        canvas.innerStrokePath(path, lineWidth: CGFloat(m.boxThickness))
    }

    private func powerlineDoubleChevron(_ canvas: TerminalSpriteCanvas, width: Int, height: Int, m: TerminalSpriteMetrics) {
        let w = CGFloat(width)
        let h = CGFloat(height)
        let t = CGFloat(m.boxThickness)
        let top = CGMutablePath()
        top.move(to: CGPoint(x: 0, y: 0))
        top.addLine(to: CGPoint(x: w, y: 0))
        top.addLine(to: CGPoint(x: w / 2, y: h / 2 - t / 2))
        top.addLine(to: CGPoint(x: 0, y: h / 2 - t / 2))
        top.closeSubpath()
        canvas.fillPath(top)

        let bottom = CGMutablePath()
        bottom.move(to: CGPoint(x: 0, y: h))
        bottom.addLine(to: CGPoint(x: w, y: h))
        bottom.addLine(to: CGPoint(x: w / 2, y: h / 2 + t / 2))
        bottom.addLine(to: CGPoint(x: 0, y: h / 2 + t / 2))
        bottom.closeSubpath()
        canvas.fillPath(bottom)
    }

    // MARK: - Branch Drawing (U+F5D0...U+F60D)

    func fadingLine(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, _ to: SpriteEdge, _ thickness: SpriteThickness) {
        let thickPx = thickness.pixels(m.boxThickness)
        let hTop = max(0, m.cellHeight - thickPx) / 2
        let hBottom = hTop + thickPx
        let vLeft = max(0, m.cellWidth - thickPx) / 2
        let vRight = vLeft + thickPx

        var color: Double
        let inc: Double
        switch to {
        case .top:
            color = 0.0
            inc = 255.0 / Double(m.cellHeight)
        case .bottom:
            color = 255.0
            inc = -255.0 / Double(m.cellHeight)
        case .left:
            color = 0.0
            inc = 255.0 / Double(m.cellWidth)
        case .right:
            color = 255.0
            inc = -255.0 / Double(m.cellWidth)
        }

        switch to {
        case .top, .bottom:
            for y in 0..<m.cellHeight {
                let value = UInt8(max(0, min(255, Int(color.rounded()))))
                for x in vLeft..<vRight {
                    canvas.setPixel(x: x, y: y, value: value)
                }
                color += inc
            }
        case .left, .right:
            for x in 0..<m.cellWidth {
                let value = UInt8(max(0, min(255, Int(color.rounded()))))
                for y in hTop..<hBottom {
                    canvas.setPixel(x: x, y: y, value: value)
                }
                color += inc
            }
        }
    }

    func branchNode(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        up: Bool,
        right: Bool,
        down: Bool,
        left: Bool,
        filled: Bool
    ) {
        let thickPx = SpriteThickness.light.pixels(m.boxThickness)
        let hTop = max(0, m.cellHeight - thickPx) / 2
        let hBottom = hTop + thickPx
        let vLeft = max(0, m.cellWidth - thickPx) / 2
        let vRight = vLeft + thickPx
        let cx = Double(vLeft) + Double(thickPx) / 2
        let cy = Double(hTop) + Double(thickPx) / 2
        let r = min(min(cx, cy), min(Double(m.cellWidth) - cx, Double(m.cellHeight) - cy))
        let thickF = Double(thickPx)

        if up {
            canvas.box(vLeft, 0, vRight, Int(ceil(cy - r + thickF / 2)))
        }
        if right {
            canvas.box(Int(floor(cx + r - thickF / 2)), hTop, m.cellWidth, hBottom)
        }
        if down {
            canvas.box(vLeft, Int(floor(cy + r - thickF / 2)), vRight, m.cellHeight)
        }
        if left {
            canvas.box(0, hTop, Int(ceil(cx - r + thickF / 2)), hBottom)
        }

        if filled {
            let circle = CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r), transform: nil)
            canvas.fillPath(circle)
        } else {
            let radius = max(0, r - thickF / 2)
            let circle = CGPath(ellipseIn: CGRect(x: cx - radius, y: cy - radius, width: 2 * radius, height: 2 * radius), transform: nil)
            canvas.strokePath(circle, lineWidth: CGFloat(thickPx), cap: .butt, join: .miter)
        }
    }
}
