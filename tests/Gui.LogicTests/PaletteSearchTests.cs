using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The command palette's filter: a row matches its displayed label and the English text kept
/// beside it, so a query still finds a command when the UI is translated to Chinese.
/// </summary>
public class PaletteSearchTests
{
    [Fact]
    public void MatchesTheDisplayedAndTheEnglishLabel()
    {
        Assert.True(PaletteSearch.Matches("拆分分屏", "Split Right", "split"));
        Assert.True(PaletteSearch.Matches("拆分分屏", "Split Right", "拆分"));
        Assert.True(PaletteSearch.Matches("拆分分屏", "Split Right", "SPLIT"));
    }

    [Fact]
    public void EmptyQueryShowsEveryRow()
    {
        Assert.True(PaletteSearch.Matches("拆分分屏", "Split Right", string.Empty));
    }

    [Fact]
    public void UnrelatedQueryHidesTheRow()
    {
        Assert.False(PaletteSearch.Matches("拆分分屏", "Split Right", "theme"));
        Assert.False(PaletteSearch.Matches("拆分分屏", "Split Right", "主题"));
    }

    [Fact]
    public void MatchRangesFindsEveryOccurrenceIgnoringCase()
    {
        Assert.Equal(new[] { (0, 3), (5, 3) }, PaletteSearch.MatchRanges("Tab: tab", "tab"));
        Assert.Equal(new[] { (0, 2), (2, 2) }, PaletteSearch.MatchRanges("aaaa", "aa"));
        Assert.Equal(new[] { (2, 2) }, PaletteSearch.MatchRanges("复制标签页", "标签"));
    }

    [Fact]
    public void MatchRangesIsEmptyForAnEmptyQueryOrNoMatch()
    {
        Assert.Empty(PaletteSearch.MatchRanges("Split Right", string.Empty));
        Assert.Empty(PaletteSearch.MatchRanges("Split Right", "theme"));
        Assert.Empty(PaletteSearch.MatchRanges(string.Empty, "split"));
    }

    [Fact]
    public void CompareLabelsIsCaseInsensitiveAndSortsColonsFirst()
    {
        Assert.True(PaletteSearch.CompareLabels("Alpha", "alpha") == 0);
        Assert.True(PaletteSearch.CompareLabels("apple", "Banana") < 0);
        Assert.True(PaletteSearch.CompareLabels("a:b", "ab") < 0);
        Assert.True(PaletteSearch.CompareLabels("a", "ab") < 0);
    }
}
