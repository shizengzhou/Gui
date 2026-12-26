using System;

namespace Gui.Term;

/// <summary>Registers process-wide hotkeys through the Win32 message window.</summary>
internal sealed class WindowsGlobalHotkeys : IGlobalHotkeyRegistry
{
    public IDisposable? Register(string chord, Action callback, out string failure) =>
        GlobalHotkey.TryRegister(chord, callback, out failure);
}
