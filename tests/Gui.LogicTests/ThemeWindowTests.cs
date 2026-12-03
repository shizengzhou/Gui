using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The theme picker shows a fixed window of rows and scrolls it with the arrow keys. These
/// rules used to live inside the palette; keeping them here means a regression in the window
/// maths breaks a test instead of making the highlight run off the visible rows again.
/// </summary>
public class ThemeWindowTests
{
    [Theory]
    [InlineData(0, true, 1, 0)]
    [InlineData(1, true, 2, 0)]
    [InlineData(7, true, 8, 1)]
    [InlineData(8, true, 9, 2)]
    [InlineData(9, true, 0, 0)]
    [InlineData(0, false, 9, 2)]
    [InlineData(9, false, 8, 1)]
    public void StepKeepsTheSelectionInsideTheWindow(int selected, bool down, int expectedSelected, int expectedStart)
    {
        (int next, int start) = ThemeWindow.Step(count: 10, selected, down, visible: 8, start: 0);

        Assert.Equal(expectedSelected, next);
        Assert.Equal(expectedStart, start);
    }

    [Fact]
    public void StepScrollsTheWindowWhenTheSelectionLeavesIt()
    {
        Assert.Equal((9, 2), ThemeWindow.Step(count: 10, selected: 8, down: true, visible: 8, start: 0));
        Assert.Equal((8, 2), ThemeWindow.Step(count: 10, selected: 9, down: false, visible: 8, start: 2));
    }

    [Fact]
    public void StepWrapsAtBothEnds()
    {
        Assert.Equal((0, 0), ThemeWindow.Step(count: 10, selected: 9, down: true, visible: 8, start: 2));
        Assert.Equal((9, 2), ThemeWindow.Step(count: 10, selected: 0, down: false, visible: 8, start: 0));
    }

    [Fact]
    public void StepFromNoSelectionPicksTheFirstOrLastRow()
    {
        Assert.Equal((0, 0), ThemeWindow.Step(count: 10, selected: -1, down: true, visible: 8, start: 0));
        Assert.Equal((9, 2), ThemeWindow.Step(count: 10, selected: -1, down: false, visible: 8, start: 0));
    }

    [Fact]
    public void StepLeavesAnEmptyListAlone()
    {
        Assert.Equal((-1, 0), ThemeWindow.Step(count: 0, selected: -1, down: true, visible: 8, start: 0));
    }

    [Theory]
    [InlineData(0, 10, 8, 0)]
    [InlineData(1, 10, 8, 1)]
    [InlineData(2, 10, 8, 2)]
    [InlineData(3, 10, 8, 2)]
    [InlineData(-1, 10, 8, 0)]
    [InlineData(5, 3, 8, 0)]
    [InlineData(0, 0, 8, 0)]
    public void ClampStartKeepsTheWindowFilledFromTheList(int start, int count, int visible, int expected)
    {
        Assert.Equal(expected, ThemeWindow.ClampStart(start, count, visible));
    }

    [Fact]
    public void ScrollMovesOnePageAndClamps()
    {
        Assert.Equal(8, ThemeWindow.Scroll(count: 20, start: 0, up: false, visible: 8));
        Assert.Equal(0, ThemeWindow.Scroll(count: 20, start: 8, up: true, visible: 8));
        Assert.Equal(12, ThemeWindow.Scroll(count: 20, start: 12, up: false, visible: 8));
        Assert.Equal(0, ThemeWindow.Scroll(count: 20, start: 0, up: true, visible: 8));
    }

    [Fact]
    public void ScrollLeavesAnEmptyListAtZero()
    {
        Assert.Equal(0, ThemeWindow.Scroll(count: 0, start: 0, up: false, visible: 8));
    }
}
