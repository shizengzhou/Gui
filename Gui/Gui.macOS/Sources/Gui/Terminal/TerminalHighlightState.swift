import Foundation

/// Snapshot of the highlight inputs that affect cell appearance without
/// changing the terminal contents. Used to invalidate only the rows touched by
/// a selection, search or hover-link change.
struct TerminalHighlightState: Equatable {
    var selectionHash: Int = 0
    var selectionRows: Set<Int> = []
    var searchMatchCells: Set<Int> = [] // row * 65536 + col
    var activeSearchCells: Set<Int> = []
    var linkCells: Set<Int> = [] // row * 65536 + col

    /// Rows whose cached glyphs must be rebuilt to go from `old` to `new`.
    static func changedRows(from old: TerminalHighlightState, to new: TerminalHighlightState) -> Set<Int> {
        var rows = Set<Int>()
        if old.selectionHash != new.selectionHash || old.selectionRows != new.selectionRows {
            rows.formUnion(old.selectionRows)
            rows.formUnion(new.selectionRows)
        }
        for cell in old.searchMatchCells.symmetricDifference(new.searchMatchCells) {
            rows.insert(cell / 65536)
        }
        for cell in old.activeSearchCells.symmetricDifference(new.activeSearchCells) {
            rows.insert(cell / 65536)
        }
        for cell in old.linkCells.symmetricDifference(new.linkCells) {
            rows.insert(cell / 65536)
        }
        return rows
    }
}
