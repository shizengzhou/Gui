using System.Collections.Generic;
using Gui.Term;
using Xunit;

namespace Gui.LogicTests;

/// <summary>
/// Modifier chord calculation is platform-neutral: the UI supplies which physical keys are
/// down and the "key-remap" table decides the modifier bits.
/// </summary>
public class ModifierKeysTests
{
    [Fact]
    public void NoRemapsReadsTheGenericModifierStates()
    {
        var states = new ModifierKeyStates(
            Shift: true, Control: true, Alt: false, Super: true,
            LeftShift: false, RightShift: false,
            LeftControl: false, RightControl: false,
            LeftAlt: false, RightAlt: false,
            LeftSuper: false, RightSuper: false);

        int mods = ModifierKeys.Chord(new List<KeyRemap>(), states);

        Assert.Equal(GhosttyNative.MODS_SHIFT | GhosttyNative.MODS_CTRL | GhosttyNative.MODS_SUPER, mods);
    }

    [Fact]
    public void SidedRemapChangesOnlyItsPhysicalKey()
    {
        Assert.True(KeyRemapTable.TryParse("left_ctrl=right_alt", out KeyRemap remap, out _));
        var remaps = new List<KeyRemap> { remap };

        var leftCtrl = new ModifierKeyStates(
            Shift: false, Control: false, Alt: false, Super: false,
            LeftShift: false, RightShift: false,
            LeftControl: true, RightControl: false,
            LeftAlt: false, RightAlt: false,
            LeftSuper: false, RightSuper: false);
        Assert.Equal(GhosttyNative.MODS_ALT, ModifierKeys.Chord(remaps, leftCtrl));

        var rightCtrl = leftCtrl with { LeftControl = false, RightControl = true };
        Assert.Equal(GhosttyNative.MODS_CTRL, ModifierKeys.Chord(remaps, rightCtrl));
    }
}
