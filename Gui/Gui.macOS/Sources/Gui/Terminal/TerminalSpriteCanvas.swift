import CoreGraphics
import Foundation

/// Grayscale coverage canvas for built-in sprites. Coordinates are cell
/// pixels with the origin at the top-left; padding surrounds the cell so
/// strokes can overshoot without clipping.
final class TerminalSpriteCanvas {
    let width: Int
    let height: Int
    let paddingX: Int
    let paddingY: Int
    let pixelWidth: Int
    let pixelHeight: Int

    private let buffer: UnsafeMutablePointer<UInt8>
    private var ctx: CGContext?

    init(width: Int, height: Int, paddingX: Int, paddingY: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
        self.paddingX = max(0, paddingX)
        self.paddingY = max(0, paddingY)
        let totalWidth = self.width + 2 * self.paddingX
        let totalHeight = self.height + 2 * self.paddingY
        self.pixelWidth = totalWidth
        self.pixelHeight = totalHeight
        let count = totalWidth * totalHeight
        let raw = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        raw.initialize(repeating: 0, count: count)
        self.buffer = raw

        let context = CGContext(
            data: raw,
            width: totalWidth,
            height: totalHeight,
            bitsPerComponent: 8,
            bytesPerRow: totalWidth,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        )
        context?.translateBy(x: CGFloat(self.paddingX), y: CGFloat(totalHeight - self.paddingY))
        context?.scaleBy(x: 1, y: -1)
        context?.setAllowsAntialiasing(true)
        context?.setShouldAntialias(true)
        self.ctx = context
    }

    deinit {
        ctx = nil
        buffer.deallocate()
    }

    func snapshot() -> [UInt8] {
        Array(UnsafeBufferPointer(start: buffer, count: pixelWidth * pixelHeight))
    }

    // MARK: - Pixel primitives

    func setPixel(x: Int, y: Int, value: UInt8 = 255) {
        let px = x + paddingX
        let py = y + paddingY
        guard px >= 0, px < pixelWidth, py >= 0, py < pixelHeight else { return }
        buffer[py * pixelWidth + px] = value
    }

    func fillRect(x0: Int, y0: Int, x1: Int, y1: Int, value: UInt8 = 255) {
        let minX = min(x0, x1)
        let maxX = max(x0, x1)
        let minY = min(y0, y1)
        let maxY = max(y0, y1)
        guard maxX > minX, maxY > minY else { return }
        let startX = max(0, minX + paddingX)
        let endX = min(pixelWidth, maxX + paddingX)
        let startY = max(0, minY + paddingY)
        let endY = min(pixelHeight, maxY + paddingY)
        guard startX < endX, startY < endY else { return }
        for py in startY..<endY {
            let row = buffer + py * pixelWidth
            for px in startX..<endX {
                row[px] = value
            }
        }
    }

    func box(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ value: UInt8 = 255) {
        fillRect(x0: x0, y0: y0, x1: x1, y1: y1, value: value)
    }

    func flipHorizontal() {
        for py in 0..<pixelHeight {
            let row = buffer + py * pixelWidth
            var left = 0
            var right = pixelWidth - 1
            while left < right {
                let tmp = row[left]
                row[left] = row[right]
                row[right] = tmp
                left += 1
                right -= 1
            }
        }
    }

    // MARK: - Path primitives

    private func applyColor(_ value: UInt8) {
        ctx?.setFillColor(gray: CGFloat(value) / 255.0, alpha: 1.0)
        ctx?.setStrokeColor(gray: CGFloat(value) / 255.0, alpha: 1.0)
    }

    func fillPath(_ path: CGPath, value: UInt8 = 255) {
        guard let ctx else { return }
        applyColor(value)
        ctx.addPath(path)
        ctx.fillPath()
    }

    func strokePath(
        _ path: CGPath,
        lineWidth: CGFloat,
        value: UInt8 = 255,
        cap: CGLineCap = .butt,
        join: CGLineJoin = .miter
    ) {
        guard let ctx else { return }
        applyColor(value)
        ctx.setLineWidth(max(0.25, lineWidth))
        ctx.setLineCap(cap)
        ctx.setLineJoin(join)
        ctx.addPath(path)
        ctx.strokePath()
    }

    func innerStrokePath(_ path: CGPath, lineWidth: CGFloat, value: UInt8 = 255) {
        guard let ctx else { return }
        ctx.saveGState()
        applyColor(value)
        ctx.addPath(path)
        ctx.clip()
        ctx.addPath(path)
        ctx.setLineWidth(max(0.25, lineWidth * 2.0))
        ctx.setLineCap(.butt)
        ctx.strokePath()
        ctx.restoreGState()
    }

    func line(from: CGPoint, to: CGPoint, thickness: CGFloat, value: UInt8 = 255) {
        let path = CGMutablePath()
        path.move(to: from)
        path.addLine(to: to)
        strokePath(path, lineWidth: thickness, value: value)
    }

    /// Invert the cell area only; padding stays untouched so the sprite
    /// still composites like a normal cell-sized glyph.
    func invertContent() {
        let x0 = paddingX
        let x1 = paddingX + width
        let y0 = paddingY
        let y1 = paddingY + height
        for py in y0..<min(y1, pixelHeight) {
            let row = buffer + py * pixelWidth
            for px in x0..<min(x1, pixelWidth) {
                row[px] = 255 - row[px]
            }
        }
    }

    /// Equivalent to Ghostty's clip-to-cell: drop anything drawn outside
    /// the cell bounds, including antialiased overshoot into the padding.
    func clearOutsideContent() {
        let x0 = paddingX
        let x1 = paddingX + width
        let y0 = paddingY
        let y1 = paddingY + height
        for py in 0..<pixelHeight {
            let row = buffer + py * pixelWidth
            if py < y0 || py >= y1 {
                for px in 0..<pixelWidth { row[px] = 0 }
            } else {
                for px in 0..<min(x0, pixelWidth) { row[px] = 0 }
                for px in max(0, min(x1, pixelWidth))..<pixelWidth { row[px] = 0 }
            }
        }
    }

    func strokeCircle(cx: CGFloat, cy: CGFloat, radius: CGFloat, lineWidth: CGFloat, value: UInt8 = 255) {
        guard let ctx, radius > 0 else { return }
        applyColor(value)
        ctx.setLineWidth(max(0.25, lineWidth))
        ctx.addArc(center: CGPoint(x: cx, y: cy), radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        ctx.closePath()
        ctx.strokePath()
    }

    func fillCircle(cx: CGFloat, cy: CGFloat, radius: CGFloat, value: UInt8 = 255) {
        guard let ctx, radius > 0 else { return }
        applyColor(value)
        ctx.fillEllipse(in: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2))
    }

    func strokeCubic(
        start: CGPoint,
        curve1: (control1: CGPoint, control2: CGPoint, end: CGPoint),
        curve2: (control1: CGPoint, control2: CGPoint, end: CGPoint),
        lineWidth: CGFloat,
        cap: CGLineCap = .butt,
        value: UInt8 = 255
    ) {
        let path = CGMutablePath()
        path.move(to: start)
        path.addCurve(to: curve1.end, control1: curve1.control1, control2: curve1.control2)
        path.addCurve(to: curve2.end, control1: curve2.control1, control2: curve2.control2)
        strokePath(path, lineWidth: lineWidth, value: value, cap: cap)
    }

    func triangle(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, value: UInt8 = 255) {
        let path = CGMutablePath()
        path.move(to: p0)
        path.addLine(to: p1)
        path.addLine(to: p2)
        path.closeSubpath()
        fillPath(path, value: value)
    }

    func quad(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, value: UInt8 = 255) {
        let path = CGMutablePath()
        path.move(to: p0)
        path.addLine(to: p1)
        path.addLine(to: p2)
        path.addLine(to: p3)
        path.closeSubpath()
        fillPath(path, value: value)
    }
}
