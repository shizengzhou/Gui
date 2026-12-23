using System;
using System.IO;

namespace Gui.Term;

/// <summary>Resolves a matched relative link path the way the OS opener expects it.</summary>
internal static class LinkPath
{
    /// <summary>
    /// Ghostty resolves a relative path match against the terminal's working directory and
    /// only uses the result when it exists; everything else goes to the opener unchanged.
    /// </summary>
    public static string ResolveForOpening(string text, string workingDirectory)
    {
        if (Path.IsPathRooted(text)) return text;
        if (string.IsNullOrEmpty(workingDirectory)) return text;

        try
        {
            string resolved = Path.GetFullPath(Path.Combine(workingDirectory, text));
            if (File.Exists(resolved) || Directory.Exists(resolved))
                return resolved;
        }
        catch (Exception error) when (error is ArgumentException or NotSupportedException or
                                          PathTooLongException)
        {
            // Not something the file system can resolve; open the raw match instead.
        }

        return text;
    }
}
