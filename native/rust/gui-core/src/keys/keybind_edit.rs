//! Pure Rust port of `Gui.Core/Keys/KeybindEdit.cs`.
//!
//! Rewrites raw `keybind` values when the settings page moves or clears one chord.

use std::collections::HashSet;

use super::keybinds::{to_lower_invariant, Keybinds};

pub fn set_binding(
    lines: &[String],
    action: &str,
    old_chord: Option<&str>,
    chord: Option<&str>,
) -> Vec<String> {
    let mut result = Vec::with_capacity(lines.len() + 2);
    let mut unbound: HashSet<String> = HashSet::new();
    let mut prefix = String::new();
    let mut replaced = false;

    for line in lines {
        if binds_chord(line, action, old_chord) {
            if !replaced {
                prefix = prefix_of(line);
            }
            replaced = true;
            continue;
        }

        if let Some(already) = unbound_chord(line) {
            if !unbound.insert(already) {
                continue;
            }
        }
        result.push(line.clone());
    }

    if let Some(old) = old_chord {
        if Some(old) != chord && !unbound.contains(old) && Keybinds::is_default_chord(old) {
            result.push(format!("{old}="));
        }
    }

    if let Some(ch) = chord {
        result.retain(|line| unbound_chord(line).as_deref() != Some(ch));
    }

    if let Some(ch) = chord {
        if !has_binding(&result, action, ch) {
            result.push(format!("{prefix}{ch}={action}"));
        }
    }

    result
}

pub fn steal_binding(
    lines: &[String],
    owner: &str,
    action: &str,
    old_chord: Option<&str>,
    chord: &str,
) -> Vec<String> {
    let result = set_binding(lines, owner, Some(chord), None);
    let unbind = format!("{chord}=");
    let filtered: Vec<String> = result
        .into_iter()
        .filter(|line| line.trim() != unbind)
        .collect();
    set_binding(&filtered, action, old_chord, Some(chord))
}

fn unbound_chord(line: &str) -> Option<String> {
    let text = line.trim();
    let equals = text.find('=')?;
    if !text[equals + 1..].trim().is_empty() {
        return None;
    }
    let trigger = text[..equals].trim();
    if trigger.is_empty() || trigger.contains('/') {
        return None;
    }
    Some(canonical(trigger))
}

fn binds_chord(line: &str, action: &str, chord: Option<&str>) -> bool {
    let Some(chord) = chord else { return false };
    let text = line.trim();
    let Some(equals) = text.find('=') else {
        return false;
    };
    if text[equals + 1..].trim() != action {
        return false;
    }
    let trigger = text[..equals].trim();
    if trigger.contains('/') {
        return false;
    }
    canonical(trigger) == chord
}

fn has_binding(lines: &[String], action: &str, chord: &str) -> bool {
    lines
        .iter()
        .any(|line| binds_chord(line, action, Some(chord)))
}

fn is_behaviour_prefix(name: &str) -> bool {
    matches!(
        name,
        "global" | "performable" | "all" | "unconsumed" | "physical"
    )
}

fn prefix_of(line: &str) -> String {
    let trimmed = line.trim();
    let Some(equals) = trimmed.find('=') else {
        return String::new();
    };
    let mut rest = trimmed[..equals].trim();
    let mut prefix = String::new();
    loop {
        let Some(colon) = rest.find(':') else { break };
        if colon == 0 {
            break;
        }
        let name = to_lower_invariant(rest[..colon].trim());
        if !is_behaviour_prefix(&name) {
            break;
        }
        prefix.push_str(&name);
        prefix.push(':');
        rest = rest[colon + 1..].trim_start();
    }
    prefix
}

fn canonical(trigger: &str) -> String {
    let mut rest = trigger;
    loop {
        let Some(colon) = rest.find(':') else {
            return rest.to_owned();
        };
        if colon == 0 {
            return rest.to_owned();
        }
        let name = to_lower_invariant(rest[..colon].trim());
        if !is_behaviour_prefix(&name) {
            return rest.to_owned();
        }
        rest = rest[colon + 1..].trim_start();
    }
}
