using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;

namespace Gui.Term;

/// <summary>
/// Replies to xterm's window-size queries from the terminal's own geometry. ConPTY carries
/// only columns and rows, so the VT core cannot answer pixel-sized queries; without these
/// replies programs fall back to a guessed 10x20 cell and send images at the wrong size.
/// </summary>
internal static class WindowSizeQueries
{
    /// <summary>Removes the queries from <paramref name="input"/> and returns their replies.</summary>
    internal static (byte[] Filtered, List<string> Replies) Extract(
        ReadOnlySpan<byte> input, int columns, int rows, uint cellWidth, uint cellHeight)
    {
        var filtered = new List<byte>(input.Length);
        var replies = new List<string>();

        for (int i = 0; i < input.Length; i++)
        {
            if (input[i] == 0x1b && i + 1 < input.Length && input[i + 1] == (byte)'[')
            {
                int cursor = i + 2;
                int number = 0;
                bool digits = false;
                while (cursor < input.Length && input[cursor] >= (byte)'0' && input[cursor] <= (byte)'9')
                {
                    number = number * 10 + input[cursor] - (byte)'0';
                    digits = true;
                    cursor++;
                }
                if (digits && cursor < input.Length && input[cursor] == (byte)'t' &&
                    Reply(number, columns, rows, cellWidth, cellHeight) is { } reply)
                {
                    replies.Add(reply);
                    i = cursor;
                    continue;
                }
            }
            filtered.Add(input[i]);
        }

        return (filtered.ToArray(), replies);
    }

    private static string? Reply(int query, int columns, int rows, uint cellWidth, uint cellHeight)
    {
        if (columns <= 0 || rows <= 0 || cellWidth == 0 || cellHeight == 0) return null;

        return query switch
        {
            // Text area size in pixels: CSI 4 ; height ; width t.
            14 => Report(4, (long)rows * cellHeight, (long)columns * cellWidth),
            // Character cell size in pixels: CSI 6 ; height ; width t.
            16 => Report(6, cellHeight, cellWidth),
            // Text area size in characters: CSI 8 ; height ; width t.
            18 => Report(8, rows, columns),
            // Screen size in characters: CSI 9 ; height ; width t.
            19 => Report(9, rows, columns),
            _ => null,
        };
    }

    private static string Report(int code, long height, long width) =>
        "\x1b[" + code.ToString(CultureInfo.InvariantCulture) + ";" +
        height.ToString(CultureInfo.InvariantCulture) + ";" +
        width.ToString(CultureInfo.InvariantCulture) + "t";
}
