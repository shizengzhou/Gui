using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The cursor overlay on keyboard selection and wide glyphs: the cursor follows the moving
/// selection endpoint, a wide glyph's tail column is drawn as the whole glyph, and a theme
/// whose cursor colours equal its selection colours still shows the cursor.
/// </summary>
public class CursorOverlayTests
{
    [Fact]
    public void CursorFollowsTheSelectionEndpointWhileKeyboardSelecting()
    {
        var cursor = CursorOverlay.OverrideCell(keyboardSelecting: true, hasSelection: true,
            endX: 15, endScreenY: 7, offset: 4, rows: 24);
        Assert.NotNull(cursor);
        Assert.Equal((ushort)15, cursor.Value.X);
        Assert.Equal((ushort)3, cursor.Value.Y);

        // The endpoint moves to another cell; the override moves with it.
        var moved = CursorOverlay.OverrideCell(keyboardSelecting: true, hasSelection: true,
            endX: 13, endScreenY: 7, offset: 4, rows: 24);
        Assert.NotNull(moved);
        Assert.Equal((ushort)13, moved.Value.X);
        Assert.Equal((ushort)3, moved.Value.Y);
    }

    [Fact]
    public void NoCursorOverrideWithoutAnActiveKeyboardSelection()
    {
        Assert.Null(CursorOverlay.OverrideCell(false, true, 15, 7, 4, 24));
        Assert.Null(CursorOverlay.OverrideCell(true, false, 15, 7, 4, 24));
    }

    [Fact]
    public void NoCursorOverrideWhenTheEndpointScrolledOutOfView()
    {
        Assert.Null(CursorOverlay.OverrideCell(true, true, 15, 3, 4, 24));
        Assert.Null(CursorOverlay.OverrideCell(true, true, 15, 30, 4, 24));
    }

    [Fact]
    public void WideGlyphHeadIsTheCursorCell()
    {
        Assert.Equal(CursorCellMatch.Head,
            CursorOverlay.MatchCell(col: 14, cursorX: 14, tailCell: false, wide: true,
                acceptWideTail: true));
    }

    [Fact]
    public void WideGlyphTailCapturesFromTheHeadCellAndTheTailDoesNotOverwriteIt()
    {
        // Cursor override at the tail column 15 of the wide glyph at 14..15. The head cell
        // supplies the glyph and the wide-tail flag; the spacer tail cell must report None
        // instead of overwriting the capture with an empty narrow cell.
        Assert.Equal(CursorCellMatch.WideTail,
            CursorOverlay.MatchCell(col: 14, cursorX: 15, tailCell: false, wide: true,
                acceptWideTail: true));
        Assert.Equal(CursorCellMatch.None,
            CursorOverlay.MatchCell(col: 15, cursorX: 15, tailCell: true, wide: false,
                acceptWideTail: true));
    }

    [Fact]
    public void WideTailIsOnlyAcceptedWhenTheCursorCoversTheSecondCell()
    {
        Assert.Equal(CursorCellMatch.None,
            CursorOverlay.MatchCell(col: 14, cursorX: 16, tailCell: false, wide: true,
                acceptWideTail: true));
        Assert.Equal(CursorCellMatch.None,
            CursorOverlay.MatchCell(col: 14, cursorX: 15, tailCell: false, wide: true,
                acceptWideTail: false));
    }

    [Fact]
    public void NarrowCellIsTheCursorHead()
    {
        Assert.Equal(CursorCellMatch.Head,
            CursorOverlay.MatchCell(col: 4, cursorX: 4, tailCell: false, wide: false,
                acceptWideTail: true));
    }

    [Fact]
    public void CursorColoursThatMatchTheSelectionAreSwappedToStayVisible()
    {
        // Catppuccin Frappe: cursor and selection both use rosewater #f2d5cf with crust text
        // #303446. Without the swap the cursor block is pixel-identical to the selection.
        var pink = new Rgb(0xF2, 0xD5, 0xCF);
        var crust = new Rgb(0x30, 0x34, 0x46);
        Assert.Equal((crust, pink), CursorOverlay.SelectionColors(pink, crust, pink));
    }

    [Fact]
    public void CursorColoursStayUnchangedWhenTheyDifferFromTheSelection()
    {
        var white = new Rgb(255, 255, 255);
        var black = new Rgb(0, 0, 0);
        var blue = new Rgb(0, 0, 255);

        Assert.Equal((white, black), CursorOverlay.SelectionColors(white, black, blue));
        Assert.Equal((white, black), CursorOverlay.SelectionColors(white, black, null));
    }
}
