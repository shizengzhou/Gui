namespace Gui.Term;

/// <summary>
/// Tracks Windows session-end messages on a top-level window (shutdown, restart or logoff).
/// Windows broadcasts WM_QUERYENDSESSION first, then delivers WM_ENDSESSION with wParam != 0
/// only when the session really ends (wParam == 0 means an application or the user cancelled
/// it). Between the two, closing must not be held up by a "confirm-close-surface" prompt.
/// Kept free of UI types so the decision is unit-testable without a window.
/// </summary>
internal sealed class SessionEndTracker
{
    /// <summary>winuser.h message numbers, also used by the window subclass switch.</summary>
    internal const uint QueryEndSessionMessage = 0x0011;
    internal const uint EndSessionMessage = 0x0016;

    private bool _savedForThisEnding;

    /// <summary>True while Windows is ending the session and has not cancelled it.</summary>
    public bool IsSessionEnding { get; private set; }

    /// <summary>
    /// Feeds a window message. Returns true only on the first confirmed end-session of a
    /// given shutdown, so the caller saves the session once even though every top-level
    /// window receives WM_ENDSESSION.
    /// </summary>
    public bool OnWindowMessage(uint message, bool sessionEnding)
    {
        if (message == QueryEndSessionMessage)
        {
            IsSessionEnding = true;
            return false;
        }

        if (message != EndSessionMessage) return false;

        if (!sessionEnding)
        {
            IsSessionEnding = false;
            _savedForThisEnding = false;
            return false;
        }

        IsSessionEnding = true;
        if (_savedForThisEnding) return false;
        _savedForThisEnding = true;
        return true;
    }
}
