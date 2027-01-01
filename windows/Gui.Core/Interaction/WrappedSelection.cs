using System.Collections.Generic;
using Gui.Term.Native;

namespace Gui.Term;

/// <summary>
/// Double-click word and triple-click line selection over a logical line split into
/// soft-wrapped visual rows. Windows Terminal treats a soft wrap as no line break: word
/// expansion crosses wrapped rows and a line selection covers every wrapped row, while a
/// hard line break starts a different logical line and still stops the selection. Wide
/// glyphs own both cells, so clicking a spacer tail selects its head and a word or line
/// ending on a wide head keeps the tail cell.
/// </summary>
internal static class WrappedSelection
{
    /// <summary>
    /// Expands a double-click at (clickRow, clickColumn) over the cells of one logical line
    /// split into <paramref name="rows"/>. Returns false when the clicked cell is blank, a
    /// boundary character, or out of range.
    /// </summary>
    public static bool TryExpandWord(
        IReadOnlyList<string[]> rows,
        IReadOnlyList<int[]?>? kinds,
        int clickRow, int clickColumn,
        string? boundaryChars,
        out int startRow, out int startColumn,
        out int endRow, out int endColumn)
    {
        startRow = endRow = -1;
        startColumn = endColumn = -1;
        if (rows.Count == 0 || clickRow < 0 || clickRow >= rows.Count) return false;
        string[] clickCells = rows[clickRow];
        if (clickColumn < 0 || clickColumn >= clickCells.Length) return false;

        int[]? clickKinds = RowKinds(kinds, clickRow);
        if (IsTail(clickKinds, clickColumn)) clickColumn--;
        if (clickColumn < 0 || clickColumn >= clickCells.Length) return false;
        if (!WordSelection.IsWord(clickCells[clickColumn], boundaryChars)) return false;

        int FlatIndex(int row, int column)
        {
            int index = 0;
            for (int r = 0; r < row; r++) index += rows[r].Length;
            return index + column;
        }

        int clickIndex = FlatIndex(clickRow, clickColumn);
        int startIndex = clickIndex;
        int endIndex = clickIndex;

        bool IsWordAt(int index)
        {
            for (int r = 0; r < rows.Count; r++)
            {
                if (index < rows[r].Length)
                    return WordSelection.IsWord(rows[r][index], boundaryChars);
                index -= rows[r].Length;
            }
            return false;
        }

        while (startIndex > 0 && IsWordAt(startIndex - 1)) startIndex--;
        while (endIndex + 1 < FlatIndex(rows.Count - 1, rows[rows.Count - 1].Length) &&
               IsWordAt(endIndex + 1)) endIndex++;

        // Map the flat indices back to (row, column).
        (int Row, int Col) Locate(int flat)
        {
            for (int r = 0; r < rows.Count; r++)
            {
                if (flat < rows[r].Length) return (r, flat);
                flat -= rows[r].Length;
            }
            return (rows.Count - 1, rows[rows.Count - 1].Length - 1);
        }

        (endRow, endColumn) = Locate(endIndex);
        // A word ending on a wide head keeps its spacer tail cell.
        if (IsHead(RowKinds(kinds, endRow), endColumn) &&
            endColumn + 1 < rows[endRow].Length)
        {
            endColumn++;
        }
        (startRow, startColumn) = Locate(startIndex);
        return true;
    }

    /// <summary>
    /// Expands a triple-click on a logical line to its whole wrapped extent: from the first
    /// cell of the top row to the last non-blank cell of the bottom row (the top row is
    /// implicit; callers pass the rows of one wrapped logical line). Returns false when the
    /// logical line has no visible text.
    /// </summary>
    public static bool TryExpandLine(
        IReadOnlyList<string[]> rows,
        IReadOnlyList<int[]?>? kinds,
        out int endRow, out int endColumn)
    {
        endRow = -1;
        endColumn = -1;
        for (int row = rows.Count - 1; row >= 0; row--)
        {
            string[] cells = rows[row];
            int end = cells.Length - 1;
            while (end >= 0 && string.IsNullOrWhiteSpace(cells[end])) end--;
            if (end < 0) continue;

            if (end + 1 < cells.Length && IsHead(RowKinds(kinds, row), end)) end++;
            endRow = row;
            endColumn = end;
            return true;
        }
        return false;
    }

    private static int[]? RowKinds(IReadOnlyList<int[]?>? kinds, int row) =>
        kinds is not null && row >= 0 && row < kinds.Count ? kinds[row] : null;

    private static bool IsHead(int[]? kinds, int cell) =>
        kinds is not null && cell >= 0 && cell < kinds.Length &&
        kinds[cell] is GuiCoreConstants.WIDE_WIDE or GuiCoreConstants.WIDE_SPACER_HEAD;

    private static bool IsTail(int[]? kinds, int cell) =>
        kinds is not null && cell >= 0 && cell < kinds.Length &&
        kinds[cell] == GuiCoreConstants.WIDE_SPACER_TAIL;
}
