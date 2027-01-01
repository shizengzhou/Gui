using System;
using System.Globalization;

namespace Gui.Term;

/// <summary>
/// Parses the parameters of parameterized keybind actions ("set_font_size:14",
/// "write_scrollback_file:copy,vt", "adjust_selection:page_up"). Kept in Gui.Core so the
/// rules are unit-testable without a window and match macOS and Ghostty's Binding.zig.
/// </summary>
internal static class ActionParameterParser
{
    /// <summary>
    /// Maps Ghostty's ten adjust_selection directions to GHOSTTY_SELECTION_ADJUST_*
    /// (libghostty selection.h: left=0, right=1, up=2, down=3, home=4, end=5, page_up=6,
    /// page_down=7, beginning_of_line=8, end_of_line=9). Ordinal and case-sensitive.
    /// </summary>
    public static bool TryParseSelectionAdjust(string? direction, out int adjustment)
    {
        switch (direction)
        {
            case "left": adjustment = 0; return true;
            case "right": adjustment = 1; return true;
            case "up": adjustment = 2; return true;
            case "down": adjustment = 3; return true;
            case "home": adjustment = 4; return true;
            case "end": adjustment = 5; return true;
            case "page_up": adjustment = 6; return true;
            case "page_down": adjustment = 7; return true;
            case "beginning_of_line": adjustment = 8; return true;
            case "end_of_line": adjustment = 9; return true;
            default: adjustment = 0; return false;
        }
    }

    /// <summary>
    /// Parses write_*_file parameters: "&lt;mode&gt;" or "&lt;mode&gt;,&lt;format&gt;" where mode is
    /// copy/paste/open and format is plain/vt/html (default plain). Returns false otherwise.
    /// </summary>
    public static bool TryParseWriteAction(string? param, out string mode, out string format)
    {
        mode = string.Empty;
        format = "plain";
        if (string.IsNullOrEmpty(param)) return false;

        string[] parts = param.Split(',');
        if (parts.Length < 1 || parts.Length > 2) return false;
        string m = parts[0];
        if (m != "copy" && m != "paste" && m != "open") return false;

        string f = parts.Length == 2 ? parts[1] : "plain";
        if (f != "plain" && f != "vt" && f != "html") return false;

        mode = m;
        format = f;
        return true;
    }

    /// <summary>Parses an invariant finite double; rejects NaN and +/-Infinity.</summary>
    public static bool TryParseFiniteDouble(string? value, out double result) =>
        double.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out result) &&
        double.IsFinite(result);

    /// <summary>Parses an invariant Int32 line count (positive down, negative up).</summary>
    public static bool TryParseInt(string? value, out int result) =>
        int.TryParse(value, NumberStyles.Integer, CultureInfo.InvariantCulture, out result);

    /// <summary>Parses a non-negative scrollback row number.</summary>
    public static bool TryParseRow(string? value, out ulong row) =>
        ulong.TryParse(value, NumberStyles.Integer, CultureInfo.InvariantCulture, out row);

    /// <summary>
    /// Ghostty scroll_page_fractional delta in rows: truncates fraction * rows toward zero
    /// and clamps to +/-1e9 so extreme keybind values cannot overflow.
    /// </summary>
    public static long FractionalScrollRows(double fraction, int rows)
    {
        if (!double.IsFinite(fraction) || rows <= 0) return 0;
        double product = Math.Truncate(fraction * rows);
        if (double.IsNaN(product)) return 0;
        const double limit = 1_000_000_000.0;
        return (long)Math.Clamp(product, -limit, limit);
    }
}
