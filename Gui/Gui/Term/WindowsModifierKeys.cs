using System.Collections.Generic;
using Microsoft.UI.Input;
using Windows.System;
using Windows.UI.Core;

namespace Gui.Term;

/// <summary>
/// WinUI key-state adapter for the modifier chord calculation in Gui.Core. "key-remap" is
/// applied once per physical key so shortcuts, key encoding and mouse reports agree.
/// </summary>
internal static class WindowsModifierKeys
{
    public static int Chord(IReadOnlyList<KeyRemap> remaps)
    {
        var states = new ModifierKeyStates(
            IsDown(VirtualKey.Shift), IsDown(VirtualKey.Control), IsDown(VirtualKey.Menu),
            IsDown(VirtualKey.LeftWindows) || IsDown(VirtualKey.RightWindows),
            IsDown(VirtualKey.LeftShift), IsDown(VirtualKey.RightShift),
            IsDown(VirtualKey.LeftControl), IsDown(VirtualKey.RightControl),
            IsDown(VirtualKey.LeftMenu), IsDown(VirtualKey.RightMenu),
            IsDown(VirtualKey.LeftWindows), IsDown(VirtualKey.RightWindows));
        return ModifierKeys.Chord(remaps, states);
    }

    public static bool IsDown(VirtualKey key)
    {
        CoreVirtualKeyStates state = InputKeyboardSource.GetKeyStateForCurrentThread(key);
        return (state & CoreVirtualKeyStates.Down) == CoreVirtualKeyStates.Down;
    }
}
