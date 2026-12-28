using System.Globalization;

namespace Gui.Term;

/// <summary>
/// An OpenType feature tag in the form DirectWrite's DWRITE_FONT_FEATURE expects: the first
/// character in the lowest byte ("calt" is 0x746C6163), which is exactly what the SDK's
/// DWRITE_MAKE_OPENTYPE_TAG produces. The packing lives here so a test can pin the byte order:
/// with the bytes the other way round DirectWrite receives a byte-swapped tag and silently
/// ignores the feature.
/// </summary>
internal static class FontFeatureTag
{
    /// <summary>The OpenType tag of a "font-feature" entry: a sign and an "=value" are stripped.</summary>
    public static string Name(string text)
    {
        string value = text.Trim();
        if (value.Length == 0) return string.Empty;
        if (value[0] is '+' or '-') value = value[1..].TrimStart();

        int separator = value.IndexOf('=');
        if (separator < 0) separator = value.IndexOf(':');
        if (separator >= 0) value = value[..separator];
        return value.Trim().ToLowerInvariant();
    }

    /// <summary>
    /// The OpenType tag and value a "font-feature" entry names. Every four-character tag is
    /// accepted, so stylistic sets (ss01..ss20) and character variants (cv01..cv99) reach
    /// DirectWrite the same way the named features do.
    /// </summary>
    public static bool TryParse(string text, out uint tag, out uint parameter)
    {
        tag = 0;
        parameter = 1;

        string value = text.Trim();
        if (value.Length == 0) return false;

        if (value[0] == '+')
        {
            value = value[1..].TrimStart();
        }
        else if (value[0] == '-')
        {
            value = value[1..].TrimStart();
            parameter = 0;
        }

        int separator = value.IndexOf('=');
        if (separator < 0) separator = value.IndexOf(':');
        if (separator >= 0)
        {
            if (uint.TryParse(value[(separator + 1)..].Trim(), NumberStyles.Integer,
                    CultureInfo.InvariantCulture, out uint parsed))
            {
                parameter = parsed;
            }
            value = value[..separator].Trim();
        }

        string name = value.ToLowerInvariant();
        if (!IsTag(name)) return false;
        tag = OpenTypeTag(name);
        return true;
    }
    /// <summary>Four printable ASCII characters: the shape every OpenType feature tag has.</summary>
    public static bool IsTag(string text)
    {
        if (text.Length != 4) return false;
        foreach (char c in text)
        {
            if (c < 0x20 || c > 0x7E) return false;
        }
        return true;
    }

    /// <summary>The tag as DirectWrite stores it: "calt" is 0x746C6163.</summary>
    public static uint OpenTypeTag(string tag) =>
        ((uint)tag[3] << 24) | ((uint)tag[2] << 16) | ((uint)tag[1] << 8) | tag[0];
}
