import CoreGraphics
import Foundation

extension TerminalSpriteFace {
    func drawSpecial(
        _ cp: UInt32,
        _ canvas: TerminalSpriteCanvas,
        _ width: Int,
        _ height: Int,
        _ m: TerminalSpriteMetrics
    ) {
        let paddingY = canvas.paddingY
        switch cp {
        case TerminalSpriteSpecial.underline:
            let y = min(m.underlinePosition, max(0, height + paddingY - m.underlineThickness))
            canvas.fillRect(x0: 0, y0: y, x1: width, y1: y + m.underlineThickness)

        case TerminalSpriteSpecial.underlineDouble:
            let y = min(m.underlinePosition, max(0, height + paddingY - 2 * m.underlineThickness))
            let top = max(0, y - m.underlineThickness)
            canvas.fillRect(x0: 0, y0: top, x1: width, y1: top + m.underlineThickness)
            let bottom = y + m.underlineThickness
            canvas.fillRect(x0: 0, y0: bottom, x1: width, y1: bottom + m.underlineThickness)

        case TerminalSpriteSpecial.underlineDotted:
            let floatWidth = CGFloat(width)
            let floatHeight = CGFloat(height)
            let floatPos = CGFloat(m.underlinePosition)
            let floatThick = CGFloat(m.underlineThickness)
            let radius = CGFloat(0.5).squareRoot() * floatThick
            let y = min(floatPos + 0.5 * floatThick, floatHeight + CGFloat(paddingY) - ceil(radius))
            let dotCount = max(
                1.0,
                min(
                    ceil(floatWidth / (4 * radius)),
                    floor(floatWidth / (3 * radius)),
                    floor(floatWidth / (2 * radius + 1))
                )
            )
            let count = max(1, Int(dotCount))
            var x = (floatWidth / dotCount) / 2
            for _ in 0..<count {
                canvas.fillCircle(cx: x, cy: y, radius: radius)
                x += floatWidth / dotCount
            }

        case TerminalSpriteSpecial.underlineDashed:
            let y = min(m.underlinePosition, max(0, height + paddingY - m.underlineThickness))
            let dashWidth = width / 3 + 1
            let dashCount = width / dashWidth + 1
            var i = 0
            while i < dashCount {
                let x = i * dashWidth
                canvas.fillRect(x0: x, y0: y, x1: x + dashWidth, y1: y + m.underlineThickness)
                i += 2
            }

        case TerminalSpriteSpecial.underlineCurly:
            let floatWidth = CGFloat(width)
            let floatHeight = CGFloat(height)
            let floatPos = CGFloat(m.underlinePosition)
            let lineWidth = CGFloat(m.underlineThickness)
            let amplitude = floatWidth / CGFloat.pi
            let top = min(floatPos, floatHeight + CGFloat(paddingY) - amplitude - lineWidth)
            let bottom = top + amplitude
            let r: CGFloat = 0.4
            let center = 0.5 * floatWidth
            canvas.strokeCubic(
                start: CGPoint(x: 0, y: bottom),
                curve1: (
                    control1: CGPoint(x: center * r, y: bottom),
                    control2: CGPoint(x: center - center * r, y: top),
                    end: CGPoint(x: center, y: top)
                ),
                curve2: (
                    control1: CGPoint(x: center + center * r, y: top),
                    control2: CGPoint(x: floatWidth - center * r, y: bottom),
                    end: CGPoint(x: floatWidth, y: bottom)
                ),
                lineWidth: lineWidth,
                cap: .round
            )

        case TerminalSpriteSpecial.strikethrough:
            canvas.fillRect(
                x0: 0,
                y0: m.strikethroughPosition,
                x1: width,
                y1: m.strikethroughPosition + m.strikethroughThickness
            )

        case TerminalSpriteSpecial.overline:
            let y = max(m.overlinePosition, -paddingY)
            canvas.fillRect(x0: 0, y0: y, x1: width, y1: y + m.overlineThickness)

        case TerminalSpriteSpecial.cursorRect:
            canvas.fillRect(x0: 0, y0: 0, x1: width, y1: height)

        case TerminalSpriteSpecial.cursorHollowRect:
            let thickness = m.cursorThickness
            canvas.fillRect(x0: 0, y0: 0, x1: width, y1: height)
            let innerX = thickness
            let innerY = thickness
            let innerW = max(0, width - thickness * 2)
            let innerH = max(0, height - thickness * 2)
            if innerW > 0 && innerH > 0 {
                canvas.fillRect(x0: innerX, y0: innerY, x1: innerX + innerW, y1: innerY + innerH, value: 0)
            }

        case TerminalSpriteSpecial.cursorBar:
            let x = -((m.cursorThickness + 1) / 2)
            canvas.fillRect(x0: x, y0: 0, x1: x + m.cursorThickness, y1: height)

        case TerminalSpriteSpecial.cursorUnderline:
            let y = min(m.underlinePosition, max(0, height + paddingY - m.underlineThickness))
            canvas.fillRect(x0: 0, y0: y, x1: width, y1: y + m.cursorThickness)

        default:
            break
        }
    }
}
