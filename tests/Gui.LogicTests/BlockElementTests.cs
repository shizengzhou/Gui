using System.Collections.Generic;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The block-elements table. Every character of U+2580..U+259F must be described, otherwise
/// the renderer falls back to the font for that one cell: a bar or a shade ramp then gets an
/// edge and a height of its own, because a font's block glyph rarely spans the exact cell and
/// a missing rune is often served by another face entirely.
/// </summary>
public class BlockElementTests
{
    [Fact]
    public void EveryCharacterOfTheBlockIsDescribed()
    {
        for (char rune = '\u2580'; rune <= '\u259F'; rune++)
        {
            Assert.True(BlockElements.TryGet(rune, out BlockSpec spec), $"U+{(int)rune:X4} is missing");
            Assert.False(spec.IsEmpty, $"U+{(int)rune:X4} would draw nothing");
        }
    }

    [Fact]
    public void TheNeighboursOfTheBlockAreLeftToTheFont()
    {
        Assert.False(BlockElements.TryGet('\u257F', out _));  // box drawing, stroked instead
        Assert.False(BlockElements.TryGet('\u25A0', out _));  // geometric shapes stay glyphs
        Assert.False(BlockElements.TryGet('\uE0B0', out _));  // Powerline, drawn as shapes
        Assert.False(BlockElements.TryGet('a', out _));
        Assert.False(BlockElements.TryGet(' ', out _));
    }

    [Fact]
    public void TheTwoTablesDoNotOverlap()
    {
        for (char rune = '\u2500'; rune <= '\u25FF'; rune++)
        {
            bool box = BoxDrawing.TryGet(rune, out _);
            bool block = BlockElements.TryGet(rune, out _);
            Assert.False(box && block, $"U+{(int)rune:X4} is claimed by both tables");
        }
    }

    [Fact]
    public void NoRectangleLeavesTheCell()
    {
        for (char rune = '\u2580'; rune <= '\u259F'; rune++)
        {
            Assert.True(BlockElements.TryGet(rune, out BlockSpec spec));

            foreach (BlockRect rect in new[] { spec.First, spec.Second })
            {
                if (rect.IsEmpty) continue;

                Assert.True(rect.Left < rect.Right && rect.Top < rect.Bottom,
                    $"U+{(int)rune:X4} has an inverted rectangle");
                Assert.True(rect.Right <= 8 && rect.Bottom <= 8,
                    $"U+{(int)rune:X4} leaves the cell");
            }
        }
    }

    [Theory]
    // Unicode names, in eighths of the cell from its top left corner.
    [InlineData('\u2580', 0, 0, 8, 4)]  // UPPER HALF BLOCK
    [InlineData('\u2581', 0, 7, 8, 8)]  // LOWER ONE EIGHTH BLOCK
    [InlineData('\u2582', 0, 6, 8, 8)]  // LOWER ONE QUARTER BLOCK
    [InlineData('\u2583', 0, 5, 8, 8)]  // LOWER THREE EIGHTHS BLOCK
    [InlineData('\u2584', 0, 4, 8, 8)]  // LOWER HALF BLOCK
    [InlineData('\u2585', 0, 3, 8, 8)]  // LOWER FIVE EIGHTHS BLOCK
    [InlineData('\u2586', 0, 2, 8, 8)]  // LOWER THREE QUARTERS BLOCK
    [InlineData('\u2587', 0, 1, 8, 8)]  // LOWER SEVEN EIGHTHS BLOCK
    [InlineData('\u2588', 0, 0, 8, 8)]  // FULL BLOCK
    [InlineData('\u2589', 0, 0, 7, 8)]  // LEFT SEVEN EIGHTHS BLOCK
    [InlineData('\u258A', 0, 0, 6, 8)]  // LEFT THREE QUARTERS BLOCK
    [InlineData('\u258B', 0, 0, 5, 8)]  // LEFT FIVE EIGHTHS BLOCK
    [InlineData('\u258C', 0, 0, 4, 8)]  // LEFT HALF BLOCK
    [InlineData('\u258D', 0, 0, 3, 8)]  // LEFT THREE EIGHTHS BLOCK
    [InlineData('\u258E', 0, 0, 2, 8)]  // LEFT ONE QUARTER BLOCK
    [InlineData('\u258F', 0, 0, 1, 8)]  // LEFT ONE EIGHTH BLOCK
    [InlineData('\u2590', 4, 0, 8, 8)]  // RIGHT HALF BLOCK
    [InlineData('\u2594', 0, 0, 8, 1)]  // UPPER ONE EIGHTH BLOCK
    [InlineData('\u2595', 7, 0, 8, 8)]  // RIGHT ONE EIGHTH BLOCK
    public void TheRectangleMatchesTheUnicodeName(char rune, int left, int top, int right, int bottom)
    {
        Assert.True(BlockElements.TryGet(rune, out BlockSpec spec));

        Assert.Equal(new BlockRect((byte)left, (byte)top, (byte)right, (byte)bottom), spec.First);
        Assert.True(spec.Second.IsEmpty);
        Assert.Equal(BlockShade.None, spec.Shade);
    }

    [Theory]
    // The quadrant characters, with the quadrants their Unicode name lists.
    [InlineData('\u2596', false, false, true, false)]   // QUADRANT LOWER LEFT
    [InlineData('\u2597', false, false, false, true)]   // QUADRANT LOWER RIGHT
    [InlineData('\u2598', true, false, false, false)]   // QUADRANT UPPER LEFT
    [InlineData('\u2599', true, false, true, true)]     // UPPER LEFT AND LOWER LEFT AND LOWER RIGHT
    [InlineData('\u259A', true, false, false, true)]    // UPPER LEFT AND LOWER RIGHT
    [InlineData('\u259B', true, true, true, false)]     // UPPER LEFT AND UPPER RIGHT AND LOWER LEFT
    [InlineData('\u259C', true, true, false, true)]     // UPPER LEFT AND UPPER RIGHT AND LOWER RIGHT
    [InlineData('\u259D', false, true, false, false)]   // QUADRANT UPPER RIGHT
    [InlineData('\u259E', false, true, true, false)]    // UPPER RIGHT AND LOWER LEFT
    [InlineData('\u259F', false, true, true, true)]     // UPPER RIGHT AND LOWER LEFT AND LOWER RIGHT
    public void TheQuadrantsCoverExactlyTheOnesTheNameLists(char rune, bool upperLeft, bool upperRight,
        bool lowerLeft, bool lowerRight)
    {
        Assert.True(BlockElements.TryGet(rune, out BlockSpec spec));

        var expected = new HashSet<(int X, int Y)>();
        if (upperLeft) AddQuadrant(expected, 0, 0);
        if (upperRight) AddQuadrant(expected, 4, 0);
        if (lowerLeft) AddQuadrant(expected, 0, 4);
        if (lowerRight) AddQuadrant(expected, 4, 4);

        Assert.True(expected.SetEquals(CoveredEighths(spec)),
            $"U+{(int)rune:X4} covers {CoveredEighths(spec).Count} eighths where its name lists {expected.Count}");
    }

    [Theory]
    [InlineData('\u2591', BlockShade.Light, 0.25f)]   // LIGHT SHADE
    [InlineData('\u2592', BlockShade.Medium, 0.5f)]   // MEDIUM SHADE
    [InlineData('\u2593', BlockShade.Dark, 0.75f)]     // DARK SHADE
    public void TheShadesCoverAQuarterAHalfAndThreeQuarters(char rune, BlockShade shade, float coverage)
    {
        Assert.True(BlockElements.TryGet(rune, out BlockSpec spec));

        Assert.Equal(shade, spec.Shade);
        Assert.Equal(coverage, spec.Coverage);
        // A shade still spans the whole cell; only its coverage differs.
        Assert.Equal(new BlockRect(0, 0, 8, 8), spec.First);
    }

    [Theory]
    [InlineData('\u2591', BlockShade.Light, 0.25f)]   // LIGHT SHADE
    [InlineData('\u2592', BlockShade.Medium, 0.5f)]   // MEDIUM SHADE
    [InlineData('\u2593', BlockShade.Dark, 0.75f)]     // DARK SHADE
    public void TheShadeDotsFillTheShareTheirNamesState(char rune, BlockShade shade, float coverage)
    {
        Assert.True(BlockElements.TryGet(rune, out BlockSpec spec));
        Assert.Equal(shade, spec.Shade);

        // The renderer draws the grid instead of a wash, so the dots themselves have to add
        // up to the coverage the character promises, and the pattern has to repeat every two
        // dots in both directions or a cell would not tile with its neighbours.
        const int grid = 12;
        int filled = 0;
        for (int row = 0; row < grid; row++)
        {
            for (int column = 0; column < grid; column++)
            {
                bool dot = BlockElements.ShadeDot(shade, row, column);
                Assert.Equal(dot, BlockElements.ShadeDot(shade, row + 2, column));
                Assert.Equal(dot, BlockElements.ShadeDot(shade, row, column + 2));
                if (dot) filled++;
            }
        }

        Assert.Equal(coverage, (float)filled / (grid * grid));
    }

    [Fact]
    public void TheLightAndDarkShadesAreComplements()
    {
        // ░ and ▓ are one checkerboard counted both ways: a cell of the two side by side
        // covers every dot exactly once, which is what makes them read as one ramp.
        for (int row = 0; row < 12; row++)
        {
            for (int column = 0; column < 12; column++)
            {
                bool light = BlockElements.ShadeDot(BlockShade.Light, row, column);
                bool dark = BlockElements.ShadeDot(BlockShade.Dark, row, column);
                Assert.True(light ^ dark, $"dot {row},{column} is not covered exactly once");
            }
        }

        // A solid block has no grid at all.
        Assert.False(BlockElements.ShadeDot(BlockShade.None, 0, 0));
    }

    [Fact]
    public void EveryOtherCharacterOfTheBlockIsOpaque()
    {
        for (char rune = '\u2580'; rune <= '\u259F'; rune++)
        {
            if (rune is >= '\u2591' and <= '\u2593') continue;

            Assert.True(BlockElements.TryGet(rune, out BlockSpec spec));
            Assert.Equal(BlockShade.None, spec.Shade);
            Assert.Equal(1f, spec.Coverage);
        }
    }

    private static void AddQuadrant(HashSet<(int X, int Y)> eighths, int left, int top)
    {
        for (int y = top; y < top + 4; y++)
            for (int x = left; x < left + 4; x++)
                eighths.Add((x, y));
    }

    private static HashSet<(int X, int Y)> CoveredEighths(BlockSpec spec)
    {
        var covered = new HashSet<(int X, int Y)>();
        foreach (BlockRect rect in new[] { spec.First, spec.Second })
        {
            if (rect.IsEmpty) continue;

            for (int y = rect.Top; y < rect.Bottom; y++)
                for (int x = rect.Left; x < rect.Right; x++)
                    covered.Add((x, y));
        }

        return covered;
    }
}
