import Foundation

public enum WindowPaddingColorMode: String, Sendable {
    case background
    case extend
    case extendAlways = "extend-always"
}

struct TerminalPaddingRect: Equatable {
    var x: Float
    var y: Float
    var width: Float
    var height: Float
    var color: UInt32
}

struct TerminalPaddingBalance: Equatable {
    var top: Int
    var bottom: Int
    var left: Int
    var right: Int
}

/// Port of Ghostty's `renderer.size.Padding.balanced` and
/// `Size.balancePadding`.
enum TerminalPaddingBalancer {
    static func balanced(
        viewportWidth: Int,
        viewportHeight: Int,
        cols: Int,
        rows: Int,
        cellWidth: Int,
        cellHeight: Int,
        explicit: TerminalPaddingBalance,
        mode: WindowPaddingBalance
    ) -> TerminalPaddingBalance {
        guard mode != .disabled else { return explicit }
        guard cellWidth > 0, cellHeight > 0, cols > 0, rows > 0 else {
            return TerminalPaddingBalance(top: 0, bottom: 0, left: 0, right: 0)
        }
        let spaceRight = viewportWidth - cols * cellWidth
        let spaceBottom = viewportHeight - rows * cellHeight
        let padRight = max(0, spaceRight / 2)
        let padBottom = max(0, spaceBottom / 2)
        var result = TerminalPaddingBalance(
            top: padBottom,
            bottom: padBottom,
            left: padRight,
            right: padRight
        )
        if mode == .enabled {
            let maxTop = (explicit.left + explicit.right + cellWidth) / 2
            let shift = max(0, result.top - maxTop)
            result.top -= shift
            result.bottom += shift
        }
        return result
    }
}

/// Ghostty's `window-padding-color` rules: padding extension geometry and the
/// row heuristic that disables vertical extension in `extend` mode.
enum TerminalPaddingExtension {
    static func rowNeverExtendBg(
        cells: [TerminalCell],
        cols: Int,
        defaultBg: Rgb,
        semanticPrompt: Bool = false
    ) -> Bool {
        // Ghostty's row heuristic starts with the row's semantic prompt mark:
        // prompt and prompt-continuation rows never extend their background.
        if semanticPrompt { return true }
        guard cols > 0 else { return true }
        var covered = [Bool](repeating: false, count: cols)
        for cell in cells {
            if containsPowerline(cell.text) { return true }
            let start = max(0, cell.col)
            let end = min(cols, cell.col + max(1, cell.width))
            guard start < end else { continue }
            guard let bg = cell.bg, bg != defaultBg else { return true }
            for col in start..<end {
                covered[col] = true
            }
        }
        return covered.contains(false)
    }

    private static func containsPowerline(_ text: String) -> Bool {
        for scalar in text.unicodeScalars {
            let value = scalar.value
            if (0xE0B0...0xE0C8).contains(value)
                || value == 0xE0CA
                || (0xE0CC...0xE0D2).contains(value)
                || value == 0xE0D4
            {
                return true
            }
        }
        return false
    }

    /// Builds the background extension rectangles for the window padding and
    /// the leftover area beyond the grid. `colorAt` resolves the composed
    /// background of a grid cell (row, column), or nil when it is transparent
    /// (default background with no overlays).
    static func makeRects(
        viewportWidth: CGFloat,
        viewportHeight: CGFloat,
        originX: CGFloat,
        originY: CGFloat,
        cols: Int,
        rows: Int,
        cellW: CGFloat,
        cellH: CGFloat,
        mode: WindowPaddingColorMode,
        topNeverExtend: Bool,
        bottomNeverExtend: Bool,
        colorAt: (Int, Int) -> UInt32?
    ) -> [TerminalPaddingRect] {
        guard mode != .background, cols > 0, rows > 0, cellW > 0, cellH > 0 else { return [] }
        let viewW = Float(viewportWidth)
        let viewH = Float(viewportHeight)
        let gridLeft = Float(originX)
        let gridTop = Float(originY)
        let cellWidth = Float(cellW)
        let cellHeight = Float(cellH)
        let gridRight = gridLeft + Float(cols) * cellWidth
        let gridBottom = gridTop + Float(rows) * cellHeight
        let leftWidth = gridLeft
        let rightWidth = viewW - gridRight
        let topHeight = gridTop
        let bottomHeight = viewH - gridBottom
        let extendUp = mode == .extendAlways || !topNeverExtend
        let extendDown = mode == .extendAlways || !bottomNeverExtend

        var rects: [TerminalPaddingRect] = []
        if leftWidth > 0 {
            for row in 0..<rows {
                if let color = colorAt(row, 0) {
                    rects.append(TerminalPaddingRect(
                        x: 0,
                        y: gridTop + Float(row) * cellHeight,
                        width: leftWidth,
                        height: cellHeight,
                        color: color
                    ))
                }
            }
        }
        if rightWidth > 0 {
            for row in 0..<rows {
                if let color = colorAt(row, cols - 1) {
                    rects.append(TerminalPaddingRect(
                        x: gridRight,
                        y: gridTop + Float(row) * cellHeight,
                        width: rightWidth,
                        height: cellHeight,
                        color: color
                    ))
                }
            }
        }
        if extendUp, topHeight > 0 {
            for col in 0..<cols {
                if let color = colorAt(0, col) {
                    rects.append(TerminalPaddingRect(
                        x: gridLeft + Float(col) * cellWidth,
                        y: 0,
                        width: cellWidth,
                        height: topHeight,
                        color: color
                    ))
                }
            }
            if leftWidth > 0, let color = colorAt(0, 0) {
                rects.append(TerminalPaddingRect(
                    x: 0,
                    y: 0,
                    width: leftWidth,
                    height: topHeight,
                    color: color
                ))
            }
            if rightWidth > 0, let color = colorAt(0, cols - 1) {
                rects.append(TerminalPaddingRect(
                    x: gridRight,
                    y: 0,
                    width: rightWidth,
                    height: topHeight,
                    color: color
                ))
            }
        }
        if extendDown, bottomHeight > 0 {
            let row = rows - 1
            let y = gridBottom
            for col in 0..<cols {
                if let color = colorAt(row, col) {
                    rects.append(TerminalPaddingRect(
                        x: gridLeft + Float(col) * cellWidth,
                        y: y,
                        width: cellWidth,
                        height: bottomHeight,
                        color: color
                    ))
                }
            }
            if leftWidth > 0, let color = colorAt(row, 0) {
                rects.append(TerminalPaddingRect(
                    x: 0,
                    y: y,
                    width: leftWidth,
                    height: bottomHeight,
                    color: color
                ))
            }
            if rightWidth > 0, let color = colorAt(row, cols - 1) {
                rects.append(TerminalPaddingRect(
                    x: gridRight,
                    y: y,
                    width: rightWidth,
                    height: bottomHeight,
                    color: color
                ))
            }
        }
        return rects
    }
}
