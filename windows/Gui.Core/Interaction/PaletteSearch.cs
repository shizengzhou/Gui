using System;
using System.Collections.Generic;

namespace Gui.Term;

/// <summary>
/// Row filtering for the command palette. A row answers either its displayed label or the
/// English text kept beside it, so a Chinese UI still finds commands by their English names.
/// </summary>
internal static class PaletteSearch
{
    public static bool Matches(string displayLabel, string englishLabel, string query) =>
        query.Length == 0 ||
        displayLabel.Contains(query, StringComparison.OrdinalIgnoreCase) ||
        englishLabel.Contains(query, StringComparison.OrdinalIgnoreCase);

    /// <summary>
    /// Orders palette rows by label, case-insensitively, with ":" sorting before letters.
    /// </summary>
    public static int CompareLabels(string left, string right)
    {
        int length = Math.Min(left.Length, right.Length);
        for (int i = 0; i < length; i++)
        {
            char a = AsciiLower(left[i] == ':' ? '\t' : left[i]);
            char b = AsciiLower(right[i] == ':' ? '\t' : right[i]);
            if (a != b) return a < b ? -1 : 1;
        }
        return left.Length.CompareTo(right.Length);
    }

    private static char AsciiLower(char value) =>
        value is >= 'A' and <= 'Z' ? (char)(value + ('a' - 'A')) : value;

    /// <summary>
    /// Every occurrence of <paramref name="query"/> in <paramref name="text"/>, left to right
    /// and case-insensitive, as (start, length) ranges. An empty query has no ranges.
    /// </summary>
    public static IReadOnlyList<(int Start, int Length)> MatchRanges(string text, string query)
    {
        var ranges = new List<(int Start, int Length)>();
        if (query.Length == 0 || text.Length == 0) return ranges;

        int position = 0;
        while (position <= text.Length - query.Length)
        {
            int index = text.IndexOf(query, position, StringComparison.OrdinalIgnoreCase);
            if (index < 0) break;
            ranges.Add((index, query.Length));
            position = index + query.Length;
        }
        return ranges;
    }
}
