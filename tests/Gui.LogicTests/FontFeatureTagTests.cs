using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Feature tags are packed the way DWRITE_FONT_FEATURE stores them: the first character in the
/// lowest byte, the same value DWRITE_MAKE_OPENTYPE_TAG produces. Getting the byte order wrong
/// is invisible: DirectWrite receives a tag no font has and drops the feature, which is how
/// "font-feature = cv01" once did nothing at all.
/// </summary>
public class FontFeatureTagTests
{
    [Fact]
    public void OpenTypeTagMatchesTheDwritePacking()
    {
        // dwrite.h documents DWRITE_MAKE_OPENTYPE_TAG('c','c','m','p') as 0x706D6363.
        Assert.Equal(0x706D6363u, FontFeatureTag.OpenTypeTag("ccmp"));
        Assert.Equal(0x746C6163u, FontFeatureTag.OpenTypeTag("calt"));
        Assert.Equal(0x6167696Cu, FontFeatureTag.OpenTypeTag("liga"));
        // No enum member: character variants are the reason the packing exists.
        Assert.Equal(0x31307663u, FontFeatureTag.OpenTypeTag("cv01"));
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

    [Theory]
    [InlineData("liga", 0x6167696Cu, 1u)]
    [InlineData("+liga", 0x6167696Cu, 1u)]
    [InlineData("-liga", 0x6167696Cu, 0u)]
    [InlineData("cv01=2", 0x31307663u, 2u)]
    [InlineData("cv01:3", 0x31307663u, 3u)]
    [InlineData(" SS01 ", 0x31307373u, 1u)]
    public void TryParseReadsTheTagAndValue(string entry, uint expectedTag, uint expectedValue)
    {
        Assert.True(FontFeatureTag.TryParse(entry, out uint tag, out uint parameter));
        Assert.Equal(expectedTag, tag);
        Assert.Equal(expectedValue, parameter);
    }

    [Theory]
    [InlineData("")]
    [InlineData("ab")]
    [InlineData("abcdef")]
    public void TryParseRejectsNamesThatAreNotTags(string entry)
    {
        Assert.False(FontFeatureTag.TryParse(entry, out _, out _));
    }

    [Theory]
    [InlineData("+liga", "liga")]
    [InlineData("-ss01=2", "ss01")]
    [InlineData("cv01:3", "cv01")]
    [InlineData("  calt  ", "calt")]
    public void NameStripsSignAndValue(string entry, string expected)
    {
        Assert.Equal(expected, FontFeatureTag.Name(entry));
    }
}
