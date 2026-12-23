using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>Copy/paste text transforms shared by the clipboard paths.</summary>
public class ClipboardTextTests
{
    [Fact]
    public void HtmlFromPlainEscapesMarkupAndKeepsLineBreaks()
    {
        string html = ClipboardText.HtmlFromPlain("<tag> & \"text\"");

        Assert.Contains("&lt;tag&gt; &amp; &quot;text&quot;", html);
        Assert.Contains("white-space:pre-wrap", html);
    }

    [Fact]
    public void TrimTrailingSpacesKeepsIndentationAndLineBreaks()
    {
        Assert.Equal("  a\nb\n\tc", ClipboardText.TrimTrailingSpaces("  a  \nb\t\r\n\tc\t "));
    }

    [Theory]
    [InlineData("ls -la", false)]
    [InlineData("ls\t-la", false)]
    [InlineData("ls\nrm -rf", true)]
    [InlineData("ls\r\nwhoami", true)]
    [InlineData("x\u0007y", true)]
    public void UnsafePasteDetectsControlCharactersExceptTab(string text, bool expected)
    {
        Assert.Equal(expected, ClipboardText.IsUnsafePaste(text));
    }
}
