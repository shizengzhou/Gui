//! Physical modifier key states and `key-remap` chord resolution
//! (`Gui.Core/Keys/ModifierKeys.cs`).

use crate::input::key_remap::{match_key, KeyModifier, KeyRemap};

/// libghostty modifier bits (`GHOSTTY_MODS_*` in `ghostty/vt/key/event.h`).
pub const MODS_SHIFT: u32 = 1 << 0;
pub const MODS_CTRL: u32 = 1 << 1;
pub const MODS_ALT: u32 = 1 << 2;
pub const MODS_SUPER: u32 = 1 << 3;

/// Which physical modifier keys are down right now, read by the UI adapter.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct ModifierKeyStates {
    pub shift: bool,
    pub control: bool,
    pub alt: bool,
    pub super_: bool,
    pub left_shift: bool,
    pub right_shift: bool,
    pub left_control: bool,
    pub right_control: bool,
    pub left_alt: bool,
    pub right_alt: bool,
    pub left_super: bool,
    pub right_super: bool,
}

/// Decodes the C ABI `physical_bits` bitmask:
/// bit0 Shift, 1 Control, 2 Alt, 3 Super, 4 LShift, 5 RShift, 6 LCtrl, 7 RCtrl,
/// 8 LAlt, 9 RAlt, 10 LSuper, 11 RSuper.
pub fn physical_bits_from_u32(bits: u32) -> ModifierKeyStates {
    ModifierKeyStates {
        shift: bits & (1 << 0) != 0,
        control: bits & (1 << 1) != 0,
        alt: bits & (1 << 2) != 0,
        super_: bits & (1 << 3) != 0,
        left_shift: bits & (1 << 4) != 0,
        right_shift: bits & (1 << 5) != 0,
        left_control: bits & (1 << 6) != 0,
        right_control: bits & (1 << 7) != 0,
        left_alt: bits & (1 << 8) != 0,
        right_alt: bits & (1 << 9) != 0,
        left_super: bits & (1 << 10) != 0,
        right_super: bits & (1 << 11) != 0,
    }
}

/// Ctrl, Alt, Shift and Super as the configured remaps leave them.
pub fn chord(remaps: &[KeyRemap], keys: &ModifierKeyStates) -> u32 {
    // With no "key-remap" line read the generic key states, matching pre-remap behavior.
    if remaps.is_empty() {
        let mut plain = 0u32;
        if keys.shift {
            plain |= MODS_SHIFT;
        }
        if keys.control {
            plain |= MODS_CTRL;
        }
        if keys.alt {
            plain |= MODS_ALT;
        }
        if keys.super_ {
            plain |= MODS_SUPER;
        }
        return plain;
    }

    let mut mods = 0u32;
    apply(
        remaps,
        &mut mods,
        keys.left_shift,
        KeyModifier::Shift,
        false,
    );
    apply(
        remaps,
        &mut mods,
        keys.right_shift,
        KeyModifier::Shift,
        true,
    );
    apply(
        remaps,
        &mut mods,
        keys.left_control,
        KeyModifier::Ctrl,
        false,
    );
    apply(
        remaps,
        &mut mods,
        keys.right_control,
        KeyModifier::Ctrl,
        true,
    );
    apply(remaps, &mut mods, keys.left_alt, KeyModifier::Alt, false);
    apply(remaps, &mut mods, keys.right_alt, KeyModifier::Alt, true);
    apply(
        remaps,
        &mut mods,
        keys.left_super,
        KeyModifier::Super,
        false,
    );
    apply(
        remaps,
        &mut mods,
        keys.right_super,
        KeyModifier::Super,
        true,
    );
    mods
}

fn apply(remaps: &[KeyRemap], mods: &mut u32, down: bool, kind: KeyModifier, right: bool) {
    if !down {
        return;
    }
    *mods |= bit(match_key(remaps, kind, right));
}

fn bit(modifier: KeyModifier) -> u32 {
    match modifier {
        KeyModifier::Alt => MODS_ALT,
        KeyModifier::Shift => MODS_SHIFT,
        KeyModifier::Super => MODS_SUPER,
        KeyModifier::Ctrl => MODS_CTRL,
    }
}
