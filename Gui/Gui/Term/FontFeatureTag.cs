using System;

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
