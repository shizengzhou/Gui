//! Pure Rust port of `Gui.Core/Keys/Keybinds.cs`.
//!
//! Parses Ghostty `keybind` values (the strings stored in `Config.Values["keybind"]`)
//! and answers chord resolution, sequence stepping, key-table scoping and UI label
//! queries. Depends only on std and `key_table` so `--no-default-features` stays pure.

use std::cmp::Ordering;
use std::collections::{HashMap, HashSet};

use super::key_table::{self, MODS_ALT, MODS_CTRL, MODS_SHIFT, MODS_SUPER};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[repr(i32)]
pub enum KeybindMatch {
    None = 0,
    Action = 1,
    Unbound = 2,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[repr(i32)]
pub enum KeybindStep {
    None = 0,
    Pending = 1,
    Action = 2,
    Miss = 3,
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct KeybindMatchInfo {
    pub table: Option<String>,
    pub performable: bool,
    pub all: bool,
    pub unconsumed: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResolveResult {
    pub kind: KeybindMatch,
    pub action: Option<String>,
    pub info: KeybindMatchInfo,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct StepResult {
    pub kind: KeybindStep,
    pub action: Option<String>,
    pub next: String,
    pub info: KeybindMatchInfo,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct PrefixFlags {
    pub global: bool,
    pub performable: bool,
    pub all: bool,
    pub physical: bool,
    pub unconsumed: bool,
}

impl PrefixFlags {
    pub fn to_bits(self) -> u32 {
        (self.global as u32)
            | ((self.performable as u32) << 1)
            | ((self.all as u32) << 2)
            | ((self.physical as u32) << 3)
            | ((self.unconsumed as u32) << 4)
    }
}

/// Built-in default chords in declaration order (`Keybinds.Defaults`).
pub static DEFAULTS: &[(&str, &[&str])] = &[
    ("new_tab", &["ctrl+shift+t"]),
    ("new_window", &["ctrl+shift+n"]),
    ("next_tab", &["ctrl+tab"]),
    ("previous_tab", &["ctrl+shift+tab"]),
    ("move_tab:-1", &["ctrl+shift+page_up"]),
    ("move_tab:1", &["ctrl+shift+page_down"]),
    ("last_tab", &["alt+9"]),
    ("goto_tab:1", &["alt+1"]),
    ("goto_tab:2", &["alt+2"]),
    ("goto_tab:3", &["alt+3"]),
    ("goto_tab:4", &["alt+4"]),
    ("goto_tab:5", &["alt+5"]),
    ("goto_tab:6", &["alt+6"]),
    ("goto_tab:7", &["alt+7"]),
    ("goto_tab:8", &["alt+8"]),
    ("toggle_sidebar", &["ctrl+shift+b"]),
    ("new_split:right", &["ctrl+shift+o"]),
    ("new_split:down", &["ctrl+shift+e"]),
    ("goto_split:previous", &["ctrl+super+bracket_left"]),
    ("goto_split:next", &["ctrl+super+bracket_right"]),
    ("goto_split:left", &["ctrl+alt+left"]),
    ("goto_split:right", &["ctrl+alt+right"]),
    ("goto_split:up", &["ctrl+alt+up"]),
    ("goto_split:down", &["ctrl+alt+down"]),
    ("toggle_split_zoom", &["ctrl+shift+enter"]),
    ("resize_split:left", &["super+ctrl+shift+left"]),
    ("resize_split:right", &["super+ctrl+shift+right"]),
    ("resize_split:up", &["super+ctrl+shift+up"]),
    ("resize_split:down", &["super+ctrl+shift+down"]),
    ("increase_font_size:1", &["ctrl+plus"]),
    ("decrease_font_size:1", &["ctrl+minus"]),
    ("reset_font_size", &["ctrl+0"]),
    ("scroll_to_top", &["shift+home"]),
    ("scroll_to_bottom", &["shift+end"]),
    ("scroll_page_up", &["shift+page_up"]),
    ("scroll_page_down", &["shift+page_down"]),
    ("adjust_selection:left", &["shift+left"]),
    ("adjust_selection:right", &["shift+right"]),
    ("adjust_selection:up", &["shift+up"]),
    ("adjust_selection:down", &["shift+down"]),
    ("select_all", &["ctrl+shift+a"]),
    ("jump_to_prompt:-1", &["ctrl+shift+up"]),
    ("jump_to_prompt:1", &["ctrl+shift+down"]),
    ("copy_to_clipboard", &["ctrl+insert", "ctrl+shift+c"]),
    ("paste_from_clipboard", &["ctrl+shift+v"]),
    ("paste_from_selection", &["shift+insert"]),
    ("start_search", &["ctrl+shift+f"]),
    ("toggle_command_palette", &["ctrl+shift+p"]),
    ("write_screen_file:copy", &["super+ctrl+shift+j"]),
    ("write_screen_file:paste", &["ctrl+shift+j"]),
    ("write_screen_file:open", &["ctrl+alt+shift+j"]),
    ("toggle_fullscreen", &["ctrl+enter"]),
    ("close_surface", &["ctrl+shift+w"]),
    ("close_window", &["alt+f4"]),
    ("quit", &["ctrl+shift+q"]),
    ("open_config", &["ctrl+comma"]),
    ("reload_config", &["ctrl+shift+comma"]),
];

const KEY_NAMES: &[&str] = &[
    "left",
    "right",
    "up",
    "down",
    "home",
    "end",
    "page_up",
    "page_down",
    "insert",
    "delete",
    "backspace",
    "enter",
    "tab",
    "escape",
    "space",
    "plus",
    "minus",
    "equal",
    "comma",
    "period",
    "slash",
    "backslash",
    "backquote",
    "bracket_left",
    "bracket_right",
    "semicolon",
    "apostrophe",
];

struct BindingSet {
    name: String,
    bindings: HashMap<String, String>,
    unbound: HashSet<String>,
    performable: HashSet<String>,
    all: HashSet<String>,
    physical: HashSet<String>,
    unconsumed: HashSet<String>,
    ordered: Vec<(String, String)>,
}

impl BindingSet {
    fn new(name: String) -> Self {
        Self {
            name,
            bindings: HashMap::new(),
            unbound: HashSet::new(),
            performable: HashSet::new(),
            all: HashSet::new(),
            physical: HashSet::new(),
            unconsumed: HashSet::new(),
            ordered: Vec::new(),
        }
    }

    fn is_prefix(&self, chord: &str) -> bool {
        self.bindings.keys().any(|key| {
            key.len() > chord.len()
                && key.as_bytes().get(chord.len()) == Some(&b'>')
                && key.starts_with(chord)
        })
    }

    fn remove(&mut self, chord: &str) {
        self.bindings.remove(chord);
        self.unbound.remove(chord);
        self.performable.remove(chord);
        self.all.remove(chord);
        self.physical.remove(chord);
        self.unconsumed.remove(chord);
        self.ordered.retain(|entry| entry.0 != chord);
    }

    fn remove_sequences_under(&mut self, chord: &str) {
        let prefix = format!("{chord}>");
        self.bindings.retain(|key, _| !key.starts_with(&prefix));
        self.unbound.retain(|key| !key.starts_with(&prefix));
        self.performable.retain(|key| !key.starts_with(&prefix));
        self.all.retain(|key| !key.starts_with(&prefix));
        self.physical.retain(|key| !key.starts_with(&prefix));
        self.unconsumed.retain(|key| !key.starts_with(&prefix));
        self.ordered.retain(|entry| !entry.0.starts_with(&prefix));
    }

    fn clear(&mut self) {
        self.bindings.clear();
        self.unbound.clear();
        self.performable.clear();
        self.all.clear();
        self.physical.clear();
        self.unconsumed.clear();
        self.ordered.clear();
    }
}

impl Default for BindingSet {
    fn default() -> Self {
        Self::new(String::new())
    }
}

#[derive(Default)]
pub struct Keybinds {
    root: BindingSet,
    tables: HashMap<String, BindingSet>,
    global: HashSet<String>,
    cleared: bool,
    has_codepoints: bool,
}

impl Keybinds {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn from_lines(lines: &[String]) -> Self {
        let mut binds = Self::new();
        for line in lines {
            binds.apply(line);
        }
        binds
    }

    pub fn cleared(&self) -> bool {
        self.cleared
    }

    pub fn has_codepoints(&self) -> bool {
        self.has_codepoints
    }

    pub fn has_table(&self, name: &str) -> bool {
        self.tables.contains_key(name)
    }

    pub fn has_all(&self) -> bool {
        !self.root.all.is_empty() || self.tables.values().any(|s| !s.all.is_empty())
    }

    pub fn has_performable(&self) -> bool {
        !self.root.performable.is_empty() || self.tables.values().any(|s| !s.performable.is_empty())
    }

    pub fn default_action_ids() -> Vec<&'static str> {
        DEFAULTS.iter().map(|e| e.0).collect()
    }

    fn reset_overrides(&mut self) {
        self.root.clear();
        self.tables.clear();
        self.global.clear();
        self.cleared = false;
        self.has_codepoints = false;
    }

    fn apply(&mut self, raw: &str) {
        let text = raw.trim();
        if text.is_empty() {
            self.reset_overrides();
            return;
        }
        if text.eq_ignore_ascii_case("clear") {
            self.reset_overrides();
            self.cleared = true;
            return;
        }

        let Some(equals) = text.find('=') else {
            if let Some(name) = text.strip_suffix('/') {
                self.declare_table(name.trim());
            }
            return;
        };

        let left = text[..equals].trim();
        let action = text[equals + 1..].trim();

        let mut table_name = "";
        let mut trigger_text = left;
        if let Some(slash) = left.find('/') {
            let name = left[..slash].trim();
            let trig = left[slash + 1..].trim();
            if !is_table_name(name) {
                return;
            }
            if trig.is_empty() {
                self.declare_table(name);
                return;
            }
            table_name = name;
            trigger_text = trig;
        }

        let (trigger, flags) = strip_prefixes(trigger_text);
        let Some((sequence, chords)) = normalize_sequence(&trigger, flags.physical) else {
            return;
        };

        if flags.global && chords > 1 {
            return;
        }
        if flags.global && !table_name.is_empty() {
            return;
        }

        if table_name.is_empty() {
            apply_binding(
                &mut self.root,
                &mut self.global,
                &mut self.has_codepoints,
                &sequence,
                action,
                &flags,
                chords,
            );
        } else {
            let Keybinds {
                tables,
                global,
                has_codepoints,
                ..
            } = self;
            let set = tables
                .entry(table_name.to_owned())
                .or_insert_with(|| BindingSet::new(table_name.to_owned()));
            apply_binding(
                set,
                global,
                has_codepoints,
                &sequence,
                action,
                &flags,
                chords,
            );
        }
    }

    fn declare_table(&mut self, name: &str) {
        if !is_table_name(name) {
            return;
        }
        self.table_entry(name).clear();
    }

    fn table_entry(&mut self, name: &str) -> &mut BindingSet {
        self.tables
            .entry(name.to_owned())
            .or_insert_with(|| BindingSet::new(name.to_owned()))
    }

    pub fn global_list(&self) -> Vec<(String, String)> {
        let mut out = Vec::new();
        if !self.cleared {
            for (action_id, triggers) in DEFAULTS {
                for trigger in *triggers {
                    if !trigger.to_ascii_lowercase().starts_with("global:") {
                        continue;
                    }
                    let Some(chord) = normalize_trigger(trigger, false) else {
                        continue;
                    };
                    if self.root.unbound.contains(&chord) || self.root.bindings.contains_key(&chord)
                    {
                        continue;
                    }
                    if self.root.is_prefix(&chord) {
                        continue;
                    }
                    out.push((chord, (*action_id).to_owned()));
                }
            }
        }
        for (chord, action) in &self.root.ordered {
            if self.global.contains(chord) {
                out.push((chord.clone(), action.clone()));
            }
        }
        out
    }

    pub fn resolve(
        &self,
        mods: i32,
        key: i32,
        codepoint: u32,
        tables: Option<&[String]>,
        can_perform: Option<&dyn Fn(&str) -> bool>,
    ) -> ResolveResult {
        let none = ResolveResult {
            kind: KeybindMatch::None,
            action: None,
            info: KeybindMatchInfo::default(),
        };
        for set in self.sets(tables) {
            for (chord_mods, name) in candidates(mods, key, codepoint) {
                let chord = chord_name(chord_mods, &name);
                if let Some(bound) = set.bindings.get(&chord) {
                    if let Some(can) = can_perform {
                        if set.performable.contains(&chord) && !can(bound) {
                            continue;
                        }
                    }
                    return ResolveResult {
                        kind: KeybindMatch::Action,
                        action: Some(bound.clone()),
                        info: match_info(set, &chord),
                    };
                }
                if set.unbound.contains(&chord) {
                    return ResolveResult {
                        kind: KeybindMatch::Unbound,
                        ..none.clone()
                    };
                }
            }
        }
        none
    }

    pub fn step(
        &self,
        pending: Option<&str>,
        mods: i32,
        key: i32,
        codepoint: u32,
        tables: Option<&[String]>,
        can_perform: Option<&dyn Fn(&str) -> bool>,
    ) -> StepResult {
        let miss_or_none = || {
            if pending.is_none() {
                KeybindStep::None
            } else {
                KeybindStep::Miss
            }
        };
        for set in self.sets(tables) {
            for (chord_mods, name) in candidates(mods, key, codepoint) {
                let chord = chord_name(chord_mods, &name);
                let sequence = match pending {
                    None => chord.clone(),
                    Some(p) => format!("{p}>{chord}"),
                };

                if set.is_prefix(&sequence) {
                    return StepResult {
                        kind: KeybindStep::Pending,
                        action: None,
                        next: sequence,
                        info: KeybindMatchInfo::default(),
                    };
                }

                if pending.is_none() {
                    if set.unbound.contains(&chord) {
                        return StepResult {
                            kind: KeybindStep::None,
                            action: None,
                            next: String::new(),
                            info: KeybindMatchInfo::default(),
                        };
                    }
                    continue;
                }

                if set.unbound.contains(&sequence) {
                    return StepResult {
                        kind: KeybindStep::Miss,
                        action: None,
                        next: String::new(),
                        info: KeybindMatchInfo::default(),
                    };
                }
                if let Some(bound) = set.bindings.get(&sequence) {
                    if let Some(can) = can_perform {
                        if set.performable.contains(&sequence) && !can(bound) {
                            return StepResult {
                                kind: KeybindStep::Miss,
                                action: None,
                                next: String::new(),
                                info: KeybindMatchInfo::default(),
                            };
                        }
                    }
                    return StepResult {
                        kind: KeybindStep::Action,
                        action: Some(bound.clone()),
                        next: String::new(),
                        info: match_info(set, &sequence),
                    };
                }
            }
        }

        StepResult {
            kind: miss_or_none(),
            action: None,
            next: String::new(),
            info: KeybindMatchInfo::default(),
        }
    }

    fn sets<'a>(&'a self, tables: Option<&'a [String]>) -> Vec<&'a BindingSet> {
        let mut out = Vec::new();
        if let Some(tables) = tables {
            for name in tables.iter().rev() {
                if let Some(set) = self.tables.get(name) {
                    out.push(set);
                }
            }
        }
        out.push(&self.root);
        out
    }

    pub fn effective(&self) -> Vec<(String, String)> {
        let mut out = self.root_effective();
        let mut names: Vec<&String> = self.tables.keys().collect();
        names.sort_by(|a, b| cmp_ordinal(a, b));
        for name in names {
            let set = &self.tables[name];
            for (chord, action) in &set.ordered {
                out.push((format!("{name}/{}", spell(set, chord)), action.clone()));
            }
        }
        out
    }

    fn root_effective(&self) -> Vec<(String, String)> {
        let mut out = Vec::new();
        if !self.cleared {
            for (action_id, triggers) in DEFAULTS {
                for trigger in *triggers {
                    let Some(chord) = normalize_trigger(trigger, false) else {
                        continue;
                    };
                    if self.root.unbound.contains(&chord) {
                        continue;
                    }
                    if self.root.bindings.contains_key(&chord) {
                        continue;
                    }
                    if self.root.is_prefix(&chord) {
                        continue;
                    }
                    out.push((chord, (*action_id).to_owned()));
                }
            }
        }

        for (chord, action) in &self.root.ordered {
            if !chord.contains('>') && self.root.is_prefix(chord) {
                continue;
            }
            out.push((spell(&self.root, chord), action.clone()));
        }
        out
    }

    pub fn label(&self, action_id: &str, fallback: &str) -> String {
        let defaults: &[&str] = DEFAULTS
            .iter()
            .find(|e| e.0 == action_id)
            .map(|e| e.1)
            .unwrap_or(&[]);

        for trigger in defaults {
            if self.is_default_active(trigger, action_id) {
                return pretty(trigger);
            }
        }

        for (chord, action) in &self.root.ordered {
            if action == action_id && !self.root.performable.contains(chord) {
                return pretty(chord);
            }
        }

        if !defaults.is_empty() {
            String::new()
        } else {
            fallback.to_owned()
        }
    }

    pub fn is_default_chord(chord: &str) -> bool {
        DEFAULTS.iter().any(|entry| {
            entry
                .1
                .iter()
                .any(|trigger| normalize_trigger(trigger, false).as_deref() == Some(chord))
        })
    }

    pub fn canonical_chords(&self, action_id: &str) -> Vec<String> {
        let mut chords: Vec<String> = Vec::new();
        let mut seen: HashSet<String> = HashSet::new();
        for (chord, action) in self.root_effective() {
            if action != action_id {
                continue;
            }
            let (canonical, _) = strip_prefixes(&chord);
            if seen.insert(canonical.clone()) {
                chords.push(canonical);
            }
        }
        chords
    }

    pub fn action_for_chord(&self, chord: &str) -> Option<String> {
        for (trigger, action) in self.effective() {
            if trigger.contains('/') || trigger.contains('>') {
                continue;
            }
            let (plain, _) = strip_prefixes(&trigger);
            if plain == chord {
                return Some(action);
            }
        }
        None
    }

    pub fn chords(&self, action_id: &str) -> Vec<String> {
        self.canonical_chords(action_id)
            .into_iter()
            .map(|c| pretty(&c))
            .collect()
    }

    fn is_default_active(&self, trigger: &str, action_id: &str) -> bool {
        if self.cleared {
            return false;
        }
        let Some(chord) = normalize_trigger(trigger, false) else {
            return false;
        };
        if self.root.unbound.contains(&chord) || self.root.is_prefix(&chord) {
            return false;
        }
        match self.root.bindings.get(&chord) {
            Some(bound) => bound == action_id,
            None => true,
        }
    }

    pub fn format(mods: i32, key: i32, codepoint: u32) -> Option<String> {
        let name = match key_table::key_name(key) {
            Some(n) => n,
            None => {
                if codepoint == 0 {
                    return None;
                }
                let folded = fold_codepoint(codepoint);
                if folded == 0 {
                    return None;
                }
                codepoint_name(folded)
            }
        };
        Some(chord_name(mods, &name))
    }

    pub fn display(chord: &str) -> String {
        pretty(chord)
    }
}

fn apply_binding(
    set: &mut BindingSet,
    global: &mut HashSet<String>,
    has_codepoints: &mut bool,
    sequence: &str,
    action: &str,
    flags: &PrefixFlags,
    chords: usize,
) {
    set.remove(sequence);
    global.remove(sequence);
    if chords == 1 {
        set.remove_sequences_under(sequence);
    }

    if sequence.contains("u+") {
        *has_codepoints = true;
    }

    if action.is_empty() || action == "unbind" {
        set.unbound.insert(sequence.to_owned());
        return;
    }

    set.bindings.insert(sequence.to_owned(), action.to_owned());
    set.ordered.push((sequence.to_owned(), action.to_owned()));
    if flags.performable {
        set.performable.insert(sequence.to_owned());
    }
    if flags.all {
        set.all.insert(sequence.to_owned());
    }
    if flags.physical {
        set.physical.insert(sequence.to_owned());
    }
    if flags.unconsumed && !flags.all {
        set.unconsumed.insert(sequence.to_owned());
    }
    if flags.global {
        global.insert(sequence.to_owned());
    }
}

fn match_info(set: &BindingSet, chord: &str) -> KeybindMatchInfo {
    KeybindMatchInfo {
        table: if set.name.is_empty() {
            None
        } else {
            Some(set.name.clone())
        },
        performable: set.performable.contains(chord),
        all: set.all.contains(chord),
        unconsumed: set.unconsumed.contains(chord),
    }
}

fn spell(set: &BindingSet, chord: &str) -> String {
    let all = set.all.contains(chord);
    let performable = set.performable.contains(chord);
    let physical = set.physical.contains(chord);
    let unconsumed = set.unconsumed.contains(chord);
    if !all && !performable && !physical && !unconsumed {
        return chord.to_owned();
    }
    let mut text = String::new();
    if all {
        text.push_str("all:");
    }
    if performable {
        text.push_str("performable:");
    }
    if physical {
        text.push_str("physical:");
    }
    if unconsumed {
        text.push_str("unconsumed:");
    }
    text.push_str(chord);
    text
}

fn is_table_name(name: &str) -> bool {
    !name.is_empty() && !name.chars().any(|c| matches!(c, '/' | '=' | '+' | '>'))
}

fn cmp_ordinal(a: &str, b: &str) -> Ordering {
    a.encode_utf16().cmp(b.encode_utf16())
}

/// Removes Ghostty behaviour prefixes from a trigger (`StripPrefixes`).
pub fn strip_prefixes(trigger: &str) -> (String, PrefixFlags) {
    let mut flags = PrefixFlags::default();
    let mut rest = trigger;
    while let Some(colon) = rest.find(':') {
        if colon == 0 {
            break;
        }
        let name = to_lower_invariant(rest[..colon].trim());
        match name.as_str() {
            "global" | "performable" | "all" | "unconsumed" | "physical" => {
                match name.as_str() {
                    "global" => flags.global = true,
                    "performable" => flags.performable = true,
                    "all" => flags.all = true,
                    "physical" => flags.physical = true,
                    "unconsumed" => flags.unconsumed = true,
                    _ => {}
                }
                rest = rest[colon + 1..].trim_start();
            }
            _ => break,
        }
    }
    flags.all |= flags.global;
    (rest.to_owned(), flags)
}

fn normalize_sequence(trigger: &str, physical: bool) -> Option<(String, usize)> {
    if trigger.contains('/') {
        return None;
    }
    let parts: Vec<&str> = trigger.split('>').collect();
    let mut names = Vec::with_capacity(parts.len());
    for part in &parts {
        names.push(normalize_trigger(part.trim(), physical)?);
    }
    Some((names.join(">"), names.len()))
}

pub fn normalize_trigger(trigger: &str, physical: bool) -> Option<String> {
    let (stripped, flags) = strip_prefixes(trigger.trim());
    let trigger = stripped.as_str();
    let physical = physical || flags.physical;
    if trigger.is_empty() || trigger.contains('/') || trigger.contains('>') {
        return None;
    }

    let (key_part, mod_part) = if trigger == "+" {
        ("+", "")
    } else if let Some(m) = trigger.strip_suffix("++") {
        ("+", m)
    } else if let Some(plus) = trigger.rfind('+') {
        (&trigger[plus + 1..], &trigger[..plus])
    } else {
        (trigger, "")
    };

    let key = normalize_key(key_part, physical)?;
    let mut mods = 0i32;
    for raw in mod_part.split('+').filter(|s| !s.is_empty()) {
        let name = to_lower_invariant(raw.trim());
        match name.as_str() {
            "ctrl" | "control" => mods |= MODS_CTRL,
            "shift" => mods |= MODS_SHIFT,
            "alt" | "opt" | "option" => mods |= MODS_ALT,
            "super" | "cmd" | "command" | "win" | "windows" => mods |= MODS_SUPER,
            "" => {}
            _ => return None,
        }
    }
    Some(chord_name(mods, &key))
}

pub fn normalize_key(name: &str, physical: bool) -> Option<String> {
    let raw = name.trim();
    let lowered = to_lower_invariant(raw);
    let name = lowered.as_str();
    let mapped = match name {
        "esc" => Some("escape"),
        "grave_accent" | "grave" => Some("backquote"),
        "return" => Some("enter"),
        "pgup" | "pageup" => Some("page_up"),
        "pgdn" | "pagedown" => Some("page_down"),
        "del" => Some("delete"),
        "ins" => Some("insert"),
        "arrow_left" | "arrowleft" => Some("left"),
        "arrow_right" | "arrowright" => Some("right"),
        "arrow_up" | "arrowup" => Some("up"),
        "arrow_down" | "arrowdown" => Some("down"),
        "+" => Some("plus"),
        "-" => Some("minus"),
        "=" => Some("equal"),
        "," => Some("comma"),
        "." => Some("period"),
        "/" => Some("slash"),
        "\\" => Some("backslash"),
        "`" => Some("backquote"),
        "[" => Some("bracket_left"),
        "]" => Some("bracket_right"),
        ";" => Some("semicolon"),
        "'" => Some("apostrophe"),
        _ => None,
    };
    if let Some(m) = mapped {
        return Some(m.to_owned());
    }
    if KEY_NAMES.contains(&name) {
        return Some(name.to_owned());
    }
    if name.len() == 1 {
        let b = name.as_bytes()[0];
        if b.is_ascii_lowercase() || b.is_ascii_digit() {
            return Some(name.to_owned());
        }
    }
    if name.len() >= 2 && name.starts_with('f') {
        if let Some(f) = try_parse_csharp_int(&name[1..]) {
            if (1..=24).contains(&f) {
                return Some(name.to_owned());
            }
        }
    }
    if name.starts_with("kp_") && name.len() == 4 {
        let b = name.as_bytes()[3];
        if b.is_ascii_digit() {
            return Some(name.to_owned());
        }
    }

    let mut chars = raw.chars();
    if let (Some(c), None) = (chars.next(), chars.next()) {
        if physical {
            return None;
        }
        let codepoint = fold_codepoint(c as u32);
        if codepoint > 0 {
            return Some(codepoint_name(codepoint));
        }
    }
    None
}

fn try_parse_csharp_int(s: &str) -> Option<i32> {
    // `int.TryParse` default NumberStyles.Integer: leading/trailing ASCII number whitespace,
    // optional leading sign, then decimal digits only.
    let t = s.trim_matches(|c| c == ' ' || matches!(c, '\t' | '\n' | '\u{b}' | '\u{c}' | '\r'));
    let (neg, digits) = if let Some(rest) = t.strip_prefix('+') {
        (false, rest)
    } else if let Some(rest) = t.strip_prefix('-') {
        (true, rest)
    } else {
        (false, t)
    };
    if digits.is_empty() || !digits.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    let mut value: i64 = 0;
    for b in digits.bytes() {
        value = value.checked_mul(10)?.checked_add((b - b'0') as i64)?;
        if value > 2_147_483_648 {
            return None;
        }
    }
    let signed = if neg { -value } else { value };
    if signed < i32::MIN as i64 || signed > i32::MAX as i64 {
        None
    } else {
        Some(signed as i32)
    }
}

fn codepoint_name(codepoint: u32) -> String {
    format!("u+{codepoint:04x}")
}

fn try_codepoint(key: &str) -> Option<u32> {
    let b = key.as_bytes();
    if b.len() < 4 || b[0] != b'u' || b[1] != b'+' {
        return None;
    }
    let mut value: i32 = 0;
    for &byte in &b[2..] {
        let digit: i32 = match byte {
            b'0'..=b'9' => (byte - b'0') as i32,
            b'a'..=b'f' => (byte - b'a') as i32 + 10,
            _ => return None,
        };
        value = value.wrapping_mul(16).wrapping_add(digit);
    }
    if value <= 0 || value > 0x10FFFF {
        return None;
    }
    Some(value as u32)
}

// Codepoints whose simple lowercase mapping was added after Unicode 15.1 (UnicodeData.txt
// field 14 in 15.1 maps them to themselves). Rust's built-in Unicode tables track newer
// Unicode releases while .NET ToLowerInvariant follows the OS ICU version, so pin the shared
// simple-lowercase oracle to Unicode 15.1 for cross-platform keybind triggers.
const POST_UNICODE15_LOWERCASE: &[(u32, u32)] = &[
    (0x1C89, 0x1C89),
    (0xA7CB, 0xA7CC),
    (0xA7CE, 0xA7CE),
    (0xA7D2, 0xA7D2),
    (0xA7D4, 0xA7D4),
    (0xA7DA, 0xA7DA),
    (0xA7DC, 0xA7DD),
    (0xA7E2, 0xA7E2),
    (0xAB6C, 0xAB6D),
    (0x10D50, 0x10D65),
    (0x16EA0, 0x16EB8),
    (0x1DF40, 0x1DF40),
    (0x1DF48, 0x1DF48),
    (0x1DF4A, 0x1DF4A),
    (0x1DF4D, 0x1DF4D),
    (0x1DF51, 0x1DF51),
    (0x1DF68, 0x1DF68),
    (0x1DF6A, 0x1DF6A),
    (0x1DF6C, 0x1DF6C),
    (0x1DF6E, 0x1DF6E),
    (0x1DF72, 0x1DF72),
    (0x1DF74, 0x1DF74),
    (0x1DF76, 0x1DF76),
    (0x1DF78, 0x1DF78),
    (0x1DF7A, 0x1DF7A),
    (0x1DF7C, 0x1DF7C),
    (0x1DF7E, 0x1DF7E),
];

fn simple_lower_char(c: char) -> char {
    if c == '\u{130}' {
        // Invariant lowercase of U+0130 in .NET stays U+0130 (verified in differential tests).
        return '\u{130}';
    }
    if POST_UNICODE15_LOWERCASE
        .iter()
        .any(|&(lo, hi)| (lo..=hi).contains(&(c as u32)))
    {
        return c;
    }
    c.to_lowercase().next().unwrap_or(c)
}

pub fn to_lower_invariant(s: &str) -> String {
    s.chars().map(simple_lower_char).collect()
}

pub fn fold_codepoint(codepoint: u32) -> u32 {
    if codepoint == 0 || codepoint > 0x10FFFF || (0xD800..=0xDFFF).contains(&codepoint) {
        return 0;
    }
    match char::from_u32(codepoint) {
        Some(c) => simple_lower_char(c) as u32,
        None => 0,
    }
}

fn split_chord(chord: &str) -> (&str, &str) {
    if let Some(idx) = chord.rfind("+u+") {
        if idx > 0 {
            return (&chord[..idx], &chord[idx + 1..]);
        }
    }
    if try_codepoint(chord).is_some() {
        return ("", chord);
    }
    match chord.rfind('+') {
        Some(plus) => (&chord[..plus], &chord[plus + 1..]),
        None => ("", chord),
    }
}

fn chord_name(mods: i32, key: &str) -> String {
    let mut text = String::new();
    if mods & MODS_CTRL != 0 {
        text.push_str("ctrl+");
    }
    if mods & MODS_SHIFT != 0 {
        text.push_str("shift+");
    }
    if mods & MODS_ALT != 0 {
        text.push_str("alt+");
    }
    if mods & MODS_SUPER != 0 {
        text.push_str("super+");
    }
    text.push_str(key);
    text
}

fn candidates(mods: i32, key: i32, codepoint: u32) -> Vec<(i32, String)> {
    let mut out = Vec::new();
    if let Some(name) = key_table::key_name(key) {
        out.push((mods, name.clone()));
        if name == "plus" || name == "equal" || name == "minus" {
            let relaxed = mods & !MODS_SHIFT;
            if relaxed != mods {
                out.push((relaxed, name.clone()));
            }
            let alternate = match name.as_str() {
                "plus" => "equal",
                "equal" => "plus",
                _ => name.as_str(),
            };
            if alternate != name {
                out.push((mods, alternate.to_owned()));
                if relaxed != mods {
                    out.push((relaxed, alternate.to_owned()));
                }
            }
        }
    }
    if codepoint != 0 {
        let folded = fold_codepoint(codepoint);
        if folded > 0 {
            out.push((mods, codepoint_name(folded)));
        }
    }
    out
}

fn pretty(trigger: &str) -> String {
    if !trigger.contains('>') {
        return pretty_chord(trigger);
    }
    let mut text = String::new();
    for part in trigger.split('>') {
        if !text.is_empty() {
            text.push(' ');
        }
        text.push_str(&pretty_chord(part));
    }
    text
}

fn pretty_chord(trigger: &str) -> String {
    let normalized = normalize_trigger(trigger, false).unwrap_or_else(|| trigger.to_owned());
    let (mods, key) = split_chord(&normalized);
    let mut text = String::new();
    for part in mods.split('+').filter(|s| !s.is_empty()) {
        match part {
            "ctrl" => text.push_str("Ctrl"),
            "shift" => text.push_str("Shift"),
            "alt" => text.push_str("Alt"),
            "super" => text.push_str("Win"),
            _ => text.push_str(part),
        }
        text.push('+');
    }
    text.push_str(&pretty_key(key));
    text
}

fn pretty_key(key: &str) -> String {
    if let Some(cp) = try_codepoint(key) {
        if let Some(c) = char::from_u32(cp) {
            return c.to_string();
        }
    }
    match key {
        "left" => "\u{2190}".to_owned(),
        "right" => "\u{2192}".to_owned(),
        "up" => "\u{2191}".to_owned(),
        "down" => "\u{2193}".to_owned(),
        "page_up" => "PageUp".to_owned(),
        "page_down" => "PageDown".to_owned(),
        "escape" => "Esc".to_owned(),
        "enter" => "Enter".to_owned(),
        "tab" => "Tab".to_owned(),
        "home" => "Home".to_owned(),
        "end" => "End".to_owned(),
        "insert" => "Insert".to_owned(),
        "delete" => "Delete".to_owned(),
        "backspace" => "Backspace".to_owned(),
        "space" => "Space".to_owned(),
        "plus" => "Plus".to_owned(),
        "minus" => "-".to_owned(),
        "equal" => "=".to_owned(),
        "comma" => ",".to_owned(),
        "period" => ".".to_owned(),
        "slash" => "/".to_owned(),
        "backslash" => "\\".to_owned(),
        "backquote" => "`".to_owned(),
        "bracket_left" => "[".to_owned(),
        "bracket_right" => "]".to_owned(),
        "semicolon" => ";".to_owned(),
        "apostrophe" => "'".to_owned(),
        _ => key.to_uppercase(),
    }
}
