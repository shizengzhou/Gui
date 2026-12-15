using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Keyboard selection movement across wide glyphs: the endpoint steps over both cells of a
/// wide character, so Shift+arrow never selects half a Chinese character, and the moving
/// cursor position follows it.
/// </summary>
public class KeyboardSelectionTests
{
    // Row: 你 好 a, columns 0..4 with 你 at 0..1, 好 at 2..3, a at 4.
    private static readonly int[] Kinds =
    {
        GhosttyNative.WIDE_WIDE,
        GhosttyNative.WIDE_SPACER_TAIL,
        GhosttyNative.WIDE_WIDE,
        GhosttyNative.WIDE_SPACER_TAIL,
        GhosttyNative.WIDE_NARROW,
    };

    private static int KindAt(long row, int x) =>
        row == 0 && x >= 0 && x < Kinds.Length ? Kinds[x] : GhosttyNative.WIDE_NARROW;

    private static int NarrowAt(long row, int x) => GhosttyNative.WIDE_NARROW;

    [Fact]
    public void ShiftLeftFromTheCursorExcludesTheCurrentCharacter()
    {
        // "hello": cursor boundary 3 sits before the second 'l' (the second-to-last
        // character). Shift+Left three times selects cells 0..2, "hel", excluding cell 3.
        const long anchor = 3;
        long end = anchor;
        for (int i = 0; i < 3; i++)
            end = KeyboardSelection.MoveBoundaryHorizontal(end, -1, cols: 10, totalRows: 2, NarrowAt);

        Assert.Equal(0, end);
        Assert.True(KeyboardSelection.TrySelectionCells(anchor, end, out long startCell, out long endCell));
        Assert.Equal(0, startCell);
        Assert.Equal(2, endCell);
    }

    [Fact]
    public void ShiftRightFromTheCursorSelectsTheCharacterUnderTheBoundary()
    {
        const long anchor = 3;
        long end = KeyboardSelection.MoveBoundaryHorizontal(anchor, 1, cols: 10, totalRows: 2, NarrowAt);
        Assert.Equal(4, end);
        Assert.True(KeyboardSelection.TrySelectionCells(anchor, end, out long startCell, out long endCell));
        Assert.Equal(3, startCell);
        Assert.Equal(3, endCell);

        end = KeyboardSelection.MoveBoundaryHorizontal(end, 1, cols: 10, totalRows: 2, NarrowAt);
        Assert.Equal(5, end);
        Assert.True(KeyboardSelection.TrySelectionCells(anchor, end, out startCell, out endCell));
        Assert.Equal(3, startCell);
        Assert.Equal(4, endCell);
    }

    [Fact]
    public void BoundarySelectionCrossesWideGlyphsAsAWhole()
    {
        // "你好a": boundary 5 after a; left once selects a (cell 4), left again crosses 好
        // (cells 2..3) as one glyph, selecting cells 2..4.
        long end = KeyboardSelection.MoveBoundaryHorizontal(5, -1, cols: 10, totalRows: 2, KindAt);
        Assert.Equal(4, end);

        end = KeyboardSelection.MoveBoundaryHorizontal(end, -1, cols: 10, totalRows: 2, KindAt);
        Assert.Equal(2, end);
        Assert.True(KeyboardSelection.TrySelectionCells(5, end, out long startCell, out long endCell));
        Assert.Equal(2, startCell);
        Assert.Equal(4, endCell);
    }

    [Fact]
    public void ReturningTheEndpointToTheAnchorCollapsesTheSelection()
    {
        long end = KeyboardSelection.MoveBoundaryHorizontal(3, -1, cols: 10, totalRows: 2, NarrowAt);
        end = KeyboardSelection.MoveBoundaryHorizontal(end, 1, cols: 10, totalRows: 2, NarrowAt);
        Assert.Equal(3, end);
        Assert.False(KeyboardSelection.TrySelectionCells(3, end, out _, out _));
    }

    [Fact]
    public void BoundaryCellIsTheCellTheCursorBlockCovers()
    {
        Assert.Equal(((ushort)2, (uint)0), KeyboardSelection.BoundaryCell(2, cols: 10));
        Assert.Equal(((ushort)0, (uint)1), KeyboardSelection.BoundaryCell(10, cols: 10));
    }

    [Fact]
    public void SelectionEndpointAboveOrBelowTheViewportScrollsIntoView()
    {
        Assert.Equal((ulong)2, KeyboardSelection.ScrollTarget(endScreenRow: 2, offset: 4, viewportLen: 5));
        Assert.Equal((ulong)6, KeyboardSelection.ScrollTarget(endScreenRow: 10, offset: 4, viewportLen: 5));
        Assert.Null(KeyboardSelection.ScrollTarget(endScreenRow: 4, offset: 4, viewportLen: 5));
        Assert.Null(KeyboardSelection.ScrollTarget(endScreenRow: 8, offset: 4, viewportLen: 5));
        Assert.Null(KeyboardSelection.ScrollTarget(endScreenRow: 2, offset: 4, viewportLen: 0));
    }

    [Fact]
    public void SelectionKeysReachFullScreenProgramWithoutTerminalSelection()
    {
        Assert.True(KeyboardSelection.PassSelectionKeyToProgram(hasSelection: false,
            programManagesSelection: true));
        // With a terminal selection already active Gui adjusts it, matching Windows Terminal.
        Assert.False(KeyboardSelection.PassSelectionKeyToProgram(hasSelection: true,
            programManagesSelection: true));
        // A normal shell prompt has no full-screen program owning selection keys.
        Assert.False(KeyboardSelection.PassSelectionKeyToProgram(hasSelection: false,
            programManagesSelection: false));
        Assert.False(KeyboardSelection.PassSelectionKeyToProgram(hasSelection: true,
            programManagesSelection: false));
    }

    [Fact]
    public void CursorSyncKeyFollowsHorizontalSelectionStartedFromTheCursor()
    {
        // A selection anchored at the terminal cursor forwards the same plain arrow key, so
        // the program's real cursor moves with the endpoint and later plain arrows continue
        // from there. Vertical movement and adjustments of an existing mouse selection do
        // not forward keys.
        Assert.Equal(Windows.System.VirtualKey.Left,
            KeyboardSelection.CursorSyncKey(dx: -1, dy: 0, fromCursor: true));
        Assert.Equal(Windows.System.VirtualKey.Right,
            KeyboardSelection.CursorSyncKey(dx: 1, dy: 0, fromCursor: true));
        Assert.Null(KeyboardSelection.CursorSyncKey(dx: 0, dy: -1, fromCursor: true));
        Assert.Null(KeyboardSelection.CursorSyncKey(dx: -1, dy: 0, fromCursor: false));
        Assert.Null(KeyboardSelection.CursorSyncKey(dx: 0, dy: 0, fromCursor: true));
    }

    [Fact]
    public void MovingLeftFromAfterTextCrossesTheWholeWideGlyph()
    {
        // Cursor at column 4 after "你好": one step left lands on the tail column of 好 (3),
        // which is snapped for display to the head cell 2. The next step crosses 好 as one
        // glyph and lands on the tail of 你 (1).
        long end = KeyboardSelection.MoveHorizontal(4, -1, cols: 10, totalRows: 2, KindAt);
        Assert.Equal(3, end);

        end = KeyboardSelection.MoveHorizontal(end, -1, cols: 10, totalRows: 2, KindAt);
        Assert.Equal(1, end);

        // The cursor override follows the same moving endpoint.
        Assert.Equal((ushort)end, CursorOverlay.OverrideCell(true, true, (ushort)end, 0, 0, 10)!.Value.X);
    }

    [Fact]
    public void MovingRightCrossesTheWholeWideGlyph()
    {
        // From the tail of 你 one step right lands after 你, at the head of 好.
        long end = KeyboardSelection.MoveHorizontal(1, 1, cols: 10, totalRows: 2, KindAt);
        Assert.Equal(2, end);
        Assert.Equal(CursorCellMatch.Head,
            CursorOverlay.MatchCell(col: 2, cursorX: 2, tailCell: false, wide: true,
                acceptWideTail: true));
    }

    [Fact]
    public void RepeatedMovementMovesTheCursorEndpointEachTime()
    {
        long end = 4;
        long previous = end;
        for (int i = 0; i < 3; i++)
        {
            end = KeyboardSelection.MoveHorizontal(end, -1, cols: 10, totalRows: 2, KindAt);
            Assert.NotEqual(previous, end);
            previous = end;
        }
    }

    [Fact]
    public void MovementWrapsAcrossRows()
    {
        // Row 0 column 9 steps right to row 1 column 0 (flat 10), and back left to flat 9.
        Assert.Equal(10, KeyboardSelection.MoveHorizontal(9, 1, cols: 10, totalRows: 2, KindAt));
        Assert.Equal(9, KeyboardSelection.MoveHorizontal(10, -1, cols: 10, totalRows: 2, KindAt));

        // The first and last cells clamp instead of wrapping off the buffer.
        Assert.Equal(0, KeyboardSelection.MoveHorizontal(0, -1, cols: 10, totalRows: 2, KindAt));
        Assert.Equal(19, KeyboardSelection.MoveHorizontal(19, 1, cols: 10, totalRows: 2, KindAt));
    }
}
