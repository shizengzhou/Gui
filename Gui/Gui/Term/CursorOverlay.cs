namespace Gui.Term;

/// <summary>How a row cell relates to the cursor cell.</summary>
internal enum CursorCellMatch
{
    None,
    Head,
    WideTail,
}

/// <summary>
/// Cursor overlay rules kept out of the Win2D renderer so they can be covered by the logic
/// tests: which cell supplies the cursor's glyph and width, where keyboard selection draws
/// the cursor, and how the cursor stays visible over a selection whose colours match it.
/// </summary>
internal static class CursorOverlay
{
    /// <summary>
    /// Classifies one cell of the cursor's row. A wide glyph's tail spacer carries no glyph;
    /// the head cell already supplied it on the previous iteration, so the tail must not be
    /// reported as the cursor's head (that left a one-cell cursor cutting the wide glyph in
    /// half). The tail column is recognized from the wide head cell one cell to its left.
    /// </summary>
    public static CursorCellMatch MatchCell(int col, int cursorX, bool tailCell, bool wide,
        bool acceptWideTail)
    {
        if (tailCell) return CursorCellMatch.None;
        if (col == cursorX) return CursorCellMatch.Head;
        if (wide && acceptWideTail && col + 1 == cursorX) return CursorCellMatch.WideTail;
        return CursorCellMatch.None;
    }

    /// <summary>
    /// The viewport cell keyboard selection draws the cursor on, or null when there is no
    /// keyboard selection or its moving endpoint is outside the viewport.
    /// </summary>
    public static (ushort X, ushort Y)? OverrideCell(bool keyboardSelecting, bool hasSelection,
        ushort endX, uint endScreenY, long offset, int rows)
    {
        if (!keyboardSelecting || !hasSelection) return null;
        long viewportY = (long)endScreenY - offset;
        if (viewportY < 0 || viewportY >= rows) return null;
        return (endX, (ushort)viewportY);
    }

    /// <summary>
    /// The block cursor's fill and text colours. Some themes (Catppuccin Frappe) give the
    /// cursor exactly the selection's background and foreground, so a cursor drawn over
    /// the selection disappears and the moving endpoint looks stuck. Swap the two in that
    /// case to keep the block readable against the highlight; every other pair is unchanged.
    /// </summary>
    public static (Rgb Fill, Rgb Text) SelectionColors(Rgb cursorFill, Rgb cursorText,
        Rgb? selectionFill)
    {
        if (selectionFill is { } background && background == cursorFill)
            return (cursorText, cursorFill);
        return (cursorFill, cursorText);
    }
}
