using System.Globalization;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Parameter parsing rules for the Ghostty keybind actions added to ActionCatalog.
/// Oracles: GHOSTTY_SELECTION_ADJUST_* in libghostty's header and Ghostty Binding.zig's
/// write_*_file &lt;mode&gt;[,&lt;format&gt;] grammar.
/// </summary>
public class ActionParameterParserTests
{
    [Theory]
    [InlineData("left", 0)]
    [InlineData("right", 1)]
    [InlineData("up", 2)]
    [InlineData("down", 3)]
    [InlineData("home", 4)]
    [InlineData("end", 5)]
    [InlineData("page_up", 6)]
    [InlineData("page_down", 7)]
    [InlineData("beginning_of_line", 8)]
    [InlineData("end_of_line", 9)]
    public void SelectionDirectionUsesLibghosttyAdjustEnum(string direction, int expected)
    {
        Assert.True(ActionParameterParser.TryParseSelectionAdjust(direction, out int actual));
        Assert.Equal(expected, actual);
    }

    [Theory]
    [InlineData("left", 0)] // case-sensitive exact spellings only
    public void SelectionDirectionRejectsUnknownOrWrongCase(string direction, int _)
    {
        Assert.False(ActionParameterParser.TryParseSelectionAdjust("Page_Up", out _));
        Assert.False(ActionParameterParser.TryParseSelectionAdjust(direction.ToUpperInvariant(), out _));
        Assert.False(ActionParameterParser.TryParseSelectionAdjust("", out _));
        Assert.False(ActionParameterParser.TryParseSelectionAdjust(null, out _));
    }

    [Theory]
    [InlineData("copy", "copy", "plain")]
    [InlineData("paste", "paste", "plain")]
    [InlineData("open,vt", "open", "vt")]
    [InlineData("copy,html", "copy", "html")]
    public void WriteFileParameterAcceptsModeAndOptionalFormat(string input, string mode, string format)
    {
        Assert.True(ActionParameterParser.TryParseWriteAction(input, out string m, out string f));
        Assert.Equal(mode, m);
        Assert.Equal(format, f);
    }

    [Theory]
    [InlineData("copy,xml")]
    [InlineData("copy,plain,extra")]
    [InlineData("copy,")]
    [InlineData(",plain")]
    [InlineData("bogus")]
    [InlineData("COPY")]
    [InlineData("copy,VT")]
    [InlineData("")]
    public void WriteFileParameterRejectsInvalidSpecStrings(string input) =>
        Assert.False(ActionParameterParser.TryParseWriteAction(input, out _, out _));

    [Fact]
    public void FiniteDoubleParserRejectsNonFiniteAndUsesInvariantCulture()
    {
        Assert.True(ActionParameterParser.TryParseFiniteDouble("14.5", out double v));
        Assert.Equal(14.5, v);
        Assert.True(ActionParameterParser.TryParseFiniteDouble("-0.5", out double n));
        Assert.Equal(-0.5, n);

        foreach (string bad in new[] { "NaN", "nan", "Infinity", "-Infinity", "inf", "1e999", "", "abc" })
            Assert.False(ActionParameterParser.TryParseFiniteDouble(bad, out _), bad);

        var prev = CultureInfo.CurrentCulture;
        try
        {
            CultureInfo.CurrentCulture = CultureInfo.GetCultureInfo("fr-FR");
            Assert.True(ActionParameterParser.TryParseFiniteDouble("0.5", out double invariant));
            Assert.Equal(0.5, invariant);
            Assert.False(ActionParameterParser.TryParseFiniteDouble("0,5", out _));
        }
        finally
        {
            CultureInfo.CurrentCulture = prev;
        }
    }

    [Fact]
    public void IntegerAndRowParsersEnforceBounds()
    {
        Assert.True(ActionParameterParser.TryParseInt("-3", out int neg));
        Assert.Equal(-3, neg);
        Assert.False(ActionParameterParser.TryParseInt("2147483648", out _));
        Assert.False(ActionParameterParser.TryParseInt("1.5", out _));

        Assert.True(ActionParameterParser.TryParseRow("0", out ulong zero));
        Assert.Equal(0UL, zero);
        Assert.False(ActionParameterParser.TryParseRow("-1", out _));
        Assert.False(ActionParameterParser.TryParseRow("abc", out _));
    }

    [Fact]
    public void FractionalScrollTruncatesTowardZeroAndClamps()
    {
        Assert.Equal(12L, ActionParameterParser.FractionalScrollRows(0.5, 24));
        Assert.Equal(-12L, ActionParameterParser.FractionalScrollRows(-0.5, 24));
        Assert.Equal(0L, ActionParameterParser.FractionalScrollRows(0.25, 3));  // trunc(0.75) = 0
        Assert.Equal(0L, ActionParameterParser.FractionalScrollRows(-0.25, 3)); // trunc(-0.75) = 0
        Assert.Equal(1L, ActionParameterParser.FractionalScrollRows(0.5, 3));   // trunc(1.5) = 1
        Assert.Equal(1_000_000_000L, ActionParameterParser.FractionalScrollRows(1e300, 80));
        Assert.Equal(-1_000_000_000L, ActionParameterParser.FractionalScrollRows(-1e300, 80));
        Assert.Equal(0L, ActionParameterParser.FractionalScrollRows(double.NaN, 24));
        Assert.Equal(0L, ActionParameterParser.FractionalScrollRows(0.5, 0));
    }

    [Fact]
    public void ParameterizedCatalogExemplarsAllParse()
    {
        foreach (ActionInfo info in ActionCatalog.All)
        {
            int colon = info.Id.IndexOf(':');
            if (colon < 0) continue;
            string head = info.Id[..colon];
            string arg = info.Id[(colon + 1)..];
            switch (head)
            {
                case "adjust_selection":
                    Assert.True(ActionParameterParser.TryParseSelectionAdjust(arg, out _), info.Id);
                    break;
                case "set_font_size":
                case "scroll_page_fractional":
                    Assert.True(ActionParameterParser.TryParseFiniteDouble(arg, out _), info.Id);
                    break;
                case "scroll_page_lines":
                    Assert.True(ActionParameterParser.TryParseInt(arg, out _), info.Id);
                    break;
                case "scroll_to_row":
                    Assert.True(ActionParameterParser.TryParseRow(arg, out _), info.Id);
                    break;
                case "write_screen_file":
                case "write_scrollback_file":
                case "write_selection_file":
                    Assert.True(ActionParameterParser.TryParseWriteAction(arg, out _, out _), info.Id);
                    break;
            }
        }
    }
}
