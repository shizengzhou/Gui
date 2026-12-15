using System;
using Windows.System;

namespace Gui.Term;

/// <summary>
/// Horizontal movement for keyboard selection, kept out of the pane so the wide-glyph step
/// rule is covered by tests. The endpoint steps over a whole wide glyph and wraps across
/// rows the same way a flat cell index does.
/// </summary>
internal static class KeyboardSelection
{
    /// <summary>
    /// True when a Shift+arrow / Shift+Home / Shift+End key must reach the running program
    /// instead of being consumed by the terminal. Windows Terminal only turns these into
    /// selection edits while a terminal selection is already active; when there is none,
    /// full-screen apps (Microsoft Edit, vim, ...) need the key for their own selection and
    /// line-wrapping behavior.
    /// </summary>
    public static bool PassSelectionKeyToProgram(bool hasSelection, bool programManagesSelection) =>
        !hasSelection && programManagesSelection;

    /// <summary>
    /// The unmodified arrow key forwarded to the running program while a keyboard selection
    /// started at the terminal cursor moves horizontally, so the real cursor stays on the
    /// selection's moving endpoint and later plain arrow keys continue from there. Vertical
    /// movement has no shell equivalent and forwards nothing.
    /// </summary>
    public static VirtualKey? CursorSyncKey(int dx, int dy, bool fromCursor)
    {
        if (!fromCursor || dy != 0 || dx == 0) return null;
        return dx < 0 ? VirtualKey.Left : VirtualKey.Right;
    }

    /// <summary>
    /// Moves a cursor boundary left or right by whole glyphs, wrapping across rows. Boundary
    /// <c>b</c> sits before flat cell <c>b</c>; stepping left crosses the glyph ending at
    /// <c>b - 1</c> and lands before its first cell, stepping right crosses the glyph starting
    /// at <c>b</c> and lands after its last cell. A wide glyph is crossed as a whole.
    /// </summary>
    public static long MoveBoundaryHorizontal(long boundary, int dx, int cols, long totalRows,
        Func<long, int, int> cellKindAt)
    {
        if (dx == 0 || cols <= 0) return boundary;

        long maxBoundary = Math.Max(0, totalRows * cols);
        boundary = Math.Clamp(boundary, 0, maxBoundary);
        int direction = Math.Sign(dx);
        for (int i = 0; i < Math.Abs(dx); i++)
        {
            if (direction > 0)
            {
                if (boundary >= maxBoundary) break;
                long row = boundary / cols;
                int x = (int)(boundary % cols);
                (int start, int end) = WideText.SpanOf(cellKindAt(row, x), x);
                boundary = row * cols + end + 1;
            }
            else
            {
                if (boundary <= 0) break;
                long cellFlat = boundary - 1;
                long row = cellFlat / cols;
                int x = (int)(cellFlat % cols);
                (int start, int end) = WideText.SpanOf(cellKindAt(row, x), x);
                boundary = row * cols + start;
            }
            boundary = Math.Clamp(boundary, 0, maxBoundary);
        }
        return boundary;
    }

    /// <summary>
    /// The inclusive flat cell range selected between two cursor boundaries, or false when
    /// both boundaries coincide (no selection). The cell under the anchor cursor is excluded:
    /// boundaries 3 and 0 select cells 0..2, the three characters before boundary 3.
    /// </summary>
    public static bool TrySelectionCells(long anchorBoundary, long endBoundary,
        out long startCell, out long endCell)
    {
        long lo = Math.Min(anchorBoundary, endBoundary);
        long hi = Math.Max(anchorBoundary, endBoundary);
        if (hi <= lo)
        {
            startCell = -1;
            endCell = -1;
            return false;
        }
        startCell = lo;
        endCell = hi - 1;
        return true;
    }

    /// <summary>The cell a cursor boundary sits before, as viewport-style (x, row).</summary>
    public static (ushort X, uint Row) BoundaryCell(long boundary, int cols)
    {
        if (cols <= 0) return (0, 0);
        long row = boundary / cols;
        int x = (int)(boundary % cols);
        return ((ushort)Math.Clamp(x, 0, cols - 1), (uint)Math.Max(0, row));
    }

    /// <summary>
    /// The new viewport top needed to make the selection endpoint at
    /// <paramref name="endScreenRow"/> visible, or null when it already is. Matches Windows
    /// Terminal's keyboard selection, which scrolls the moving endpoint into view as it
    /// crosses the viewport edge.
    /// </summary>
    public static ulong? ScrollTarget(ulong endScreenRow, ulong offset, ulong viewportLen)
    {
        if (viewportLen == 0) return null;
        if (endScreenRow < offset) return endScreenRow;
        if (endScreenRow >= offset + viewportLen) return endScreenRow - viewportLen + 1;
        return null;
    }

    /// <summary>
    /// Moves a screen-row/cell flat position by <paramref name="dx"/> cells, wrapping across
    /// rows. <paramref name="cellKindAt"/> returns the GhosttyCellWide value for a screen row
    /// and viewport column, or a narrow kind when the row is not on screen.
    /// </summary>
    public static long MoveHorizontal(long flat, int dx, int cols, long totalRows,
        Func<long, int, int> cellKindAt)
    {
        if (dx == 0 || cols <= 0) return flat;

        long max = Math.Max(0, totalRows * cols - 1);
        int direction = Math.Sign(dx);
        for (int i = 0; i < Math.Abs(dx); i++)
        {
            long row = flat / cols;
            int x = (int)(flat % cols);
            long next = WideText.Step(cellKindAt(row, x), x, direction);
            flat = Math.Clamp(row * cols + next, 0, max);
        }
        return flat;
    }
}
