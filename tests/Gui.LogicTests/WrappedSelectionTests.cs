using System;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Selection over soft-wrapped logical lines, matching Windows Terminal: word and line
/// selection cross wrapped continuation rows because there is no line break there, while a
/// hard line break still starts a new logical line.
/// </summary>
public class WrappedSelectionTests
{
    private static string[] Cells(string text)
    {
        var cells = new string[text.Length];
        for (int i = 0; i < text.Length; i++) cells[i] = text[i].ToString();
        return cells;
    }

    [Fact]
    public void WordSelectionCrossesASoftWrappedRow()
    {
        // "abcdef" wraps into "ghij" with no line break; click on 'd' selects the whole
        // logical word across the wrap.
        string[][] rows = { Cells("abcdef"), Cells("ghij") };

        Assert.True(WrappedSelection.TryExpandWord(rows, kinds: null, clickRow: 0, clickColumn: 3,
            boundaryChars: null, out int startRow, out int startCol, out int endRow, out int endCol));

        Assert.Equal((0, 0), (startRow, startCol));
        Assert.Equal((1, 3), (endRow, endCol));
    }

    [Fact]
    public void WordSelectionStopsAtWhitespaceOnTheContinuationRow()
    {
        string[][] rows = { Cells("abc de"), Cells("fg hij") };

        Assert.True(WrappedSelection.TryExpandWord(rows, kinds: null, clickRow: 0, clickColumn: 5,
            boundaryChars: null, out int startRow, out int startCol, out int endRow, out int endCol));

        Assert.Equal((0, 4), (startRow, startCol));
        Assert.Equal((1, 1), (endRow, endCol));
    }

    [Fact]
    public void WordSelectionRespectsConfiguredBoundariesAcrossTheWrap()
    {
        string[][] rows = { Cells("foo-b"), Cells("ar") };

        // "-" is a boundary, so click on "bar" stays inside the word on the second row.
        Assert.True(WrappedSelection.TryExpandWord(rows, kinds: null, clickRow: 1, clickColumn: 1,
            boundaryChars: "-", out int startRow, out int startCol, out int endRow, out int endCol));

        Assert.Equal((0, 4), (startRow, startCol));
        Assert.Equal((1, 1), (endRow, endCol));
    }

    [Fact]
    public void WordSelectionKeepsTheTailOfAWideGlyph()
    {
        // Row: 你 (0..1) 好 (2..3) a (4), tail cells carry no text.
        string[][] rows = { new[] { "你", "", "好", "", "a" } };
        int[][] kinds =
        {
            new[]
            {
                GhosttyNative.WIDE_WIDE,
                GhosttyNative.WIDE_SPACER_TAIL,
                GhosttyNative.WIDE_WIDE,
                GhosttyNative.WIDE_SPACER_TAIL,
                GhosttyNative.WIDE_NARROW,
            },
        };

        // Clicking the empty second cell of 好 treats it as a click on the glyph itself.
        Assert.True(WrappedSelection.TryExpandWord(rows, kinds, clickRow: 0, clickColumn: 3,
            boundaryChars: null, out int startRow, out int startCol, out int endRow, out int endCol));

        Assert.Equal((0, 2), (startRow, startCol));
        Assert.Equal((0, 3), (endRow, endCol));
    }

    [Fact]
    public void LineSelectionCoversEverySoftWrappedRow()
    {
        string[][] rows = { Cells("ABCDEF"), Cells("GHIJ") };

        Assert.True(WrappedSelection.TryExpandLine(rows, kinds: null,
            out int endRow, out int endCol));
        Assert.Equal((1, 3), (endRow, endCol));
    }

    [Fact]
    public void LineSelectionTrimsTrailingBlanksOnTheLastRow()
    {
        string[][] rows = { Cells("ABCDEF"), Cells("GH  ") };

        Assert.True(WrappedSelection.TryExpandLine(rows, kinds: null,
            out int endRow, out int endCol));
        Assert.Equal((1, 1), (endRow, endCol));
    }

    [Fact]
    public void LineSelectionKeepsTheTailOfATrailingWideGlyph()
    {
        string[][] rows = { new[] { "a", "你", "" } };
        int[][] kinds =
        {
            new[]
            {
                GhosttyNative.WIDE_NARROW,
                GhosttyNative.WIDE_WIDE,
                GhosttyNative.WIDE_SPACER_TAIL,
            },
        };

        Assert.True(WrappedSelection.TryExpandLine(rows, kinds, out int endRow, out int endCol));
        Assert.Equal((0, 2), (endRow, endCol));
    }

    [Fact]
    public void BlankAndBoundaryClicksSelectNothing()
    {
        string[][] rows = { Cells("a b"), Cells("cd") };

        Assert.False(WrappedSelection.TryExpandWord(rows, kinds: null, clickRow: 0, clickColumn: 1,
            boundaryChars: null, out _, out _, out _, out _));
        Assert.False(WrappedSelection.TryExpandWord(rows, kinds: null, clickRow: 0, clickColumn: -1,
            boundaryChars: null, out _, out _, out _, out _));
        Assert.False(WrappedSelection.TryExpandWord(Array.Empty<string[]>(), kinds: null,
            clickRow: 0, clickColumn: 0, boundaryChars: null, out _, out _, out _, out _));
        Assert.False(WrappedSelection.TryExpandLine(new[] { Cells("   ") }, kinds: null,
            out _, out _));
    }
}
