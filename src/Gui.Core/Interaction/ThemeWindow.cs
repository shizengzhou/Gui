using System;

namespace Gui.Term;

/// <summary>
/// Arrow-key stepping and window scrolling for the theme picker. The list shows a fixed
/// number of rows at a time and scrolls that window itself, so the highlight always stays
/// inside the visible rows. Kept free of WinUI types so the rules are unit tested.
/// </summary>
internal static class ThemeWindow
{
    /// <summary>Clamps the window's first row so it can still fill itself from the list.</summary>
    public static int ClampStart(int start, int count, int visible)
    {
        if (count <= 0 || visible <= 0) return 0;
        return Math.Clamp(start, 0, Math.Max(0, count - visible));
    }

    /// <summary>
    /// Returns the row to highlight after one arrow key and the window's first row. The
    /// selection wraps at both ends and the window scrolls only as far as the new row needs.
    /// </summary>
    /// <param name="count">Number of matches.</param>
    /// <param name="selected">The highlighted row, or -1 when nothing is selected yet.</param>
    /// <param name="down">True for Down, false for Up.</param>
    /// <param name="visible">Rows the list shows at once.</param>
    /// <param name="start">The window's current first row.</param>
    public static (int Selected, int Start) Step(int count, int selected, bool down, int visible, int start)
    {
        if (count <= 0) return (selected, 0);

        int next = selected < 0 || selected >= count
            ? (down ? 0 : count - 1)
            : (down ? (selected + 1) % count : (selected + count - 1) % count);

        return (next, StartFor(next, count, visible, start));
    }

    /// <summary>Scrolls the window by one page (the mouse wheel step), clamped to the list.</summary>
    public static int Scroll(int count, int start, bool up, int visible)
    {
        int step = up ? -visible : visible;
        return ClampStart(start + step, count, visible);
    }

    private static int StartFor(int index, int count, int visible, int start)
    {
        if (visible <= 0) return 0;
        if (index < start) return index;
        if (index >= start + visible) return index - visible + 1;
        return ClampStart(start, count, visible);
    }
}
