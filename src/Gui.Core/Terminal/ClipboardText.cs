using System.Net;

namespace Gui.Term;

/// <summary>Pure text transforms used by copy and paste.</summary>
internal static class ClipboardText
{
    /// <summary>Wraps terminal text into a preformatted HTML document.</summary>
    public static string HtmlFromPlain(string plain)
    {
        string body = WebUtility.HtmlEncode(plain);
        return "<!DOCTYPE html><html><head><meta charset=\"utf-8\"></head>" +
               "<body><pre style=\"font-family:Consolas,monospace;white-space:pre-wrap\">" +
               body + "</pre></body></html>";
    }

    /// <summary>Trims the whitespace that ends every line, leaving leading indentation alone.</summary>
    public static string TrimTrailingSpaces(string value)
    {
        string[] lines = value.Split('\n');
        for (int i = 0; i < lines.Length; i++)
            lines[i] = lines[i].TrimEnd(' ', '\t', '\r');
        return string.Join("\n", lines);
    }

    /// <summary>
    /// True when pasting <paramref name="text"/> needs a confirmation: a newline or a control
    /// character other than a tab could run a command the user did not mean to paste.
    /// </summary>
    public static bool IsUnsafePaste(string text)
    {
        foreach (char c in text)
        {
            if (c is '\n' or '\r') return true;
            if (char.IsControl(c) && c != '\t') return true;
        }
        return false;
    }
}
