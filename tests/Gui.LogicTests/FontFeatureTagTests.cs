using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Feature tags are packed the way DWRITE_FONT_FEATURE stores them: the four characters
/// big-endian, the same value DWRITE_MAKE_OPENTYPE_TAG produces. Getting the byte order wrong
/// is invisible: DirectWrite receives a tag no font has and drops the feature, which is how
/// "font-feature = cv01" once did nothing at all.
/// </summary>
public class FontFeatureTagTests
{
    [Fact]
    public void OpenTypeTagMatchesTheDwritePacking()
    {
        // DWRITE_MAKE_OPENTYPE_TAG('c', 'a', 'l', 't') and its neighbours.
        Assert.Equal(0x63616C74u, FontFeatureTag.OpenTypeTag("calt"));
        Assert.Equal(0x6C696761u, FontFeatureTag.OpenTypeTag("liga"));
        // No enum member: character variants are the reason the packing exists.
        Assert.Equal(0x63763031u, FontFeatureTag.OpenTypeTag("cv01"));
    }

    [Theory]
    [InlineData("cv01", true)]
    [InlineData("ss20", true)]
    [InlineData("cv0", false)]
    [InlineData("cv011", false)]
    [InlineData("c\u00e901", false)]
    public void IsTagTakesFourPrintableCharacters(string text, bool expected)
    {
        Assert.Equal(expected, FontFeatureTag.IsTag(text));
    }
}
