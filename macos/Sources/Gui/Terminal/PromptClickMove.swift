import Foundation

/// Left/right arrow counts Ghostty's line-based `cursor-click-to-move`
/// (`Screen.promptClickLine`) would send for a click at a prompt input.
public struct PromptClickMove: Equatable, Sendable {
    public var left: Int
    public var right: Int

    public static let zero = PromptClickMove(left: 0, right: 0)

    public var isEmpty: Bool { left == 0 && right == 0 }

    public init(left: Int, right: Int) {
        self.left = left
        self.right = right
    }
}

enum PromptClickCellSemantic: Equatable, Sendable {
    case output
    case input
    case prompt
}

enum PromptClickCellWidth: Equatable, Sendable {
    case narrow
    case wide
    case spacerTail
    case spacerHead
}

struct PromptClickCellInfo: Equatable, Sendable {
    var semantic: PromptClickCellSemantic
    var wide: PromptClickCellWidth
    var hasText: Bool
}

enum PromptClickRowPrompt: Equatable, Sendable {
    case none
    case prompt
    case promptContinuation
}

struct PromptClickRowInfo: Equatable, Sendable {
    var wrap: Bool
    var wrapContinuation: Bool
    var semanticPrompt: PromptClickRowPrompt
    var cells: [PromptClickCellInfo]
}

/// Platform-neutral implementation of Ghostty's `Screen.promptClickLine`.
///
/// Coordinates are canonical screen rows/columns so clicks resolved from the
/// viewport and the cursor's active-area position line up across scrollback.
/// libghostty-vt does not expose `semantic_prompt.click` (`cl`/`click_events`),
/// so Gui only uses this calculator when its own shell integration emitted
/// `133;A;cl=line`; third-party or partial OSC 133 integration never reaches
/// it.
enum PromptClickMoveCalculator {
    /// Hard cap for defensive safety; a viewport-sized line is far below it.
    static let maxArrows = 4096
    static let maxRowScan = 4096

    static func calculate(
        cols: Int,
        cursorCol: Int,
        cursorRow: Int,
        cursorCellIsInput: Bool,
        cursorPageCellIsInput: Bool,
        clickCol: Int,
        clickRow: Int,
        rowAt: (Int) -> PromptClickRowInfo?
    ) -> PromptClickMove? {
        guard cols > 0,
              cursorCol >= 0, cursorCol < cols, cursorRow >= 0,
              clickCol >= 0, clickCol < cols, clickRow >= 0
        else { return nil }
        guard cursorCellIsInput else { return nil }

        // A click on the right half of a wide character, or on the spacer
        // that ends a row when a wide character wraps, targets that wide
        // character (`promptClickLine`'s click pin normalization).
        var targetCol = clickCol
        var targetRow = clickRow
        guard let initialRow = rowAt(targetRow), targetCol < initialRow.cells.count else {
            return nil
        }
        switch initialRow.cells[targetCol].wide {
        case .spacerTail:
            if targetCol > 0 { targetCol -= 1 }
        case .spacerHead:
            if let next = rowAt(targetRow + 1), !next.cells.isEmpty {
                targetRow += 1
                targetCol = 0
            }
        case .narrow, .wide:
            break
        }
        guard let clickRowInfo = rowAt(targetRow), targetCol < clickRowInfo.cells.count else {
            return nil
        }
        let clickCell = clickRowInfo.cells[targetCol]

        // Same cell as the cursor: no movement is needed.
        if targetRow == cursorRow, targetCol == cursorCol {
            return .zero
        }

        // Mirrors Surface.maybePromptClick's `prompt_pin`: find the start row
        // of the current prompt block by walking the prompt iterator upward.
        guard let promptStartRow = promptBlockStartRow(cursorRow: cursorRow, rowAt: rowAt) else {
            return nil
        }
        if targetRow < promptStartRow { return nil }

        // Gui's restricted approximation does not move for clicks on prompt
        // text, before the input area of a prompt row, or on ordinary output
        // text. Blank cells after the input area stay allowed for the +1
        // end-of-input rule, matching Ghostty's "click beyond input" behavior.
        if clickCell.semantic == .prompt { return nil }
        if clickCell.semantic == .output && clickCell.hasText { return nil }
        if clickRowInfo.semanticPrompt != .none,
           let firstInput = clickRowInfo.cells.firstIndex(where: { $0.semantic == .input }),
           targetCol < firstInput {
            return nil
        }

        let cursorBeforeClick = cursorRow < targetRow
            || (cursorRow == targetRow && cursorCol < targetCol)
        if cursorBeforeClick {
            var count = 0
            var y = cursorRow
            while y <= targetRow {
                guard let row = rowAt(y) else { break }
                let isCursorRow = y == cursorRow
                if !isCursorRow && row.semanticPrompt != .promptContinuation {
                    break
                }
                let startX: Int
                if isCursorRow {
                    startX = cursorCol + 1
                } else if let firstInput = row.cells.firstIndex(where: { $0.semantic == .input }) {
                    startX = firstInput
                } else {
                    startX = cols
                }
                if startX < cols {
                    var x = max(0, startX)
                    while x < cols, x < row.cells.count {
                        if !ignoreCellForPromptClick(row.cells[x]) {
                            count += 1
                            if count > maxArrows { return nil }
                            if y == targetRow && x == targetCol {
                                return PromptClickMove(left: 0, right: count)
                            }
                        }
                        x += 1
                    }
                }
                if !row.wrap {
                    // Clicked beyond the input on a non-wrapped row: one extra
                    // arrow reaches the shell's trailing empty cell, but only
                    // when the cursor cell itself is an input cell.
                    if cursorPageCellIsInput {
                        count += 1
                        if count > maxArrows { return nil }
                    }
                    break
                }
                y += 1
            }
            return PromptClickMove(left: 0, right: count)
        }

        var count = 0
        var y = cursorRow
        while y >= targetRow {
            guard let row = rowAt(y) else { break }
            let isCursorRow = y == cursorRow
            let endLen = isCursorRow ? cursorCol : min(cols, row.cells.count)
            if endLen > 0 {
                var x = endLen - 1
                while x >= 0 {
                    if x < row.cells.count, !ignoreCellForPromptClick(row.cells[x]) {
                        count += 1
                        if count > maxArrows { return nil }
                        if y == targetRow && x == targetCol {
                            return PromptClickMove(left: count, right: 0)
                        }
                    }
                    x -= 1
                }
            }
            if !row.wrapContinuation { break }
            y -= 1
        }
        return PromptClickMove(left: count, right: 0)
    }

    private static func ignoreCellForPromptClick(_ cell: PromptClickCellInfo) -> Bool {
        if cell.semantic != .input { return true }
        switch cell.wide {
        case .narrow, .wide:
            return false
        case .spacerTail, .spacerHead:
            return true
        }
    }

    /// Mirrors `Pin.promptIterator(.left_up, nil)`'s first result row.
    private static func promptBlockStartRow(
        cursorRow: Int,
        rowAt: (Int) -> PromptClickRowInfo?
    ) -> Int? {
        var y = cursorRow
        var steps = 0
        while y >= 0, steps < maxRowScan {
            guard let row = rowAt(y) else { return nil }
            switch row.semanticPrompt {
            case .prompt:
                return y
            case .promptContinuation:
                var end = y
                var prior = y - 1
                var inner = 0
                while prior >= 0, inner < maxRowScan {
                    guard let priorRow = rowAt(prior) else { return end }
                    switch priorRow.semanticPrompt {
                    case .prompt:
                        return prior
                    case .none:
                        return end
                    case .promptContinuation:
                        end = prior
                        prior -= 1
                    }
                    inner += 1
                }
                return end
            case .none:
                y -= 1
                steps += 1
            }
        }
        return nil
    }
}
