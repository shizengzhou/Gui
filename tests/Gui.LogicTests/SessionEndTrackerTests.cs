using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Shutdown/reboot session saving: Windows only delivers WM_ENDSESSION without a normal
/// window close, so a confirmed WM_ENDSESSION has to trigger the save, a cancelled one must
/// not, and the interval in between must not pop a close-confirmation dialog.
/// Message numbers below come from winuser.h (WM_QUERYENDSESSION = 0x0011,
/// WM_ENDSESSION = 0x0016, WM_CLOSE = 0x0010, WM_DESTROY = 0x0002).
/// </summary>
public class SessionEndTrackerTests
{
    private const uint WmQueryEndSession = 0x0011;
    private const uint WmEndSession = 0x0016;
    private const uint WmClose = 0x0010;
    private const uint WmDestroy = 0x0002;

    [Fact]
    public void ConfirmedShutdownSavesOnceAndSuppressesClosePromptUntilProcessExit()
    {
        var tracker = new SessionEndTracker();

        Assert.False(tracker.OnWindowMessage(WmQueryEndSession, sessionEnding: false));
        Assert.True(tracker.IsSessionEnding);

        Assert.True(tracker.OnWindowMessage(WmEndSession, sessionEnding: true));
        Assert.True(tracker.IsSessionEnding);
        Assert.False(tracker.OnWindowMessage(WmEndSession, sessionEnding: true));
    }

    [Fact]
    public void CancelledShutdownDoesNotSaveAndRestoresCloseConfirmation()
    {
        var tracker = new SessionEndTracker();

        Assert.False(tracker.OnWindowMessage(WmQueryEndSession, sessionEnding: false));
        Assert.True(tracker.IsSessionEnding);

        Assert.False(tracker.OnWindowMessage(WmEndSession, sessionEnding: false));
        Assert.False(tracker.IsSessionEnding);

        // A later real shutdown is a fresh ending and must still save.
        Assert.False(tracker.OnWindowMessage(WmQueryEndSession, sessionEnding: false));
        Assert.True(tracker.OnWindowMessage(WmEndSession, sessionEnding: true));
    }

    [Fact]
    public void OrdinaryWindowCloseAndDestroyDoNotTriggerShutdownSave()
    {
        var tracker = new SessionEndTracker();

        Assert.False(tracker.OnWindowMessage(WmClose, sessionEnding: false));
        Assert.False(tracker.IsSessionEnding);
        Assert.False(tracker.OnWindowMessage(WmDestroy, sessionEnding: false));
        Assert.False(tracker.IsSessionEnding);
        Assert.False(tracker.OnWindowMessage(WmEndSession, sessionEnding: false));
        Assert.False(tracker.IsSessionEnding);
    }
}
