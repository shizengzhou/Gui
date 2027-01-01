namespace Gui.Term;

/// <summary>What one primitive of a built-in glyph is.</summary>
public enum GlyphShape : byte
{
    Filled025,
    Filled050,
    Filled075,
    Filled100,
    Invert050,
    LightLine,
    HeavyLine,
    EmptyRect,
    RoundRect,
    FilledEllipsis,
    EmptyEllipsis,
    ClosedFilledPath,
    OpenLinePath,
}

/// <summary>
/// Where a coordinate sits inside the cell: a fraction between 0 and 1, plus an offset in
/// line widths that lets the table say "half a stroke inside the edge" in five bits. The
/// members are the positions Windows Terminal's own table uses, spelled without underscores.
/// </summary>
public enum GlyphPos : byte
{
    Min,
    Max,
    Zero,
    ZeroAddHalf,
    One,
    OneSubHalf,
    Half,
    HalfSubHalf,
    HalfAddHalf,
    HalfSubOne,
    HalfAddOne,
    Quarter,
    ThreeQuarters,
    TwoSixths,
    ThreeSixths,
    FiveSixths,
    Eighth,
    ThreeEighths,
    FiveEighths,
    SevenEighths,
    TwoNinths,
    ThreeNinths,
    FiveNinths,
    SixNinths,
    EightNinths,
    TwoTwelfths,
    ThreeTwelfths,
    FiveTwelfths,
    SixTwelfths,
    EightTwelfths,
    NineTwelfths,
    ElevenTwelfths,
}

/// <summary>
/// One primitive of a built-in glyph: a shape between two points of the cell. A path
/// primitive contributes its first point, its second, or both; <see cref="GlyphPos.Min"/> in
/// the X of an end leaves that point out.
/// </summary>
public readonly record struct GlyphInstruction(
    GlyphShape Shape,
    GlyphPos BegX,
    GlyphPos BegY,
    GlyphPos EndX,
    GlyphPos EndY)
{
    public bool HasBeg => BegX != GlyphPos.Min;

    public bool HasEnd => EndX != GlyphPos.Min;
}

/// <summary>The absolute endpoints of one primitive, in DIP, and the stroke it is drawn with.</summary>
public readonly record struct GlyphEndpoints(float BegX, float BegY, float EndX, float EndY, float LineWidth);

/// <summary>
/// One cell's geometry for a built-in glyph: where it sits, how wide the light stroke is and
/// how many device pixels a DIP holds. Everything the endpoint math needs is here, so the
/// snapping stays testable without a drawing surface.
/// </summary>
public readonly record struct GlyphCell(
    float Left,
    float Top,
    float Width,
    float Height,
    float LightLineWidth,
    float PixelScale)
{
    /// <summary>The corner radius the rounded rectangle shapes use.</summary>
    public float CornerRadius => System.MathF.Min(LightLineWidth * 5f, System.MathF.Min(Width, Height) * 0.5f);

    /// <summary>
    /// The absolute endpoints of one primitive. Direct2D strokes sit centred on their path,
    /// so a stroke only lands on whole pixels when the path is snapped to the device grid
    /// first and then moved back by half its width - and a hollow rectangle is inset the same
    /// way so its outline stays inside the cell. A line is then held inside the cell by half
    /// its own stroke: Windows Terminal cuts the spill with a clip, which Win2D has no call
    /// for, and a slash whose cap ran into the next cell would be the very seam this whole
    /// table exists to avoid.
    /// </summary>
    public GlyphEndpoints Endpoints(GlyphInstruction instruction)
    {
        (float fraction, float lineWidths) begX = BuiltinGlyphs.Position(instruction.BegX);
        (float fraction, float lineWidths) begY = BuiltinGlyphs.Position(instruction.BegY);
        (float fraction, float lineWidths) endX = BuiltinGlyphs.Position(instruction.EndX);
        (float fraction, float lineWidths) endY = BuiltinGlyphs.Position(instruction.EndY);

        float x0 = begX.fraction * Width + begX.lineWidths * LightLineWidth;
        float y0 = begY.fraction * Height + begY.lineWidths * LightLineWidth;
        float x1 = endX.fraction * Width + endX.lineWidths * LightLineWidth;
        float y1 = endY.fraction * Height + endY.lineWidths * LightLineWidth;

        float lineWidth = instruction.Shape == GlyphShape.HeavyLine ? LightLineWidth * 2f : LightLineWidth;
        float half = lineWidth * 0.5f;
        bool hollow = instruction.Shape is GlyphShape.EmptyRect or GlyphShape.RoundRect;
        bool line = instruction.Shape is GlyphShape.LightLine or GlyphShape.HeavyLine;

        float offsetX = hollow || (line && x0 == x1) ? half : 0f;
        float offsetY = hollow || (line && y0 == y1) ? half : 0f;

        float begXAbs = Left + Snap(x0 - offsetX) + offsetX;
        float begYAbs = Top + Snap(y0 - offsetY) + offsetY;
        float endXAbs = Left + Snap(x1 + offsetX) - offsetX;
        float endYAbs = Top + Snap(y1 + offsetY) - offsetY;

        if (line)
        {
            float minX = Left + half;
            float maxX = System.MathF.Max(minX, Left + Width - half);
            float minY = Top + half;
            float maxY = System.MathF.Max(minY, Top + Height - half);

            begXAbs = System.Math.Clamp(begXAbs, minX, maxX);
            endXAbs = System.Math.Clamp(endXAbs, minX, maxX);
            begYAbs = System.Math.Clamp(begYAbs, minY, maxY);
            endYAbs = System.Math.Clamp(endYAbs, minY, maxY);
        }

        return new GlyphEndpoints(begXAbs, begYAbs, endXAbs, endYAbs, lineWidth);
    }

    private float Snap(float dip) =>
        System.MathF.Round(dip * PixelScale, System.MidpointRounding.AwayFromZero) / PixelScale;
}

/// <summary>
/// The characters a terminal draws from its own cell geometry instead of a font's outline:
/// the rest of the Powerline symbols (U+E0B8..U+E0BF) and the whole Symbols for Legacy
/// Computing block (U+1FB00..U+1FB94). The tables live in the partial that carries them; this
/// half owns the model, the lookup and the coverage a shade primitive gets.
/// </summary>
public static partial class BuiltinGlyphs
{
    public const int PowerlineFirst = 0xE0B8;
    public const int PowerlineCount = 8;

    public const int LegacyComputingFirst = 0x1FB00;
    public const int LegacyComputingCount = 0x95;

    /// <summary>
    /// The primitives of one character, or false when the renderer must keep the font's glyph:
    /// an unassigned code point has no rendition, and so does a codepoint outside both ranges.
    /// </summary>
    public static bool TryGet(int codepoint, out GlyphInstruction[] instructions)
    {
        if (codepoint is >= PowerlineFirst and < PowerlineFirst + PowerlineCount)
        {
            instructions = Powerline[codepoint - PowerlineFirst];
        }
        else if (codepoint is >= LegacyComputingFirst and < LegacyComputingFirst + LegacyComputingCount)
        {
            instructions = LegacyComputing[codepoint - LegacyComputingFirst];
        }
        else
        {
            instructions = System.Array.Empty<GlyphInstruction>();
            return false;
        }

        return instructions.Length > 0;
    }

    /// <summary>
    /// Whether every primitive of an entry is one the renderer can draw. The two ellipse
    /// shapes are not: they are drawn through a clip to the cell, and Win2D has no call for
    /// one, so an entry that used them would spill into its neighbours. No shipped entry does,
    /// and the renderer keeps the font's glyph rather than draw one unclipped.
    /// </summary>
    public static bool IsDrawable(GlyphInstruction[] instructions)
    {
        foreach (GlyphInstruction instruction in instructions)
        {
            if (instruction.Shape is GlyphShape.FilledEllipsis or GlyphShape.EmptyEllipsis)
                return false;
        }

        return instructions.Length > 0;
    }

    /// <summary>
    /// The share of the cell a shade primitive covers. The inverse shade is drawn as a plain
    /// half, exactly like Windows Terminal's own D2D path does it: telling the two apart needs
    /// the pixel shader that path does not use.
    /// </summary>
    public static float ShadeAlpha(GlyphShape shape) => shape switch
    {
        GlyphShape.Filled025 => 0.25f,
        GlyphShape.Filled050 => 0.5f,
        GlyphShape.Filled075 => 0.75f,
        GlyphShape.Invert050 => 0.5f,
        _ => 1f,
    };

    /// <summary>
    /// The fraction of the cell a position stands for, and how many line widths it is moved
    /// by. <see cref="GlyphPos.Min"/> and <see cref="GlyphPos.Max"/> sit half a cell outside,
    /// which is what makes them the "leave this point out" marker of a path instruction.
    /// </summary>
    internal static (float Fraction, float LineWidths) Position(GlyphPos pos) => Positions[(int)pos];

    // One row per GlyphPos, in declaration order.
    private static readonly (float Fraction, float LineWidths)[] Positions =
    {
        (-0.5f, 0f),          // Min
        (1.5f, 0f),           // Max
        (0f, 0f),             // Zero
        (0f, 0.5f),           // ZeroAddHalf
        (1f, 0f),             // One
        (1f, -0.5f),          // OneSubHalf
        (0.5f, 0f),           // Half
        (0.5f, -0.5f),        // HalfSubHalf
        (0.5f, 0.5f),         // HalfAddHalf
        (0.5f, -1f),          // HalfSubOne
        (0.5f, 1f),           // HalfAddOne
        (0.25f, 0f),          // Quarter
        (0.75f, 0f),          // ThreeQuarters
        (2f / 6f, 0f),        // TwoSixths
        (3f / 6f, 0f),        // ThreeSixths
        (5f / 6f, 0f),        // FiveSixths
        (1f / 8f, 0f),        // Eighth
        (3f / 8f, 0f),        // ThreeEighths
        (5f / 8f, 0f),        // FiveEighths
        (7f / 8f, 0f),        // SevenEighths
        (2f / 9f, 0f),        // TwoNinths
        (3f / 9f, 0f),        // ThreeNinths
        (5f / 9f, 0f),        // FiveNinths
        (6f / 9f, 0f),        // SixNinths
        (8f / 9f, 0f),        // EightNinths
        (2f / 12f, 0f),       // TwoTwelfths
        (3f / 12f, 0f),       // ThreeTwelfths
        (5f / 12f, 0f),       // FiveTwelfths
        (6f / 12f, 0f),       // SixTwelfths
        (8f / 12f, 0f),       // EightTwelfths
        (9f / 12f, 0f),       // NineTwelfths
        (11f / 12f, 0f),      // ElevenTwelfths
    };
}
