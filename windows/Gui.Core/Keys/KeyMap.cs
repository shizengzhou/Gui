namespace Gui.Term;

/// <summary>
/// Maps platform keys onto libghostty-vt's layout-independent physical key codes
/// (W3C UI Events "code" values, in the order declared by key/event.h).
/// </summary>
internal static class KeyMap
{
    internal const int Unidentified = (int)TerminalKey.Unidentified;

    internal const int Backquote = (int)TerminalKey.Backquote;
    internal const int Backslash = (int)TerminalKey.Backslash;
    internal const int BracketLeft = (int)TerminalKey.BracketLeft;
    internal const int BracketRight = (int)TerminalKey.BracketRight;
    internal const int Comma = (int)TerminalKey.Comma;
    internal const int Digit0 = (int)TerminalKey.Digit0;
    internal const int Equal = (int)TerminalKey.Equal;
    internal const int KeyA = (int)TerminalKey.A;
    internal const int KeyZ = (int)TerminalKey.Z;
    internal const int Minus = (int)TerminalKey.Minus;
    internal const int Period = (int)TerminalKey.Period;
    internal const int Quote = (int)TerminalKey.Quote;
    internal const int Semicolon = (int)TerminalKey.Semicolon;
    internal const int Slash = (int)TerminalKey.Slash;

    internal const int AltLeft = (int)TerminalKey.AltLeft;
    internal const int Backspace = (int)TerminalKey.Backspace;
    internal const int CapsLock = (int)TerminalKey.CapsLock;
    internal const int ControlLeft = (int)TerminalKey.ControlLeft;
    internal const int Enter = (int)TerminalKey.Enter;
    internal const int MetaLeft = (int)TerminalKey.MetaLeft;
    internal const int MetaRight = (int)TerminalKey.MetaRight;
    internal const int ShiftLeft = (int)TerminalKey.ShiftLeft;
    internal const int Space = (int)TerminalKey.Space;
    internal const int Tab = (int)TerminalKey.Tab;

    internal const int Delete = (int)TerminalKey.Delete;
    internal const int End = (int)TerminalKey.End;
    internal const int Home = (int)TerminalKey.Home;
    internal const int Insert = (int)TerminalKey.Insert;
    internal const int PageDown = (int)TerminalKey.PageDown;
    internal const int PageUp = (int)TerminalKey.PageUp;

    internal const int ArrowDown = (int)TerminalKey.ArrowDown;
    internal const int ArrowLeft = (int)TerminalKey.ArrowLeft;
    internal const int ArrowRight = (int)TerminalKey.ArrowRight;
    internal const int ArrowUp = (int)TerminalKey.ArrowUp;

    internal const int NumLock = (int)TerminalKey.NumLock;
    internal const int Numpad0 = (int)TerminalKey.Numpad0;
    internal const int Numpad9 = (int)TerminalKey.Numpad9;
    internal const int NumpadAdd = (int)TerminalKey.NumpadAdd;
    internal const int NumpadDecimal = (int)TerminalKey.NumpadDecimal;
    internal const int NumpadDivide = (int)TerminalKey.NumpadDivide;
    internal const int NumpadMultiply = (int)TerminalKey.NumpadMultiply;
    internal const int NumpadSubtract = (int)TerminalKey.NumpadSubtract;
    internal const int NumpadSeparator = (int)TerminalKey.NumpadSeparator;
    internal const int Escape = (int)TerminalKey.Escape;
    internal const int F1 = (int)TerminalKey.F1;

    internal const int PrintScreen = (int)TerminalKey.PrintScreen;
    internal const int ScrollLock = (int)TerminalKey.ScrollLock;
    internal const int Pause = (int)TerminalKey.Pause;

    /// <summary>The encoder's physical key code for a platform-neutral key.</summary>
    public static int FromTerminalKey(TerminalKey key) => (int)key;

    /// <summary>Printable keys are typed by the IME sink, not by the key encoder.</summary>
    public static bool IsTextKey(int key)
    {
        if (key >= KeyA && key <= KeyZ) return true;
        if (key >= Digit0 && key <= Digit0 + 9) return true;
        if (key >= Numpad0 && key <= Numpad9) return true;

        return key is Space or Minus or Period or Quote or Semicolon or Slash or Equal
            or Comma or Backquote or Backslash or BracketLeft or BracketRight;
    }

    /// <summary>True for the physical keys that are modifiers themselves.</summary>
    public static bool IsModifierKey(int key) =>
        key is ShiftLeft or ControlLeft or AltLeft or MetaLeft or MetaRight;
}
