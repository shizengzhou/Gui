using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Click repeats start a word selection on the second click and a line on the third; the
/// interval and the cell both decide whether a press repeats. The drag flag is what keeps a
/// press that moved from opening a link on release.
/// </summary>
public class PointerGestureTests
{
    private const int Interval = 500;

    [Fact]
    public void SameCellWithinIntervalCountsUpToTripleAndStaysThere()
    {
        var gesture = new PointerGesture();

        Assert.Equal(1, gesture.Press(1000, 4, 2, Interval));
        Assert.Equal(2, gesture.Press(1200, 4, 2, Interval));
        Assert.Equal(3, gesture.Press(1400, 4, 2, Interval));
        Assert.Equal(3, gesture.Press(1600, 4, 2, Interval));
    }

    [Fact]
    public void AnotherCellStartsOver()
    {
        var gesture = new PointerGesture();
        gesture.Press(1000, 4, 2, Interval);

        Assert.Equal(1, gesture.Press(1100, 4, 3, Interval));
        Assert.Equal(2, gesture.Press(1200, 4, 3, Interval));
    }

    [Fact]
    public void TheIntervalBoundaryIsInclusive()
    {
        var gesture = new PointerGesture();
        gesture.Press(1000, 0, 0, Interval);

        // Exactly 500 ms later still repeats; one millisecond past it starts over.
        Assert.Equal(2, gesture.Press(1500, 0, 0, Interval));
        Assert.Equal(1, gesture.Press(2001, 0, 0, Interval));
    }

    [Fact]
    public void AnUnsetIntervalUsesGhosttysFiveHundredMilliseconds()
    {
        var gesture = new PointerGesture();
        gesture.Press(1000, 0, 0, 0);

        // 501 ms is past the fallback, so the click starts over; 499 ms is a repeat.
        Assert.Equal(1, gesture.Press(1501, 0, 0, 0));
        Assert.Equal(2, gesture.Press(2000, 0, 0, 0));
    }

    [Fact]
    public void DragStartsOnlyAfterLeavingThePressCell()
    {
        var gesture = new PointerGesture();
        gesture.BeginDrag(5, 3);

        Assert.False(gesture.Dragged);
        Assert.False(gesture.DragTo(5, 3, outside: false));
        Assert.False(gesture.Dragged);

        Assert.True(gesture.DragTo(6, 3, outside: false));
        Assert.True(gesture.Dragged);
    }

    [Fact]
    public void LeavingTheSurfaceIsADragEvenOnTheAnchorCell()
    {
        var gesture = new PointerGesture();
        gesture.BeginDrag(5, 3);

        // The clamped cell still reads as the anchor; the pointer is off the text.
        Assert.True(gesture.DragTo(5, 3, outside: true));
        Assert.True(gesture.Dragged);
    }

    [Fact]
    public void ADragStaysSetAndANewPressClearsIt()
    {
        var gesture = new PointerGesture();
        gesture.BeginDrag(1, 1);
        gesture.DragTo(2, 1, outside: false);

        Assert.True(gesture.DragTo(1, 1, outside: false));

        gesture.BeginDrag(1, 1);
        Assert.False(gesture.Dragged);
    }
}
