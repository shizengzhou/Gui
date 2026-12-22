using System;
using System.Text.RegularExpressions;

namespace Gui.Term;

/// <summary>One URL or file path matched inside a terminal text run.</summary>
internal readonly record struct LinkMatch(string Text, bool IsUrl, int Start, int End);

/// <summary>
/// Ghostty's default URL/path matcher (src/config/url.zig). Keeping the grammar in sync
/// matters: it decides which cells become links, what the preview shows and what is
/// handed to the system opener.
/// </summary>
internal static class LinkMatcher
{
    private const string UrlSchemes =
        @"https?://|mailto:|ftp://|file:|ssh:|git://|ssh://|tel:|magnet:|ipfs://|ipns://|gemini://|gopher://|news:";
    private const string Ipv6UrlPattern = @"(?:\[[:0-9a-fA-F]+(?:[:0-9a-fA-F]*)+\](?::[0-9]+)?)";
    private const string SchemeUrlChars = @"[\w\-.~:/?#@!$&*+,;=%]";
    private const string PathChars = @"[\w\-.~:/?#@!$&*+;=%\\]";
    private const string OptionalBracketedWordSuffix = @"(?:[\(\[]\w*[\)\]])?";
    private const string NoTrailingPunctuation = @"(?<![,.])";
    private const string NoTrailingColon = @"(?<!:)";
    private const string DottedPathLookahead = @"(?=[\w\-.~:/?#@!$&*+;=%\\]*\.)";
    private const string NonDottedPathLookahead = @"(?![\w\-.~:/?#@!$&*+;=%\\]*\.)";
    private const string DottedPathSpaceSegments =
        @"(?:(?<!:) (?!\w+://)(?!\.{0,2}[\\/])(?!~[\\/])[\w\-.~:/?#@!$&*+;=%\\]*[\\/.])*";
    private const string AnyPathSpaceSegments =
        @"(?:(?<!:) (?!\w+://)(?!\.{0,2}[\\/])(?!~[\\/])[\w\-.~:/?#@!$&*+;=%\\]+)*";
    private const string DrivePathPrefix = @"(?<!\w)[A-Za-z]:[\\/]";

    private static readonly Regex Pattern = new(
        "(?:" + UrlSchemes + ")" +
        "(?:" + Ipv6UrlPattern + "|" + SchemeUrlChars + "+" + OptionalBracketedWordSuffix + ")+" +
        NoTrailingPunctuation +
        @"|\bwww\.[\w\-.~:/?#@!$&*+,;=%]+" + NoTrailingPunctuation +
        @"|(?:" +
        @"(?:\.\./|\./|(?<!\w)~/|(?:[\w][\w\-.]*/)*(?<!\w)\$[A-Za-z_]\w*/|\.[\w][\w\-.]*/|" +
        DrivePathPrefix + @"|(?<![\w~/])/(?!/))" +
        "(?:" + DottedPathLookahead + PathChars + "+" + DottedPathSpaceSegments + NoTrailingColon +
        "|" + NonDottedPathLookahead + PathChars + "+" + AnyPathSpaceSegments + NoTrailingColon + ")" +
        @"|" + DottedPathLookahead + @"(?<!\$\d*)(?<!\w)[\w][\w\-.]*/" + PathChars + "+" + NoTrailingColon +
        ")",
        RegexOptions.Compiled,
        // The first compiled match includes the JIT of the generated matcher, which can take
        // hundreds of milliseconds under load, so the timeout leaves room for that before it
        // can guard a pathological line.
        TimeSpan.FromSeconds(2));

    // Distinguishes a scheme match from a path match; only paths are resolved against the
    // terminal's working directory before opening.
    private static readonly Regex UrlSchemePattern = new(
        "^(?:" + UrlSchemes + ")", RegexOptions.Compiled);

    /// <summary>
    /// The URL or file path overlapping the UTF-16 range [<paramref name="start"/>,
    /// <paramref name="end"/>), or null when the range is plain text. A pathological line
    /// must not stall the pointer, so a regex timeout is treated as plain text.
    /// </summary>
    internal static LinkMatch? At(string text, int start, int end)
    {
        try
        {
            foreach (Match match in Pattern.Matches(text))
            {
                int matchStart = match.Index;
                int matchEnd = match.Index + match.Length;
                if (matchEnd <= start || matchStart >= end) continue;

                string value = match.Value;
                bool isUrl = UrlSchemePattern.IsMatch(value) ||
                             value.StartsWith("www.", StringComparison.OrdinalIgnoreCase);
                if (value.StartsWith("www.", StringComparison.OrdinalIgnoreCase))
                    value = "https://" + value;

                return new LinkMatch(value, isUrl, matchStart, matchEnd);
            }
        }
        catch (RegexMatchTimeoutException)
        {
        }

        return null;
    }
}
