using System.Text;
using Gui.Term.Native;

namespace Gui.Term;

/// <summary>
/// East Asian width rules for the terminal grid: a wide or fullwidth grapheme takes two
/// cells, everything else takes one. This lives apart from the renderer so the rules can be
/// unit tested without pulling in Win2D.
/// </summary>
internal static class WideText
{
    /// <summary>Whether the grapheme is rendered in two cells.</summary>
    public static bool IsWide(string text)
    {
        if (string.IsNullOrEmpty(text)) return false;

        // ASCII and Latin-1 are never double width; skip the rune decode for them.
        if (text[0] < 0x1100) return false;
        if (!Rune.TryGetRuneAt(text, 0, out Rune rune)) return false;

        int cp = rune.Value;
        return cp is (>= 0x1100 and <= 0x115F)     // Hangul Jamo
            or (>= 0x2E80 and <= 0x303E)           // CJK radicals, Kangxi, CJK symbols
            or (>= 0x3041 and <= 0x33FF)           // Kana, CJK compatibility
            or (>= 0x3400 and <= 0x4DBF)           // CJK extension A
            or (>= 0x4E00 and <= 0x9FFF)           // CJK unified ideographs
            or (>= 0xA000 and <= 0xA4CF)           // Yi
            or (>= 0xA960 and <= 0xA97F)           // Hangul Jamo extended A
            or (>= 0xAC00 and <= 0xD7A3)           // Hangul syllables
            or (>= 0xF900 and <= 0xFAFF)           // CJK compatibility ideographs
            or (>= 0xFE10 and <= 0xFE19)           // Vertical forms
            or (>= 0xFE30 and <= 0xFE6F)           // CJK compatibility forms
            or (>= 0xFF00 and <= 0xFF60)           // Fullwidth forms
            or (>= 0xFFE0 and <= 0xFFE6)           // Fullwidth signs
            or (>= 0x1F300 and <= 0x1F64F)         // Emoji
            or (>= 0x1F900 and <= 0x1F9FF)         // Supplemental emoji
            or (>= 0x20000 and <= 0x3FFFD);        // CJK extensions B and beyond
    }

    /// <summary>
    /// The inclusive cell span of one cell, from Ghostty's own cell width: a wide cell and the
    /// head of a spacer own the cell after them, a spacer tail belongs to the cell before it.
    /// Narrow cells are a span of one, so nothing about ordinary text moves.
    /// </summary>
    public static (int Start, int End) SpanOf(int kind, int x)
    {
        if (kind is GuiCoreConstants.WIDE_WIDE or GuiCoreConstants.WIDE_SPACER_HEAD) return (x, x + 1);
        if (kind == GuiCoreConstants.WIDE_SPACER_TAIL && x > 0) return (x - 1, x);
        return (x, x);
    }

    /// <summary>
    /// One horizontal step over a glyph for keyboard selection: from either half of a wide
    /// glyph the endpoint lands just past the whole glyph, so it never stops on half a
    /// character. Narrow cells move by one cell.
    /// </summary>
    public static int Step(int kind, int x, int direction)
    {
        if (direction == 0) return x;
        (int start, int end) = SpanOf(kind, x);
        return direction > 0 ? end + 1 : start - 1;
    }
}
