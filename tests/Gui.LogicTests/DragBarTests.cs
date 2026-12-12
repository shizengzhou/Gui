using System;
using Gui.Term;
using Windows.Graphics;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// The caption drag bars. <see cref="DragBar.Place"/> trusts two static tables to say what is
/// already on screen, so a bar that is destroyed without being forgotten leaves an entry that
/// the next window's bar can land on: Windows recycles the handle, and Place() then skips the
/// SetWindowPos and ShowWindow that would have made the new bar visible.
/// </summary>
public class DragBarTests
{
    private static readonly RectInt32 Strip = new(10, 20, 300, 32);

    // Handles that belong to no window: the Win32 calls fail harmlessly, which is exactly the
    // situation the tables have to survive. Each test uses its own so the static state is not
    // shared between them.
    private static readonly IntPtr PlacedBar = new(0x0B00B001);
    private static readonly IntPtr HiddenBar = new(0x0B00B002);
    private static readonly IntPtr DestroyedBar = new(0x0B00B003);

    [Fact]
    public void PlacingABarRemembersIt()
    {
        DragBar.Place(PlacedBar, Strip);
        Assert.True(DragBar.IsRemembered(PlacedBar));

        DragBar.Destroy(PlacedBar);
    }

    [Fact]
    public void HidingABarForgetsIt()
    {
        DragBar.Place(HiddenBar, Strip);
        DragBar.Hide(HiddenBar);

        Assert.False(DragBar.IsRemembered(HiddenBar));
    }

    [Fact]
    public void DestroyingABarForgetsIt()
    {
        DragBar.Place(DestroyedBar, Strip);
        DragBar.Destroy(DestroyedBar);

        Assert.False(DragBar.IsRemembered(DestroyedBar));
    }

    [Fact]
    public void DestroyingNothingIsHarmless()
    {
        DragBar.Destroy(IntPtr.Zero);
        Assert.False(DragBar.IsRemembered(IntPtr.Zero));
    }
}
