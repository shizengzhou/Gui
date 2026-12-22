using System;
using System.Runtime.InteropServices;
using Windows.System;

namespace Gui.Term;

/// <summary>
/// Windows key adapter: maps WinUI virtual keys onto <see cref="TerminalKey"/> and reads the
/// active keyboard layout's text for the key. The layout/encoding queries are Windows-only;
/// the terminal's key identity and bindings live in Gui.Core.
/// </summary>
internal static class WindowsKeyMap
{
    public static TerminalKey ToKey(VirtualKey key)
    {
        int vk = (int)key;

        if (vk >= (int)VirtualKey.A && vk <= (int)VirtualKey.Z)
            return (TerminalKey)((int)TerminalKey.A + (vk - (int)VirtualKey.A));
        if (vk >= (int)VirtualKey.Number0 && vk <= (int)VirtualKey.Number9)
            return (TerminalKey)((int)TerminalKey.Digit0 + (vk - (int)VirtualKey.Number0));
        if (vk >= (int)VirtualKey.NumberPad0 && vk <= (int)VirtualKey.NumberPad9)
            return (TerminalKey)((int)TerminalKey.Numpad0 + (vk - (int)VirtualKey.NumberPad0));
        if (vk >= (int)VirtualKey.F1 && vk <= (int)VirtualKey.F24)
            return (TerminalKey)((int)TerminalKey.F1 + (vk - (int)VirtualKey.F1));

        switch (key)
        {
            case VirtualKey.Space: return TerminalKey.Space;
            case VirtualKey.Enter: return TerminalKey.Enter;
            case VirtualKey.Tab: return TerminalKey.Tab;
            case VirtualKey.Escape: return TerminalKey.Escape;
            case VirtualKey.Back: return TerminalKey.Backspace;
            case VirtualKey.Delete: return TerminalKey.Delete;
            case VirtualKey.Insert: return TerminalKey.Insert;
            case VirtualKey.Home: return TerminalKey.Home;
            case VirtualKey.End: return TerminalKey.End;
            case VirtualKey.PageUp: return TerminalKey.PageUp;
            case VirtualKey.PageDown: return TerminalKey.PageDown;
            case VirtualKey.Left: return TerminalKey.ArrowLeft;
            case VirtualKey.Right: return TerminalKey.ArrowRight;
            case VirtualKey.Up: return TerminalKey.ArrowUp;
            case VirtualKey.Down: return TerminalKey.ArrowDown;
            case VirtualKey.NumberKeyLock: return TerminalKey.NumLock;
            case VirtualKey.Multiply: return TerminalKey.NumpadMultiply;
            case VirtualKey.Add: return TerminalKey.NumpadAdd;
            case VirtualKey.Separator: return TerminalKey.NumpadSeparator;
            case VirtualKey.Subtract: return TerminalKey.NumpadSubtract;
            case VirtualKey.Decimal: return TerminalKey.NumpadDecimal;
            case VirtualKey.Divide: return TerminalKey.NumpadDivide;
            case VirtualKey.Scroll: return TerminalKey.ScrollLock;
            case VirtualKey.Pause: return TerminalKey.Pause;
            case VirtualKey.Print: return TerminalKey.PrintScreen;
            case VirtualKey.CapitalLock: return TerminalKey.CapsLock;
            // Windows exposes one virtual key per modifier, while the kitty protocol names
            // the physical side. The left one is the best available answer.
            case VirtualKey.Shift: return TerminalKey.ShiftLeft;
            case VirtualKey.Control: return TerminalKey.ControlLeft;
            case VirtualKey.Menu: return TerminalKey.AltLeft;
            case VirtualKey.LeftWindows: return TerminalKey.MetaLeft;
            case VirtualKey.RightWindows: return TerminalKey.MetaRight;
        }

        return vk switch
        {
            0xBA => TerminalKey.Semicolon,
            0xBB => TerminalKey.Equal,
            0xBC => TerminalKey.Comma,
            0xBD => TerminalKey.Minus,
            0xBE => TerminalKey.Period,
            0xBF => TerminalKey.Slash,
            0xC0 => TerminalKey.Backquote,
            0xDB => TerminalKey.BracketLeft,
            0xDC => TerminalKey.Backslash,
            0xDD => TerminalKey.BracketRight,
            0xDE => TerminalKey.Quote,
            _ => TerminalKey.Unidentified,
        };
    }

    /// <summary>The physical key code Windows reports for this virtual key.</summary>
    public static int FromVirtualKey(VirtualKey key) => KeyMap.FromTerminalKey(ToKey(key));

    // ---------------- text under the active layout ----------------

    private const uint VK_CONTROL = 0x11;
    private const uint VK_MENU = 0x12;

    /// <summary>
    /// The text a physical key types under the active layout, with Ctrl/Alt transformations
    /// removed (the kitty protocol wants the layout character, not the control code). Empty
    /// for dead keys, which belong to the IME.
    /// </summary>
    internal static string Text(VirtualKey key)
    {
        IntPtr layout = GetKeyboardLayout(0);
        var state = new byte[256];
        GetKeyboardState(state);

        if ((state[VK_CONTROL] & 0x80) != 0 || (state[VK_MENU] & 0x80) != 0)
        {
            // AltGr arrives as Ctrl+Alt and does produce text ("@" on a German layout), so
            // the real state is tried first; a Ctrl or Alt chord yields a control character
            // and falls through to the text without those modifiers.
            string altGr = Printable(Convert(key, state, layout));
            if (altGr.Length > 0) return altGr;

            var plain = (byte[])state.Clone();
            plain[VK_CONTROL] = 0;
            plain[VK_MENU] = 0;
            return Printable(Convert(key, plain, layout));
        }

        return Printable(Convert(key, state, layout));
    }

    /// <summary>
    /// The codepoint a key produces with no modifiers, which is what the kitty protocol
    /// reports as the key code (Shift+A is still reported as "a" plus a Shift modifier).
    /// </summary>
    internal static uint UnshiftedCodepoint(VirtualKey key)
    {
        string text = Printable(Convert(key, new byte[256], GetKeyboardLayout(0)));
        if (text.Length == 0) return 0;
        return (uint)char.ConvertToUtf32(text, 0);
    }

    private static string Convert(VirtualKey key, byte[] state, IntPtr layout)
    {
        uint vk = (uint)key;
        uint scan = MapVirtualKeyEx(vk, 0 /* MAPVK_VK_TO_VSC */, layout);
        var chars = new char[8];
        // Bit 2 leaves the keyboard state alone, so a dead key cannot leak out of a probe.
        int count = ToUnicodeEx(vk, scan, state, chars, chars.Length, 1 << 2, layout);
        if (count <= 0) return string.Empty;
        return new string(chars, 0, Math.Min(count, chars.Length));
    }

    private static string Printable(string text)
    {
        foreach (char c in text)
        {
            if (char.IsControl(c)) return string.Empty;
        }
        return text;
    }

    [DllImport("user32.dll")]
    private static extern IntPtr GetKeyboardLayout(uint threadId);

    [DllImport("user32.dll")]
    private static extern bool GetKeyboardState(byte[] state);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int ToUnicodeEx(uint virtualKey, uint scanCode, byte[] state,
        [Out] char[] chars, int count, uint flags, IntPtr layout);

    [DllImport("user32.dll")]
    private static extern uint MapVirtualKeyEx(uint code, uint mapType, IntPtr layout);
}
