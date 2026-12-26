import CoreGraphics
import Foundation

enum BoxLineStyle: UInt8 {
    case none = 0
    case light = 1
    case heavy = 2
    case double = 3
}

struct BoxLines {
    var up: BoxLineStyle = .none
    var right: BoxLineStyle = .none
    var down: BoxLineStyle = .none
    var left: BoxLineStyle = .none

    init(encoded: UInt8) {
        up = BoxLineStyle(rawValue: encoded & 0x03) ?? .none
        right = BoxLineStyle(rawValue: (encoded >> 2) & 0x03) ?? .none
        down = BoxLineStyle(rawValue: (encoded >> 4) & 0x03) ?? .none
        left = BoxLineStyle(rawValue: (encoded >> 6) & 0x03) ?? .none
    }

    init(up: BoxLineStyle = .none, right: BoxLineStyle = .none, down: BoxLineStyle = .none, left: BoxLineStyle = .none) {
        self.up = up
        self.right = right
        self.down = down
        self.left = left
    }
}

extension TerminalSpriteFace {
    // MARK: - Box Drawing (U+2500...U+257F)

    func drawBox(_ cp: UInt32, _ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        switch cp {
        case 0x2504:
            dashHorizontal(canvas, m, count: 3, thick: .light, desiredGap: max(4, SpriteThickness.light.pixels(m.boxThickness)))
        case 0x2505:
            dashHorizontal(canvas, m, count: 3, thick: .heavy, desiredGap: max(4, SpriteThickness.light.pixels(m.boxThickness)))
        case 0x2506:
            dashVertical(canvas, m, count: 3, thick: .light, desiredGap: max(4, SpriteThickness.light.pixels(m.boxThickness)))
        case 0x2507:
            dashVertical(canvas, m, count: 3, thick: .heavy, desiredGap: max(4, SpriteThickness.light.pixels(m.boxThickness)))
        case 0x2508:
            dashHorizontal(canvas, m, count: 4, thick: .light, desiredGap: max(4, SpriteThickness.light.pixels(m.boxThickness)))
        case 0x2509:
            dashHorizontal(canvas, m, count: 4, thick: .heavy, desiredGap: max(4, SpriteThickness.light.pixels(m.boxThickness)))
        case 0x250A:
            dashVertical(canvas, m, count: 4, thick: .light, desiredGap: max(4, SpriteThickness.light.pixels(m.boxThickness)))
        case 0x250B:
            dashVertical(canvas, m, count: 4, thick: .heavy, desiredGap: max(4, SpriteThickness.light.pixels(m.boxThickness)))
        case 0x254C:
            dashHorizontal(canvas, m, count: 2, thick: .light, desiredGap: SpriteThickness.light.pixels(m.boxThickness))
        case 0x254D:
            dashHorizontal(canvas, m, count: 2, thick: .heavy, desiredGap: SpriteThickness.heavy.pixels(m.boxThickness))
        case 0x254E:
            dashVertical(canvas, m, count: 2, thick: .light, desiredGap: SpriteThickness.heavy.pixels(m.boxThickness))
        case 0x254F:
            dashVertical(canvas, m, count: 2, thick: .heavy, desiredGap: SpriteThickness.heavy.pixels(m.boxThickness))
        case 0x256D:
            drawArc(canvas, m, .bottomRight, .light)
        case 0x256E:
            drawArc(canvas, m, .bottomLeft, .light)
        case 0x256F:
            drawArc(canvas, m, .topLeft, .light)
        case 0x2570:
            drawArc(canvas, m, .topRight, .light)
        case 0x2571:
            diagonalUpperRightToLowerLeft(canvas, m)
        case 0x2572:
            diagonalUpperLeftToLowerRight(canvas, m)
        case 0x2573:
            diagonalUpperRightToLowerLeft(canvas, m)
            diagonalUpperLeftToLowerRight(canvas, m)
        default:
            if let encoded = Self.boxLineTable[cp] {
                linesChar(canvas, m, BoxLines(encoded: encoded))
            }
        }
    }

    func linesChar(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics, _ lines: BoxLines) {
        let lightPx = SpriteThickness.light.pixels(m.boxThickness)
        let heavyPx = SpriteThickness.heavy.pixels(m.boxThickness)

        let hLightTop = max(0, m.cellHeight - lightPx) / 2
        let hLightBottom = hLightTop + lightPx
        let hHeavyTop = max(0, m.cellHeight - heavyPx) / 2
        let hHeavyBottom = hHeavyTop + heavyPx
        let hDoubleTop = max(0, hLightTop - lightPx)
        let hDoubleBottom = hLightBottom + lightPx

        let vLightLeft = max(0, m.cellWidth - lightPx) / 2
        let vLightRight = vLightLeft + lightPx
        let vHeavyLeft = max(0, m.cellWidth - heavyPx) / 2
        let vHeavyRight = vHeavyLeft + heavyPx
        let vDoubleLeft = max(0, vLightLeft - lightPx)
        let vDoubleRight = vLightRight + lightPx

        let upBottom: Int
        if lines.left == .heavy || lines.right == .heavy {
            upBottom = hHeavyBottom
        } else if lines.left != lines.right || lines.down == lines.up {
            if lines.left == .double || lines.right == .double {
                upBottom = hDoubleBottom
            } else {
                upBottom = hLightBottom
            }
        } else if lines.left == .none && lines.right == .none {
            upBottom = hLightBottom
        } else {
            upBottom = hLightTop
        }

        let downTop: Int
        if lines.left == .heavy || lines.right == .heavy {
            downTop = hHeavyTop
        } else if lines.left != lines.right || lines.up == lines.down {
            if lines.left == .double || lines.right == .double {
                downTop = hDoubleTop
            } else {
                downTop = hLightTop
            }
        } else if lines.left == .none && lines.right == .none {
            downTop = hLightTop
        } else {
            downTop = hLightBottom
        }

        let leftRight: Int
        if lines.up == .heavy || lines.down == .heavy {
            leftRight = vHeavyRight
        } else if lines.up != lines.down || lines.left == lines.right {
            if lines.up == .double || lines.down == .double {
                leftRight = vDoubleRight
            } else {
                leftRight = vLightRight
            }
        } else if lines.up == .none && lines.down == .none {
            leftRight = vLightRight
        } else {
            leftRight = vLightLeft
        }

        let rightLeft: Int
        if lines.up == .heavy || lines.down == .heavy {
            rightLeft = vHeavyLeft
        } else if lines.up != lines.down || lines.right == lines.left {
            if lines.up == .double || lines.down == .double {
                rightLeft = vDoubleLeft
            } else {
                rightLeft = vLightLeft
            }
        } else if lines.up == .none && lines.down == .none {
            rightLeft = vLightLeft
        } else {
            rightLeft = vLightRight
        }

        switch lines.up {
        case .none:
            break
        case .light:
            canvas.box(vLightLeft, 0, vLightRight, upBottom)
        case .heavy:
            canvas.box(vHeavyLeft, 0, vHeavyRight, upBottom)
        case .double:
            let leftBottom = lines.left == .double ? hLightTop : upBottom
            let rightBottom = lines.right == .double ? hLightTop : upBottom
            canvas.box(vDoubleLeft, 0, vLightLeft, leftBottom)
            canvas.box(vLightRight, 0, vDoubleRight, rightBottom)
        }

        switch lines.right {
        case .none:
            break
        case .light:
            canvas.box(rightLeft, hLightTop, m.cellWidth, hLightBottom)
        case .heavy:
            canvas.box(rightLeft, hHeavyTop, m.cellWidth, hHeavyBottom)
        case .double:
            let topLeft = lines.up == .double ? vLightRight : rightLeft
            let bottomLeft = lines.down == .double ? vLightRight : rightLeft
            canvas.box(topLeft, hDoubleTop, m.cellWidth, hLightTop)
            canvas.box(bottomLeft, hLightBottom, m.cellWidth, hDoubleBottom)
        }

        switch lines.down {
        case .none:
            break
        case .light:
            canvas.box(vLightLeft, downTop, vLightRight, m.cellHeight)
        case .heavy:
            canvas.box(vHeavyLeft, downTop, vHeavyRight, m.cellHeight)
        case .double:
            let leftTop = lines.left == .double ? hLightBottom : downTop
            let rightTop = lines.right == .double ? hLightBottom : downTop
            canvas.box(vDoubleLeft, leftTop, vLightLeft, m.cellHeight)
            canvas.box(vLightRight, rightTop, vDoubleRight, m.cellHeight)
        }

        switch lines.left {
        case .none:
            break
        case .light:
            canvas.box(0, hLightTop, leftRight, hLightBottom)
        case .heavy:
            canvas.box(0, hHeavyTop, leftRight, hHeavyBottom)
        case .double:
            let topRight = lines.up == .double ? vLightLeft : leftRight
            let bottomRight = lines.down == .double ? vLightLeft : leftRight
            canvas.box(0, hDoubleTop, topRight, hLightTop)
            canvas.box(0, hLightBottom, bottomRight, hDoubleBottom)
        }
    }

    func diagonalUpperRightToLowerLeft(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        let w = Double(m.cellWidth)
        let h = Double(m.cellHeight)
        let slopeX = min(1.0, w / h)
        let slopeY = min(1.0, h / w)
        canvas.line(
            from: CGPoint(x: w + 0.5 * slopeX, y: -0.5 * slopeY),
            to: CGPoint(x: -0.5 * slopeX, y: h + 0.5 * slopeY),
            thickness: CGFloat(SpriteThickness.light.pixels(m.boxThickness))
        )
    }

    func diagonalUpperLeftToLowerRight(_ canvas: TerminalSpriteCanvas, _ m: TerminalSpriteMetrics) {
        let w = Double(m.cellWidth)
        let h = Double(m.cellHeight)
        let slopeX = min(1.0, w / h)
        let slopeY = min(1.0, h / w)
        canvas.line(
            from: CGPoint(x: -0.5 * slopeX, y: -0.5 * slopeY),
            to: CGPoint(x: w + 0.5 * slopeX, y: h + 0.5 * slopeY),
            thickness: CGFloat(SpriteThickness.light.pixels(m.boxThickness))
        )
    }

    func drawArc(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        _ corner: SpriteCorner,
        _ thickness: SpriteThickness
    ) {
        let thick = thickness.pixels(m.boxThickness)
        let w = Double(m.cellWidth)
        let h = Double(m.cellHeight)
        let thickF = Double(thick)
        let centerX = Double(max(0, m.cellWidth - thick) / 2) + thickF / 2
        let centerY = Double(max(0, m.cellHeight - thick) / 2) + thickF / 2
        let r = min(w, h) / 2
        let s = 0.25

        let path = CGMutablePath()
        switch corner {
        case .topLeft:
            path.move(to: CGPoint(x: centerX, y: 0))
            path.addLine(to: CGPoint(x: centerX, y: centerY - r))
            path.addCurve(
                to: CGPoint(x: centerX - r, y: centerY),
                control1: CGPoint(x: centerX, y: centerY - s * r),
                control2: CGPoint(x: centerX - s * r, y: centerY)
            )
            path.addLine(to: CGPoint(x: 0, y: centerY))
        case .topRight:
            path.move(to: CGPoint(x: centerX, y: 0))
            path.addLine(to: CGPoint(x: centerX, y: centerY - r))
            path.addCurve(
                to: CGPoint(x: centerX + r, y: centerY),
                control1: CGPoint(x: centerX, y: centerY - s * r),
                control2: CGPoint(x: centerX + s * r, y: centerY)
            )
            path.addLine(to: CGPoint(x: w, y: centerY))
        case .bottomLeft:
            path.move(to: CGPoint(x: centerX, y: h))
            path.addLine(to: CGPoint(x: centerX, y: centerY + r))
            path.addCurve(
                to: CGPoint(x: centerX - r, y: centerY),
                control1: CGPoint(x: centerX, y: centerY + s * r),
                control2: CGPoint(x: centerX - s * r, y: centerY)
            )
            path.addLine(to: CGPoint(x: 0, y: centerY))
        case .bottomRight:
            path.move(to: CGPoint(x: centerX, y: h))
            path.addLine(to: CGPoint(x: centerX, y: centerY + r))
            path.addCurve(
                to: CGPoint(x: centerX + r, y: centerY),
                control1: CGPoint(x: centerX, y: centerY + s * r),
                control2: CGPoint(x: centerX + s * r, y: centerY)
            )
            path.addLine(to: CGPoint(x: w, y: centerY))
        }
        canvas.strokePath(path, lineWidth: CGFloat(thick))
    }

    private func dashHorizontal(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        count: Int,
        thick: SpriteThickness,
        desiredGap: Int
    ) {
        let thickPx = thick.pixels(m.boxThickness)
        if m.cellWidth < count + count {
            hlineMiddle(canvas, m, .light)
            return
        }
        let gapWidth = min(desiredGap, m.cellWidth / (2 * count))
        let totalGap = count * gapWidth
        let totalDash = m.cellWidth - totalGap
        let dashWidth = totalDash / count
        var remaining = totalDash % count
        let y = max(0, m.cellHeight - thickPx) / 2
        var x = gapWidth / 2
        for _ in 0..<count {
            var x1 = x + dashWidth
            if remaining > 0 {
                remaining -= 1
                x1 += 1
            }
            hline(canvas, x, x1, y, thickPx)
            x = x1 + gapWidth
        }
    }

    private func dashVertical(
        _ canvas: TerminalSpriteCanvas,
        _ m: TerminalSpriteMetrics,
        count: Int,
        thick: SpriteThickness,
        desiredGap: Int
    ) {
        let thickPx = thick.pixels(m.boxThickness)
        if m.cellHeight < count + count {
            vlineMiddle(canvas, m, .light)
            return
        }
        let gapHeight = min(desiredGap, m.cellHeight / (2 * count))
        let totalGap = count * gapHeight
        let totalDash = m.cellHeight - totalGap
        let dashHeight = totalDash / count
        var remaining = totalDash % count
        let x = max(0, m.cellWidth - thickPx) / 2
        var y = 0
        for _ in 0..<count {
            var y1 = y + dashHeight
            if remaining > 0 {
                remaining -= 1
                y1 += 1
            }
            vline(canvas, y, y1, x, thickPx)
            y = y1 + gapHeight
        }
    }
}
