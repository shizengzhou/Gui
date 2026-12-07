using System;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>Virtual key to libghostty-vt key code mapping.</summary>
public class KeyMapTests
{
    [Fact]
    public void LettersMapInOrder()
    {
        Assert.Equal(KeyMap.KeyA, KeyMap.FromVirtualKey(Windows.System.VirtualKey.A));
        Assert.Equal(KeyMap.KeyA + 25, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Z));
    }

    [Fact]
    public void DigitsMapInOrder()
    {
        Assert.Equal(KeyMap.Digit0, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Number0));
        Assert.Equal(KeyMap.Digit0 + 9, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Number9));
    }

    [Fact]
    public void NamedKeysMapToTheirOwnCodes()
    {
        Assert.Equal(KeyMap.Space, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Space));
        Assert.Equal(KeyMap.Enter, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Enter));
        Assert.Equal(KeyMap.Escape, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Escape));
        Assert.Equal(KeyMap.Backspace, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Back));
        Assert.Equal(KeyMap.ArrowLeft, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Left));
    }

    [Fact]
    public void OemPunctuationMapsToTheUsLayoutCodes()
    {
        Assert.Equal(KeyMap.Semicolon, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xBA));
        Assert.Equal(KeyMap.Equal, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xBB));
        Assert.Equal(KeyMap.Comma, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xBC));
        Assert.Equal(KeyMap.Minus, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xBD));
        Assert.Equal(KeyMap.Period, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xBE));
        Assert.Equal(KeyMap.Slash, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xBF));
    }

    [Fact]
    public void UnknownKeysAreUnidentified()
    {
        Assert.Equal(KeyMap.Unidentified, KeyMap.FromVirtualKey(Windows.System.VirtualKey.None));
    }

    [Fact]
    public void PrintableKeysAreTextKeys()
    {
        Assert.True(KeyMap.IsTextKey(KeyMap.KeyA));
        Assert.True(KeyMap.IsTextKey(KeyMap.KeyZ));
        Assert.True(KeyMap.IsTextKey(KeyMap.Digit0));
        Assert.True(KeyMap.IsTextKey(KeyMap.Comma));
        Assert.True(KeyMap.IsTextKey(KeyMap.Space));
    }

    [Fact]
    public void ControlKeysAreNotTextKeys()
    {
        Assert.False(KeyMap.IsTextKey(KeyMap.Enter));
        Assert.False(KeyMap.IsTextKey(KeyMap.Escape));
        Assert.False(KeyMap.IsTextKey(KeyMap.ArrowLeft));
        Assert.False(KeyMap.IsTextKey(KeyMap.F1));
    }

    // The literals below are libghostty-vt's own enum (include/ghostty/vt/key/event.h), the
    // wire values a program sees, not the constants this file happens to declare.
    [Fact]
    public void FunctionKeysFollowTheHeaderOrder()
    {
        Assert.Equal(121, KeyMap.FromVirtualKey(Windows.System.VirtualKey.F1));
        Assert.Equal(132, KeyMap.FromVirtualKey(Windows.System.VirtualKey.F12));
        Assert.Equal(144, KeyMap.FromVirtualKey(Windows.System.VirtualKey.F24));
    }

    [Fact]
    public void NumpadKeysFollowTheHeaderOrder()
    {
        Assert.Equal(80, KeyMap.FromVirtualKey(Windows.System.VirtualKey.NumberPad0));
        Assert.Equal(89, KeyMap.FromVirtualKey(Windows.System.VirtualKey.NumberPad9));
        Assert.Equal(90, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Add));
        Assert.Equal(95, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Decimal));
        Assert.Equal(96, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Divide));
        Assert.Equal(104, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Multiply));
        Assert.Equal(107, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Subtract));
        Assert.Equal(108, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Separator));
    }

    [Fact]
    public void EditingAndNavigationKeysUseTheirHeaderValues()
    {
        Assert.Equal(58, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Enter));
        Assert.Equal(53, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Back));
        Assert.Equal(68, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Delete));
        Assert.Equal(72, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Insert));
        Assert.Equal(71, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Home));
        Assert.Equal(69, KeyMap.FromVirtualKey(Windows.System.VirtualKey.End));
        Assert.Equal(74, KeyMap.FromVirtualKey(Windows.System.VirtualKey.PageUp));
        Assert.Equal(73, KeyMap.FromVirtualKey(Windows.System.VirtualKey.PageDown));
        Assert.Equal(78, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Up));
        Assert.Equal(75, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Down));
        Assert.Equal(76, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Left));
        Assert.Equal(77, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Right));
        Assert.Equal(64, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Tab));
        Assert.Equal(120, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Escape));
    }

    [Fact]
    public void LockAndSystemKeysUseTheirHeaderValues()
    {
        Assert.Equal(79, KeyMap.FromVirtualKey(Windows.System.VirtualKey.NumberKeyLock));
        Assert.Equal(54, KeyMap.FromVirtualKey(Windows.System.VirtualKey.CapitalLock));
        Assert.Equal(148, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Print));
        Assert.Equal(149, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Scroll));
        Assert.Equal(150, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Pause));
    }

    [Fact]
    public void ModifiersMapToTheLeftPhysicalSide()
    {
        // Windows exposes one virtual key per modifier; the kitty protocol names the side.
        Assert.Equal(61, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Shift));
        Assert.Equal(56, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Control));
        Assert.Equal(51, KeyMap.FromVirtualKey(Windows.System.VirtualKey.Menu));
        Assert.Equal(59, KeyMap.FromVirtualKey(Windows.System.VirtualKey.LeftWindows));
        Assert.Equal(60, KeyMap.FromVirtualKey(Windows.System.VirtualKey.RightWindows));
    }

    [Fact]
    public void TheRemainingOemKeysUseTheUsLayoutCodes()
    {
        Assert.Equal(1, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xC0));
        Assert.Equal(3, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xDB));
        Assert.Equal(2, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xDC));
        Assert.Equal(4, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xDD));
        Assert.Equal(48, KeyMap.FromVirtualKey((Windows.System.VirtualKey)0xDE));
    }

    [Fact]
    public void OnlyTheModifierCodesAreModifierKeys()
    {
        Assert.True(KeyMap.IsModifierKey(KeyMap.ShiftLeft));
        Assert.True(KeyMap.IsModifierKey(KeyMap.ControlLeft));
        Assert.True(KeyMap.IsModifierKey(KeyMap.AltLeft));
        Assert.True(KeyMap.IsModifierKey(KeyMap.MetaLeft));
        Assert.True(KeyMap.IsModifierKey(KeyMap.MetaRight));

        Assert.False(KeyMap.IsModifierKey(KeyMap.KeyA));
        Assert.False(KeyMap.IsModifierKey(KeyMap.Enter));
        Assert.False(KeyMap.IsModifierKey(KeyMap.Space));
    }

    [Fact]
    public void NumpadDigitsAndPunctuationAreTextKeys()
    {
        Assert.True(KeyMap.IsTextKey(KeyMap.Numpad0));
        Assert.True(KeyMap.IsTextKey(KeyMap.Numpad9));
        Assert.True(KeyMap.IsTextKey(KeyMap.Minus));
        Assert.True(KeyMap.IsTextKey(KeyMap.Period));
        Assert.True(KeyMap.IsTextKey(KeyMap.Backquote));
        Assert.True(KeyMap.IsTextKey(KeyMap.Backslash));
        Assert.True(KeyMap.IsTextKey(KeyMap.BracketLeft));
        Assert.True(KeyMap.IsTextKey(KeyMap.BracketRight));
        Assert.True(KeyMap.IsTextKey(KeyMap.Quote));
        Assert.True(KeyMap.IsTextKey(KeyMap.Semicolon));
        Assert.True(KeyMap.IsTextKey(KeyMap.Slash));
        Assert.True(KeyMap.IsTextKey(KeyMap.Equal));

        Assert.False(KeyMap.IsTextKey(KeyMap.Home));
        Assert.False(KeyMap.IsTextKey(KeyMap.NumpadAdd));
    }

    [Fact]
    public void APrintableKeyTypesItsLayoutCharacter()
    {
        // The layout decides the glyph; the contract is a single printable character.
        string text = KeyMap.Text(Windows.System.VirtualKey.A);
        Assert.False(string.IsNullOrEmpty(text));
        Assert.All(text, c => Assert.False(char.IsControl(c)));

        uint codepoint = KeyMap.UnshiftedCodepoint(Windows.System.VirtualKey.A);
        Assert.NotEqual(0u, codepoint);
        Assert.False(char.IsControl(char.ConvertFromUtf32((int)codepoint)[0]));
    }

    [Fact]
    public void KeysWithoutTextProduceNothing()
    {
        // A control character is not typing, and a modifier alone never types.
        Assert.Equal(string.Empty, KeyMap.Text(Windows.System.VirtualKey.Escape));
        Assert.Equal(string.Empty, KeyMap.Text(Windows.System.VirtualKey.Shift));
        Assert.Equal(0u, KeyMap.UnshiftedCodepoint(Windows.System.VirtualKey.Escape));
        Assert.Equal(0u, KeyMap.UnshiftedCodepoint(Windows.System.VirtualKey.F1));
    }
}
