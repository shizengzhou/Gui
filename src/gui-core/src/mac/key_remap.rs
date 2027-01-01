//! macOS `key-remap = from=to` parsing and one-way, non-transitive remapping
//! (`Gui.Core/Keys/MacKeyRemap.cs`).

use serde::{Deserialize, Serialize};

pub const MOD_SHIFT: i32 = 0;
pub const MOD_CTRL: i32 = 1;
pub const MOD_ALT: i32 = 2;
pub const MOD_SUPER: i32 = 3;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MacKeyRemapEntry {
    pub from: i32,
    pub from_right: bool,
    pub to: i32,
    pub to_right: bool,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MacKeyRemapParseResult {
    pub entries: Vec<MacKeyRemapEntry>,
    pub error: Option<String>,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct KeyModState {
    pub shift: bool,
    pub ctrl: bool,
    pub alt: bool,
    pub super_key: bool,
    pub caps_lock: bool,
    pub num_lock: bool,
    pub shift_right: bool,
    pub ctrl_right: bool,
    pub alt_right: bool,
    pub super_right: bool,
}

fn parse_slot(token: &str) -> Option<(i32, Option<bool>)> {
    let mut side = None;
    let mut mod_token = token;
    if let Some(underscore) = token.find('_') {
        let side_token = &token[..underscore];
        side = match side_token {
            "left" => Some(false),
            "right" => Some(true),
            _ => return None,
        };
        mod_token = &token[underscore + 1..];
    }
    let modifier = match mod_token {
        "shift" => MOD_SHIFT,
        "ctrl" | "control" => MOD_CTRL,
        "alt" | "opt" | "option" => MOD_ALT,
        "super" | "cmd" | "command" => MOD_SUPER,
        _ => return None,
    };
    Some((modifier, side))
}

fn put(entries: &mut Vec<MacKeyRemapEntry>, entry: MacKeyRemapEntry) {
    if let Some(index) = entries
        .iter()
        .position(|existing| existing.from == entry.from && existing.from_right == entry.from_right)
    {
        entries[index] = entry;
    } else {
        entries.push(entry);
    }
    // Right-sided sources must be attempted before generic/left ones.
    let mut sorted: Vec<MacKeyRemapEntry> =
        entries.iter().filter(|e| e.from_right).cloned().collect();
    sorted.extend(entries.iter().filter(|e| !e.from_right).cloned());
    *entries = sorted;
}

pub fn apply_config(
    existing: Option<&[MacKeyRemapEntry]>,
    raw_value: &str,
) -> MacKeyRemapParseResult {
    let mut entries: Vec<MacKeyRemapEntry> = existing.map(|list| list.to_vec()).unwrap_or_default();
    if raw_value.is_empty() {
        return MacKeyRemapParseResult {
            entries: Vec::new(),
            error: None,
        };
    }

    let Some(eq) = raw_value.find('=') else {
        return MacKeyRemapParseResult {
            entries,
            error: Some(format!(
                "invalid key-remap \"{raw_value}\": expected \"from=to\""
            )),
        };
    };
    let from_raw = &raw_value[..eq];
    let to_raw = &raw_value[eq + 1..];
    let Some(from) = parse_slot(from_raw) else {
        return MacKeyRemapParseResult {
            entries,
            error: Some(format!(
                "invalid key-remap \"{raw_value}\": unknown modifier \"{from_raw}\""
            )),
        };
    };
    let Some(to) = parse_slot(to_raw) else {
        return MacKeyRemapParseResult {
            entries,
            error: Some(format!(
                "invalid key-remap \"{raw_value}\": unknown modifier \"{to_raw}\""
            )),
        };
    };

    let to_right = to.1.unwrap_or(false);
    if let Some(from_right) = from.1 {
        put(
            &mut entries,
            MacKeyRemapEntry {
                from: from.0,
                from_right,
                to: to.0,
                to_right,
            },
        );
    } else {
        put(
            &mut entries,
            MacKeyRemapEntry {
                from: from.0,
                from_right: false,
                to: to.0,
                to_right,
            },
        );
        put(
            &mut entries,
            MacKeyRemapEntry {
                from: from.0,
                from_right: true,
                to: to.0,
                to_right,
            },
        );
    }

    MacKeyRemapParseResult {
        entries,
        error: None,
    }
}

fn get_modifier(state: &KeyModState, modifier: i32) -> bool {
    match modifier {
        MOD_SHIFT => state.shift,
        MOD_CTRL => state.ctrl,
        MOD_ALT => state.alt,
        MOD_SUPER => state.super_key,
        _ => false,
    }
}

fn set_modifier(state: &mut KeyModState, modifier: i32, value: bool) {
    match modifier {
        MOD_SHIFT => state.shift = value,
        MOD_CTRL => state.ctrl = value,
        MOD_ALT => state.alt = value,
        MOD_SUPER => state.super_key = value,
        _ => {}
    }
}

fn get_side(state: &KeyModState, modifier: i32) -> bool {
    match modifier {
        MOD_SHIFT => state.shift_right,
        MOD_CTRL => state.ctrl_right,
        MOD_ALT => state.alt_right,
        MOD_SUPER => state.super_right,
        _ => false,
    }
}

fn set_side(state: &mut KeyModState, modifier: i32, value: bool) {
    match modifier {
        MOD_SHIFT => state.shift_right = value,
        MOD_CTRL => state.ctrl_right = value,
        MOD_ALT => state.alt_right = value,
        MOD_SUPER => state.super_right = value,
        _ => {}
    }
}

/// Applies the first matching remap exactly once (remaps are not transitive).
pub fn apply(entries: &[MacKeyRemapEntry], state: KeyModState) -> KeyModState {
    for entry in entries {
        if !get_modifier(&state, entry.from) {
            continue;
        }
        let from_right = get_side(&state, entry.from);
        if entry.from_right != from_right {
            continue;
        }
        let mut result = state;
        set_modifier(&mut result, entry.from, false);
        set_side(&mut result, entry.from, false);
        set_modifier(&mut result, entry.to, true);
        set_side(&mut result, entry.to, entry.to_right);
        return result;
    }
    state
}
