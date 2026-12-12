using System;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The built-in glyph tables: the rest of the Powerline symbols (U+E0B8..U+E0BF) and the whole
/// Symbols for Legacy Computing block (U+1FB00..U+1FB94). The expectations come from the
/// Unicode names and from Windows Terminal's own table, which this one is a port of.
/// </summary>
public class BuiltinGlyphTests
{
    [Fact]
    public void EveryAssignedCodePointOfBothRangesIsDescribed()
    {
        for (int codepoint = BuiltinGlyphs.PowerlineFirst;
             codepoint < BuiltinGlyphs.PowerlineFirst + BuiltinGlyphs.PowerlineCount;
             codepoint++)
        {
            Assert.True(BuiltinGlyphs.TryGet(codepoint, out _), $"U+{codepoint:X4} is missing");
        }

        // U+1FB93 is the one code point of the block Unicode leaves unassigned; the font keeps
        // that cell, so the table must not invent a rendition for it.
        for (int codepoint = BuiltinGlyphs.LegacyComputingFirst;
             codepoint < BuiltinGlyphs.LegacyComputingFirst + BuiltinGlyphs.LegacyComputingCount;
             codepoint++)
        {
            bool described = BuiltinGlyphs.TryGet(codepoint, out _);
            Assert.True(described == (codepoint != 0x1FB93), $"U+{codepoint:X4} is wrong");
        }
    }

    [Fact]
    public void TheRangesOutsideTheTablesKeepTheFontGlyph()
    {
        Assert.False(BuiltinGlyphs.TryGet('a', out _));
        Assert.False(BuiltinGlyphs.TryGet(0xE0B7, out _));   // drawn by the renderer's own shapes
        Assert.False(BuiltinGlyphs.TryGet(0xE0C0, out _));
        Assert.False(BuiltinGlyphs.TryGet(0x1FAFF, out _));
        Assert.False(BuiltinGlyphs.TryGet(0x1FB95, out _));
    }

    [Fact]
    public void TheTablesDoNotOverlapTheOtherDrawers()
    {
        for (int codepoint = 0x2500; codepoint <= 0x25FF; codepoint++)
        {
            bool built = BuiltinGlyphs.TryGet(codepoint, out _);
            Assert.False(built, $"U+{codepoint:X4} belongs to the box or block table");
        }
    }

    [Fact]
    public void EveryShippedEntryIsDrawableWithoutAClip()
    {
        for (int codepoint = BuiltinGlyphs.PowerlineFirst;
             codepoint < BuiltinGlyphs.PowerlineFirst + BuiltinGlyphs.PowerlineCount;
             codepoint++)
        {
            Assert.True(BuiltinGlyphs.TryGet(codepoint, out GlyphInstruction[] instructions));
            Assert.True(BuiltinGlyphs.IsDrawable(instructions), $"U+{codepoint:X4} needs a clip");
        }

        for (int codepoint = BuiltinGlyphs.LegacyComputingFirst;
             codepoint < BuiltinGlyphs.LegacyComputingFirst + BuiltinGlyphs.LegacyComputingCount;
             codepoint++)
        {
            if (!BuiltinGlyphs.TryGet(codepoint, out GlyphInstruction[] instructions)) continue;
            Assert.True(BuiltinGlyphs.IsDrawable(instructions), $"U+{codepoint:X4} needs a clip");
        }

        // An entry that does need a clip is refused, so the font keeps the cell.
        Assert.False(BuiltinGlyphs.IsDrawable(new[]
        {
            new GlyphInstruction(GlyphShape.FilledEllipsis, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One, GlyphPos.Half),
        }));
    }

    [Fact]
    public void EveryPositionHasARowInTheTable()
    {
        GlyphPos[] positions = Enum.GetValues<GlyphPos>();
        Assert.Equal(32, positions.Length);

        foreach (GlyphPos pos in positions)
        {
            (float fraction, _) = BuiltinGlyphs.Position(pos);
            Assert.True(fraction is >= -0.5f and <= 1.5f, $"{pos} is out of range");
        }
    }

    [Theory]
    // The fraction of the cell, and the offset in line widths, each position stands for.
    [InlineData(GlyphPos.Min, -0.5f, 0f)]
    [InlineData(GlyphPos.Max, 1.5f, 0f)]
    [InlineData(GlyphPos.Zero, 0f, 0f)]
    [InlineData(GlyphPos.ZeroAddHalf, 0f, 0.5f)]
    [InlineData(GlyphPos.One, 1f, 0f)]
    [InlineData(GlyphPos.OneSubHalf, 1f, -0.5f)]
    [InlineData(GlyphPos.Half, 0.5f, 0f)]
    [InlineData(GlyphPos.HalfSubHalf, 0.5f, -0.5f)]
    [InlineData(GlyphPos.HalfAddHalf, 0.5f, 0.5f)]
    [InlineData(GlyphPos.HalfSubOne, 0.5f, -1f)]
    [InlineData(GlyphPos.HalfAddOne, 0.5f, 1f)]
    [InlineData(GlyphPos.Quarter, 0.25f, 0f)]
    [InlineData(GlyphPos.ThreeQuarters, 0.75f, 0f)]
    [InlineData(GlyphPos.TwoSixths, 2f / 6f, 0f)]
    [InlineData(GlyphPos.ThreeSixths, 0.5f, 0f)]
    [InlineData(GlyphPos.FiveSixths, 5f / 6f, 0f)]
    [InlineData(GlyphPos.Eighth, 0.125f, 0f)]
    [InlineData(GlyphPos.ThreeEighths, 0.375f, 0f)]
    [InlineData(GlyphPos.FiveEighths, 0.625f, 0f)]
    [InlineData(GlyphPos.SevenEighths, 0.875f, 0f)]
    [InlineData(GlyphPos.TwoNinths, 2f / 9f, 0f)]
    [InlineData(GlyphPos.ThreeNinths, 3f / 9f, 0f)]
    [InlineData(GlyphPos.FiveNinths, 5f / 9f, 0f)]
    [InlineData(GlyphPos.SixNinths, 6f / 9f, 0f)]
    [InlineData(GlyphPos.EightNinths, 8f / 9f, 0f)]
    [InlineData(GlyphPos.TwoTwelfths, 2f / 12f, 0f)]
    [InlineData(GlyphPos.ThreeTwelfths, 3f / 12f, 0f)]
    [InlineData(GlyphPos.FiveTwelfths, 5f / 12f, 0f)]
    [InlineData(GlyphPos.SixTwelfths, 6f / 12f, 0f)]
    [InlineData(GlyphPos.EightTwelfths, 8f / 12f, 0f)]
    [InlineData(GlyphPos.NineTwelfths, 9f / 12f, 0f)]
    [InlineData(GlyphPos.ElevenTwelfths, 11f / 12f, 0f)]
    public void ThePositionTableMatchesTheFractionsItsNamesState(GlyphPos pos, float fraction, float lineWidths)
    {
        (float actualFraction, float actualLineWidths) = BuiltinGlyphs.Position(pos);

        Assert.Equal((double)fraction, (double)actualFraction, 6);
        Assert.Equal((double)lineWidths, (double)actualLineWidths, 6);
    }

    [Theory]
    [InlineData(GlyphShape.Filled025, 0.25f)]
    [InlineData(GlyphShape.Filled050, 0.5f)]
    [InlineData(GlyphShape.Filled075, 0.75f)]
    [InlineData(GlyphShape.Filled100, 1f)]
    [InlineData(GlyphShape.Invert050, 0.5f)]
    [InlineData(GlyphShape.LightLine, 1f)]
    public void TheShadesCoverTheShareTheirNamesState(GlyphShape shape, float coverage)
    {
        Assert.Equal((double)coverage, (double)BuiltinGlyphs.ShadeAlpha(shape), 6);
    }

    [Fact]
    public void ASextantFillsTheSixthItsNameSays()
    {
        // BLOCK SEXTANT-1 is the upper left of a two-by-three grid.
        Assert.True(BuiltinGlyphs.TryGet(0x1FB00, out GlyphInstruction[] instructions));
        Assert.Single(instructions);

        var cell = new GlyphCell(0f, 0f, 8f, 24f, 1f, 1f);
        GlyphEndpoints ends = cell.Endpoints(instructions[0]);

        Assert.Equal(GlyphShape.Filled100, instructions[0].Shape);
        Assert.Equal(new GlyphEndpoints(0f, 0f, 4f, 8f, 1f), ends);
    }

    [Fact]
    public void TheSextantCombinationsFillTheThirdsTheirNamesSay()
    {
        // BLOCK SEXTANT-1234 is the top two thirds of the cell.
        Assert.True(BuiltinGlyphs.TryGet(0x1FB0E, out GlyphInstruction[] top));
        Assert.Single(top);

        var cell = new GlyphCell(0f, 0f, 8f, 24f, 1f, 1f);
        Assert.Equal(new GlyphEndpoints(0f, 0f, 8f, 16f, 1f), cell.Endpoints(top[0]));
    }

    [Fact]
    public void APowerlineSeparatorIsOneDiagonalStroke()
    {
        // U+E0B9 is the backslash separator: one light line from the top left to the bottom
        // right, held inside the cell by half its own stroke.
        Assert.True(BuiltinGlyphs.TryGet(0xE0B9, out GlyphInstruction[] instructions));
        Assert.Single(instructions);
        Assert.Equal(GlyphShape.LightLine, instructions[0].Shape);

        var cell = new GlyphCell(0f, 0f, 8f, 16f, 2f, 1f);
        GlyphEndpoints ends = cell.Endpoints(instructions[0]);

        Assert.Equal(2f, ends.LineWidth);
        Assert.Equal(1f, ends.BegX);
        Assert.Equal(1f, ends.BegY);
        Assert.Equal(7f, ends.EndX);
        Assert.Equal(15f, ends.EndY);
    }

    [Fact]
    public void NothingIsDrawnOutsideItsCell()
    {
        // The renderer snaps the cell's own edges to the device grid before it fills anything,
        // so these cells are whole device pixels too - a cell that is not on the grid would let
        // a snapped edge leave it and say nothing about the real drawing.
        (float width, float height, float light, float scale)[] geometries =
        {
            (9f, 18f, 1f, 1f),
            (12f, 24f, 2f, 1.5f),
            (7.5f, 15f, 1.5f, 2f),
            (20f, 40f, 4f, 1f),
        };

        foreach ((float cellWidth, float cellHeight, float lightLineWidth, float pixelScale) in geometries)
        {
            var cell = new GlyphCell(10f, 20f, cellWidth, cellHeight, lightLineWidth, pixelScale);

            for (int codepoint = BuiltinGlyphs.PowerlineFirst;
                 codepoint < BuiltinGlyphs.LegacyComputingFirst + BuiltinGlyphs.LegacyComputingCount;
                 codepoint++)
            {
                if (!BuiltinGlyphs.TryGet(codepoint, out GlyphInstruction[] instructions)) continue;

                foreach (GlyphInstruction instruction in instructions)
                {
                    // A path instruction names up to two points and leaves one out with
                    // GlyphPos.Min; an omitted point has no geometry to check.
                    bool path = instruction.Shape is GlyphShape.ClosedFilledPath or GlyphShape.OpenLinePath;
                    bool useBeg = !path || instruction.HasBeg;
                    bool useEnd = !path || instruction.HasEnd;
                    if (!useBeg && !useEnd) continue;

                    GlyphEndpoints ends = cell.Endpoints(instruction);
                    float reach = StrokeReach(instruction.Shape, ends.LineWidth);

                    float left = float.MaxValue, top = float.MaxValue;
                    float right = float.MinValue, bottom = float.MinValue;

                    if (useBeg)
                    {
                        left = MathF.Min(left, ends.BegX);
                        top = MathF.Min(top, ends.BegY);
                        right = MathF.Max(right, ends.BegX);
                        bottom = MathF.Max(bottom, ends.BegY);
                    }

                    if (useEnd)
                    {
                        left = MathF.Min(left, ends.EndX);
                        top = MathF.Min(top, ends.EndY);
                        right = MathF.Max(right, ends.EndX);
                        bottom = MathF.Max(bottom, ends.EndY);
                    }

                    Assert.True(left - reach >= cell.Left - 1e-3f, $"U+{codepoint:X4} spills left");
                    Assert.True(top - reach >= cell.Top - 1e-3f, $"U+{codepoint:X4} spills up");
                    Assert.True(right + reach <= cell.Left + cell.Width + 1e-3f, $"U+{codepoint:X4} spills right");
                    Assert.True(bottom + reach <= cell.Top + cell.Height + 1e-3f, $"U+{codepoint:X4} spills down");
                }
            }
        }
    }

    [Fact]
    public void AnAxisAlignedStrokeLandsOnTheDevicePixelGrid()
    {
        var cell = new GlyphCell(10f, 20f, 9.2f, 18.4f, 1.5f, 2f);

        // A vertical line through the middle of the cell.
        GlyphEndpoints vertical = cell.Endpoints(new GlyphInstruction(
            GlyphShape.LightLine, GlyphPos.Half, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One));

        float half = vertical.LineWidth / 2f;
        Assert.Equal(0d, (double)OffGrid((vertical.BegX - half) * 2f), 4);
        Assert.Equal(0d, (double)OffGrid((vertical.BegX + half) * 2f), 4);

        // A hollow rectangle's outline has to reach the cell edge on a whole pixel too.
        GlyphEndpoints hollow = cell.Endpoints(new GlyphInstruction(
            GlyphShape.EmptyRect, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.One));

        Assert.Equal(0d, (double)OffGrid((hollow.BegX - half) * 2f), 4);
        Assert.Equal(0d, (double)OffGrid((hollow.EndX + half) * 2f), 4);
    }

    private static float OffGrid(float devicePixels) => devicePixels - MathF.Round(devicePixels);

    /// <summary>How far a primitive reaches past its endpoints, which is half its stroke.</summary>
    private static float StrokeReach(GlyphShape shape, float lineWidth) => shape switch
    {
        GlyphShape.LightLine or GlyphShape.HeavyLine or GlyphShape.EmptyRect or GlyphShape.RoundRect
            or GlyphShape.OpenLinePath => lineWidth / 2f,
        _ => 0f,
    };
}
