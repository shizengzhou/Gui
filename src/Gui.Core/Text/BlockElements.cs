namespace Gui.Term;

/// <summary>
/// One filled rectangle of a block element, in eighths of the cell: (0,0) is the top left
/// corner and (8,8) the bottom right one, so every edge of a block lands on a cell edge
/// whatever the font's own glyph does.
/// </summary>
public readonly record struct BlockRect(byte Left, byte Top, byte Right, byte Bottom)
{
    public bool IsEmpty => Right <= Left || Bottom <= Top;
}

/// <summary>How much of the cell one of the shade characters (U+2591..U+2593) covers.</summary>
public enum BlockShade : byte
{
    None = 0,
    Light = 1,
    Medium = 2,
    Dark = 3,
}

/// <summary>
/// What one character of the block-elements block (U+2580..U+259F) is made of: at most two
/// filled rectangles, or a shade over the whole cell. The renderer turns this into fills,
/// the way Ghostty and Windows Terminal draw these characters from the cell geometry: a
/// font's full block rarely spans the exact cell, so a bar or a ramp built from blocks gets
/// a ragged edge and a height of its own, and one character falling back to a different
/// face is enough to make the neighbours disagree.
/// </summary>
public readonly record struct BlockSpec(
    BlockRect First,
    BlockRect Second = default,
    BlockShade Shade = BlockShade.None)
{
    /// <summary>True when nothing would be drawn, which is what an undescribed rune yields.</summary>
    public bool IsEmpty => First.IsEmpty && Second.IsEmpty;

    /// <summary>The share of the cell the character covers; 1 for every solid block.</summary>
    public float Coverage => Shade switch
    {
        BlockShade.Light => 0.25f,
        BlockShade.Medium => 0.5f,
        BlockShade.Dark => 0.75f,
        _ => 1f,
    };
}

/// <summary>
/// The block-elements block, described rather than drawn, the same idea as the box-drawing
/// table next to it. Every character of U+2580..U+259F is covered; a rune that is not in
/// the table returns false so the renderer keeps the font's glyph for it.
/// </summary>
public static class BlockElements
{
    private static readonly BlockRect Whole = new(0, 0, 8, 8);

    private static BlockRect Fill(byte left, byte top, byte right, byte bottom) => new(left, top, right, bottom);

    public static bool TryGet(char rune, out BlockSpec spec)
    {
        spec = rune switch
        {
            '\u2580' => new BlockSpec(Fill(0, 0, 8, 4)),   // UPPER HALF BLOCK
            '\u2581' => new BlockSpec(Fill(0, 7, 8, 8)),   // LOWER ONE EIGHTH BLOCK
            '\u2582' => new BlockSpec(Fill(0, 6, 8, 8)),   // LOWER ONE QUARTER BLOCK
            '\u2583' => new BlockSpec(Fill(0, 5, 8, 8)),   // LOWER THREE EIGHTHS BLOCK
            '\u2584' => new BlockSpec(Fill(0, 4, 8, 8)),   // LOWER HALF BLOCK
            '\u2585' => new BlockSpec(Fill(0, 3, 8, 8)),   // LOWER FIVE EIGHTHS BLOCK
            '\u2586' => new BlockSpec(Fill(0, 2, 8, 8)),   // LOWER THREE QUARTERS BLOCK
            '\u2587' => new BlockSpec(Fill(0, 1, 8, 8)),   // LOWER SEVEN EIGHTHS BLOCK
            '\u2588' => new BlockSpec(Whole),              // FULL BLOCK
            '\u2589' => new BlockSpec(Fill(0, 0, 7, 8)),   // LEFT SEVEN EIGHTHS BLOCK
            '\u258A' => new BlockSpec(Fill(0, 0, 6, 8)),   // LEFT THREE QUARTERS BLOCK
            '\u258B' => new BlockSpec(Fill(0, 0, 5, 8)),   // LEFT FIVE EIGHTHS BLOCK
            '\u258C' => new BlockSpec(Fill(0, 0, 4, 8)),   // LEFT HALF BLOCK
            '\u258D' => new BlockSpec(Fill(0, 0, 3, 8)),   // LEFT THREE EIGHTHS BLOCK
            '\u258E' => new BlockSpec(Fill(0, 0, 2, 8)),   // LEFT ONE QUARTER BLOCK
            '\u258F' => new BlockSpec(Fill(0, 0, 1, 8)),   // LEFT ONE EIGHTH BLOCK
            '\u2590' => new BlockSpec(Fill(4, 0, 8, 8)),   // RIGHT HALF BLOCK
            '\u2591' => new BlockSpec(Whole, Shade: BlockShade.Light),   // LIGHT SHADE
            '\u2592' => new BlockSpec(Whole, Shade: BlockShade.Medium),  // MEDIUM SHADE
            '\u2593' => new BlockSpec(Whole, Shade: BlockShade.Dark),    // DARK SHADE
            '\u2594' => new BlockSpec(Fill(0, 0, 8, 1)),   // UPPER ONE EIGHTH BLOCK
            '\u2595' => new BlockSpec(Fill(7, 0, 8, 8)),   // RIGHT ONE EIGHTH BLOCK
            '\u2596' => new BlockSpec(Fill(0, 4, 4, 8)),   // QUADRANT LOWER LEFT
            '\u2597' => new BlockSpec(Fill(4, 4, 8, 8)),   // QUADRANT LOWER RIGHT
            '\u2598' => new BlockSpec(Fill(0, 0, 4, 4)),   // QUADRANT UPPER LEFT
            '\u2599' => new BlockSpec(Fill(0, 0, 4, 8), Fill(4, 4, 8, 8)),  // UPPER LEFT AND LOWER LEFT AND LOWER RIGHT
            '\u259A' => new BlockSpec(Fill(0, 0, 4, 4), Fill(4, 4, 8, 8)),  // UPPER LEFT AND LOWER RIGHT
            '\u259B' => new BlockSpec(Fill(0, 0, 8, 4), Fill(0, 4, 4, 8)),  // UPPER LEFT AND UPPER RIGHT AND LOWER LEFT
            '\u259C' => new BlockSpec(Fill(0, 0, 8, 4), Fill(4, 4, 8, 8)),  // UPPER LEFT AND UPPER RIGHT AND LOWER RIGHT
            '\u259D' => new BlockSpec(Fill(4, 0, 8, 4)),   // QUADRANT UPPER RIGHT
            '\u259E' => new BlockSpec(Fill(4, 0, 8, 4), Fill(0, 4, 4, 8)),  // UPPER RIGHT AND LOWER LEFT
            '\u259F' => new BlockSpec(Fill(4, 0, 8, 4), Fill(0, 4, 8, 8)),  // UPPER RIGHT AND LOWER LEFT AND LOWER RIGHT
            _ => default,
        };

        return !spec.IsEmpty;
    }

    /// <summary>
    /// Whether a shade's dot grid fills the dot at this row and column. The three shades are
    /// one checkerboard counted differently, the way kitty draws them: a light shade keeps
    /// the dots of even rows and columns, a medium one keeps the pairs of equal parity, and
    /// a dark one is the light shade's complement, so the two tile a cell exactly.
    /// </summary>
    public static bool ShadeDot(BlockShade shade, int row, int column) => shade switch
    {
        BlockShade.Light => (row & 1) == 0 && (column & 1) == 0,
        BlockShade.Medium => ((row ^ column) & 1) == 0,
        BlockShade.Dark => !((row & 1) == 0 && (column & 1) == 0),
        _ => false,
    };
}
