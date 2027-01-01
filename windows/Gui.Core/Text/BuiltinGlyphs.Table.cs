namespace Gui.Term;

/// <summary>
/// The geometry tables behind <see cref="BuiltinGlyphs"/>, ported from Windows Terminal's
/// <c>src/renderer/atlas/BuiltinGlyphs.cpp</c> so both terminals fill these characters from
/// the same cell geometry instead of a font's outline. One entry per character, in code point
/// order, and one line per primitive; keep the two in step when either changes.
/// </summary>
public static partial class BuiltinGlyphs
{
    internal static readonly GlyphInstruction[][] Powerline =
    {
        // U+E0B8 Lower left triangle
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+E0B9 Backslash separator
        new[]
        {
            new GlyphInstruction(GlyphShape.LightLine, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
        // U+E0BA Lower right triangle
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.Zero, GlyphPos.Min, GlyphPos.Min),
        },
        // U+E0BB Forward slash separator
        new[]
        {
            new GlyphInstruction(GlyphShape.LightLine, GlyphPos.Zero, GlyphPos.One, GlyphPos.One, GlyphPos.Zero),
        },
        // U+E0BC Upper left triangle
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.Zero, GlyphPos.Min, GlyphPos.Min),
        },
        // U+E0BD Forward slash separator
        new[]
        {
            new GlyphInstruction(GlyphShape.LightLine, GlyphPos.Zero, GlyphPos.One, GlyphPos.One, GlyphPos.Zero),
        },
        // U+E0BE Upper right triangle
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+E0BF Backslash separator
        new[]
        {
            new GlyphInstruction(GlyphShape.LightLine, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
    };

    internal static readonly GlyphInstruction[][] LegacyComputing =
    {
        // U+1FB00 BLOCK SEXTANT-1
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
        },
        // U+1FB01 BLOCK SEXTANT-2
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
        },
        // U+1FB02 BLOCK SEXTANT-12
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
        },
        // U+1FB03 BLOCK SEXTANT-3
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.SixNinths),
        },
        // U+1FB04 BLOCK SEXTANT-13
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.SixNinths),
        },
        // U+1FB05 BLOCK SEXTANT-23
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.SixNinths),
        },
        // U+1FB06 BLOCK SEXTANT-123
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
        },
        // U+1FB07 BLOCK SEXTANT-4
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.SixNinths),
        },
        // U+1FB08 BLOCK SEXTANT-14
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.SixNinths),
        },
        // U+1FB09 BLOCK SEXTANT-24
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
        },
        // U+1FB0A BLOCK SEXTANT-124
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
        },
        // U+1FB0B BLOCK SEXTANT-34
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.SixNinths),
        },
        // U+1FB0C BLOCK SEXTANT-134
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.SixNinths),
        },
        // U+1FB0D BLOCK SEXTANT-234
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.SixNinths),
        },
        // U+1FB0E BLOCK SEXTANT-1234
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
        },
        // U+1FB0F BLOCK SEXTANT-5
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB10 BLOCK SEXTANT-15
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB11 BLOCK SEXTANT-25
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB12 BLOCK SEXTANT-125
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB13 BLOCK SEXTANT-35
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB14 BLOCK SEXTANT-235
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
        },
        // U+1FB15 BLOCK SEXTANT-1235
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
        },
        // U+1FB16 BLOCK SEXTANT-45
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB17 BLOCK SEXTANT-145
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB18 BLOCK SEXTANT-245
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB19 BLOCK SEXTANT-1245
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB1A BLOCK SEXTANT-345
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.SixNinths),
        },
        // U+1FB1B BLOCK SEXTANT-1345
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.SixNinths),
        },
        // U+1FB1C BLOCK SEXTANT-2345
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB1D BLOCK SEXTANT-12345
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB1E BLOCK SEXTANT-6
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB1F BLOCK SEXTANT-16
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB20 BLOCK SEXTANT-26
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB21 BLOCK SEXTANT-126
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB22 BLOCK SEXTANT-36
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB23 BLOCK SEXTANT-136
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB24 BLOCK SEXTANT-236
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB25 BLOCK SEXTANT-1236
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB26 BLOCK SEXTANT-46
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB27 BLOCK SEXTANT-146
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
        },
        // U+1FB28 BLOCK SEXTANT-1246
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
        },
        // U+1FB29 BLOCK SEXTANT-346
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.SixNinths),
        },
        // U+1FB2A BLOCK SEXTANT-1346
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB2B BLOCK SEXTANT-2346
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.SixNinths),
        },
        // U+1FB2C BLOCK SEXTANT-12346
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB2D BLOCK SEXTANT-56
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB2E BLOCK SEXTANT-156
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
        },
        // U+1FB2F BLOCK SEXTANT-256
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
        },
        // U+1FB30 BLOCK SEXTANT-1256
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB31 BLOCK SEXTANT-356
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB32 BLOCK SEXTANT-1356
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB33 BLOCK SEXTANT-2356
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB34 BLOCK SEXTANT-12356
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB35 BLOCK SEXTANT-456
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB36 BLOCK SEXTANT-1456
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB37 BLOCK SEXTANT-2456
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB38 BLOCK SEXTANT-12456
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB39 BLOCK SEXTANT-3456
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB3A BLOCK SEXTANT-13456
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.ThreeNinths),
        },
        // U+1FB3B BLOCK SEXTANT-23456
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
        },
        // U+1FB3C LOWER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO LOWER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB3D LOWER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO LOWER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB3E LOWER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB3F LOWER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB40 LOWER LEFT BLOCK DIAGONAL UPPER LEFT TO LOWER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB41 LOWER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO UPPER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB42 LOWER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO UPPER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero, GlyphPos.ThreeNinths),
        },
        // U+1FB43 LOWER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB44 LOWER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero, GlyphPos.SixNinths),
        },
        // U+1FB45 LOWER RIGHT BLOCK DIAGONAL LOWER LEFT TO UPPER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.One),
        },
        // U+1FB46 LOWER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero, GlyphPos.SixNinths),
        },
        // U+1FB47 LOWER RIGHT BLOCK DIAGONAL LOWER CENTRE TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB48 LOWER RIGHT BLOCK DIAGONAL LOWER LEFT TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB49 LOWER RIGHT BLOCK DIAGONAL LOWER CENTRE TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB4A LOWER RIGHT BLOCK DIAGONAL LOWER LEFT TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB4B LOWER RIGHT BLOCK DIAGONAL LOWER CENTRE TO UPPER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB4C LOWER LEFT BLOCK DIAGONAL UPPER CENTRE TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB4D LOWER LEFT BLOCK DIAGONAL UPPER LEFT TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeNinths),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.One),
        },
        // U+1FB4E LOWER LEFT BLOCK DIAGONAL UPPER CENTRE TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.SixNinths, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB4F LOWER LEFT BLOCK DIAGONAL UPPER LEFT TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.One),
        },
        // U+1FB50 LOWER LEFT BLOCK DIAGONAL UPPER CENTRE TO LOWER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.One),
        },
        // U+1FB51 LOWER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.One, GlyphPos.SixNinths),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.One),
        },
        // U+1FB52 UPPER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO LOWER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB53 UPPER RIGHT BLOCK DIAGONAL LOWER MIDDLE LEFT TO LOWER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.SixNinths),
        },
        // U+1FB54 UPPER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB55 UPPER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.ThreeNinths),
        },
        // U+1FB56 UPPER RIGHT BLOCK DIAGONAL UPPER LEFT TO LOWER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB57 UPPER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO UPPER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB58 UPPER LEFT BLOCK DIAGONAL UPPER MIDDLE LEFT TO UPPER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.ThreeNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB59 UPPER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB5A UPPER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.SixNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB5B UPPER LEFT BLOCK DIAGONAL LOWER LEFT TO UPPER CENTRE
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB5C UPPER LEFT BLOCK DIAGONAL LOWER MIDDLE LEFT TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.ThreeNinths, GlyphPos.Zero, GlyphPos.SixNinths),
        },
        // U+1FB5D UPPER LEFT BLOCK DIAGONAL LOWER CENTRE TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.SixNinths, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB5E UPPER LEFT BLOCK DIAGONAL LOWER LEFT TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.SixNinths, GlyphPos.Zero, GlyphPos.One),
        },
        // U+1FB5F UPPER LEFT BLOCK DIAGONAL LOWER CENTRE TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.ThreeNinths, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB60 UPPER LEFT BLOCK DIAGONAL LOWER LEFT TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.ThreeNinths, GlyphPos.Zero, GlyphPos.One),
        },
        // U+1FB61 UPPER LEFT BLOCK DIAGONAL LOWER CENTRE TO UPPER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.One, GlyphPos.Zero, GlyphPos.One),
        },
        // U+1FB62 UPPER RIGHT BLOCK DIAGONAL UPPER CENTRE TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.ThreeNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB63 UPPER RIGHT BLOCK DIAGONAL UPPER LEFT TO UPPER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.ThreeNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB64 UPPER RIGHT BLOCK DIAGONAL UPPER CENTRE TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.SixNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB65 UPPER RIGHT BLOCK DIAGONAL UPPER LEFT TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.SixNinths, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB66 UPPER RIGHT BLOCK DIAGONAL UPPER CENTRE TO LOWER RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB67 UPPER RIGHT BLOCK DIAGONAL UPPER MIDDLE LEFT TO LOWER MIDDLE RIGHT
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.SixNinths, GlyphPos.Zero, GlyphPos.ThreeNinths),
        },
        // U+1FB68 UPPER AND RIGHT AND LOWER TRIANGULAR THREE QUARTERS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Zero, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Half, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB69 LEFT AND LOWER AND RIGHT TRIANGULAR THREE QUARTERS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Half, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB6A UPPER AND LEFT AND LOWER TRIANGULAR THREE QUARTERS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Half, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB6B LEFT AND UPPER AND RIGHT TRIANGULAR THREE QUARTERS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Half, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB6C LEFT TRIANGULAR ONE QUARTER BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.Half),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB6D UPPER TRIANGULAR ONE QUARTER BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Zero),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Half, GlyphPos.Half, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB6E RIGHT TRIANGULAR ONE QUARTER BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.Zero, GlyphPos.Half, GlyphPos.Half),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB6F LOWER TRIANGULAR ONE QUARTER BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.Zero, GlyphPos.One, GlyphPos.Half, GlyphPos.Half),
            new GlyphInstruction(GlyphShape.ClosedFilledPath, GlyphPos.One, GlyphPos.One, GlyphPos.Min, GlyphPos.Min),
        },
        // U+1FB70 VERTICAL ONE EIGHTH BLOCK-2
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Eighth, GlyphPos.Zero, GlyphPos.Quarter, GlyphPos.One),
        },
        // U+1FB71 VERTICAL ONE EIGHTH BLOCK-3
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Quarter, GlyphPos.Zero, GlyphPos.ThreeEighths, GlyphPos.One),
        },
        // U+1FB72 VERTICAL ONE EIGHTH BLOCK-4
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.ThreeEighths, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB73 VERTICAL ONE EIGHTH BLOCK-5
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.FiveEighths, GlyphPos.One),
        },
        // U+1FB74 VERTICAL ONE EIGHTH BLOCK-6
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.FiveEighths, GlyphPos.Zero, GlyphPos.ThreeQuarters, GlyphPos.One),
        },
        // U+1FB75 VERTICAL ONE EIGHTH BLOCK-7
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.ThreeQuarters, GlyphPos.Zero, GlyphPos.SevenEighths, GlyphPos.One),
        },
        // U+1FB76 HORIZONTAL ONE EIGHTH BLOCK-2
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Eighth, GlyphPos.One, GlyphPos.Quarter),
        },
        // U+1FB77 HORIZONTAL ONE EIGHTH BLOCK-3
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Quarter, GlyphPos.One, GlyphPos.ThreeEighths),
        },
        // U+1FB78 HORIZONTAL ONE EIGHTH BLOCK-4
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeEighths, GlyphPos.One, GlyphPos.Half),
        },
        // U+1FB79 HORIZONTAL ONE EIGHTH BLOCK-5
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One, GlyphPos.FiveEighths),
        },
        // U+1FB7A HORIZONTAL ONE EIGHTH BLOCK-6
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.FiveEighths, GlyphPos.One, GlyphPos.ThreeQuarters),
        },
        // U+1FB7B HORIZONTAL ONE EIGHTH BLOCK-7
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.ThreeQuarters, GlyphPos.One, GlyphPos.SevenEighths),
        },
        // U+1FB7C LEFT AND LOWER ONE EIGHTH BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Eighth, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Eighth, GlyphPos.SevenEighths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB7D LEFT AND UPPER ONE EIGHTH BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Eighth, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Eighth, GlyphPos.Zero, GlyphPos.One, GlyphPos.Eighth),
        },
        // U+1FB7E RIGHT AND UPPER ONE EIGHTH BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.SevenEighths, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.SevenEighths, GlyphPos.Eighth),
        },
        // U+1FB7F RIGHT AND LOWER ONE EIGHTH BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.SevenEighths, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SevenEighths, GlyphPos.SevenEighths, GlyphPos.One),
        },
        // U+1FB80 UPPER AND LOWER ONE EIGHTH BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Eighth),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SevenEighths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB81 HORIZONTAL ONE EIGHTH BLOCK-1358
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Eighth),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Quarter, GlyphPos.One, GlyphPos.ThreeEighths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One, GlyphPos.FiveEighths),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.SevenEighths, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB82 UPPER ONE QUARTER BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Quarter),
        },
        // U+1FB83 UPPER THREE EIGHTHS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeEighths),
        },
        // U+1FB84 UPPER FIVE EIGHTHS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.FiveEighths),
        },
        // U+1FB85 UPPER THREE QUARTERS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.ThreeQuarters),
        },
        // U+1FB86 UPPER SEVEN EIGHTHS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.SevenEighths),
        },
        // U+1FB87 RIGHT ONE QUARTER BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.ThreeQuarters, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB88 RIGHT THREE EIGHTHS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.FiveEighths, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB89 RIGHT FIVE EIGHTHS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.ThreeEighths, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB8A RIGHT THREE QUARTERS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Quarter, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB8B RIGHT SEVEN EIGHTHS BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Eighth, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB8C LEFT HALF MEDIUM SHADE
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled050, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One),
        },
        // U+1FB8D RIGHT HALF MEDIUM SHADE
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled050, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB8E UPPER HALF MEDIUM SHADE
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled050, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Half),
        },
        // U+1FB8F LOWER HALF MEDIUM SHADE
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled050, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB90 INVERSE MEDIUM SHADE
        new[]
        {
            new GlyphInstruction(GlyphShape.Invert050, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB91 UPPER HALF BLOCK AND LOWER HALF INVERSE MEDIUM SHADE
        new[]
        {
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Half),
            new GlyphInstruction(GlyphShape.Invert050, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB92 UPPER HALF INVERSE MEDIUM SHADE AND LOWER HALF BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Invert050, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.One, GlyphPos.Half),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One, GlyphPos.One),
        },
        // U+1FB93 [RESERVED]
        System.Array.Empty<GlyphInstruction>(),
        // U+1FB94 LEFT HALF INVERSE MEDIUM SHADE AND RIGHT HALF BLOCK
        new[]
        {
            new GlyphInstruction(GlyphShape.Invert050, GlyphPos.Zero, GlyphPos.Zero, GlyphPos.Half, GlyphPos.One),
            new GlyphInstruction(GlyphShape.Filled100, GlyphPos.Half, GlyphPos.Zero, GlyphPos.One, GlyphPos.One),
        },
    };
}
