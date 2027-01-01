using System.Collections.Generic;
using Gui.Term.Native;

namespace Gui.Term;

/// <summary>Which physical modifier keys are down right now, read by the UI adapter.</summary>
internal readonly record struct ModifierKeyStates(
    bool Shift, bool Control, bool Alt, bool Super,
    bool LeftShift, bool RightShift,
    bool LeftControl, bool RightControl,
    bool LeftAlt, bool RightAlt,
    bool LeftSuper, bool RightSuper);

/// <summary>
/// The physical modifier keys and the bits they produce. "key-remap" is applied here, once per
/// physical key, so the shortcut table, the key encoder and the mouse reports all agree on what
/// a key currently acts as.
/// </summary>
internal static class ModifierKeys
{
    /// <summary>Ctrl, Alt, Shift and Super as the configured remaps leave them.</summary>
    public static int Chord(IReadOnlyList<KeyRemap> remaps, in ModifierKeyStates keys)
    {
        // With no "key-remap" line this reads the generic key states, exactly as the app did
        // before remapping existed: a config that uses the option cannot change how an
        // untouched one behaves.
        if (remaps.Count == 0)
        {
            int plain = 0;
            if (keys.Shift) plain |= GuiCoreConstants.MODS_SHIFT;
            if (keys.Control) plain |= GuiCoreConstants.MODS_CTRL;
            if (keys.Alt) plain |= GuiCoreConstants.MODS_ALT;
            if (keys.Super) plain |= GuiCoreConstants.MODS_SUPER;
            return plain;
        }

        int mods = 0;
        Apply(remaps, ref mods, keys.LeftShift, KeyModifier.Shift, right: false);
        Apply(remaps, ref mods, keys.RightShift, KeyModifier.Shift, right: true);
        Apply(remaps, ref mods, keys.LeftControl, KeyModifier.Ctrl, right: false);
        Apply(remaps, ref mods, keys.RightControl, KeyModifier.Ctrl, right: true);
        Apply(remaps, ref mods, keys.LeftAlt, KeyModifier.Alt, right: false);
        Apply(remaps, ref mods, keys.RightAlt, KeyModifier.Alt, right: true);
        Apply(remaps, ref mods, keys.LeftSuper, KeyModifier.Super, right: false);
        Apply(remaps, ref mods, keys.RightSuper, KeyModifier.Super, right: true);
        return mods;
    }

    private static void Apply(IReadOnlyList<KeyRemap> remaps, ref int mods, bool down,
        KeyModifier kind, bool right)
    {
        if (!down) return;
        mods |= Bit(KeyRemapTable.Match(remaps, kind, right));
    }

    private static int Bit(KeyModifier modifier) => modifier switch
    {
        KeyModifier.Alt => GuiCoreConstants.MODS_ALT,
        KeyModifier.Shift => GuiCoreConstants.MODS_SHIFT,
        KeyModifier.Super => GuiCoreConstants.MODS_SUPER,
        _ => GuiCoreConstants.MODS_CTRL,
    };
}
