//! macOS keybind line parser (`Gui.Core/Keys/MacKeybind.cs`).
//! Parses flags, trigger sequences, actions, chains, key tables and default bindings.
//! Matching and menu shortcuts remain in the Swift host layer.

use super::config_string;
use super::key_names::{self, TriggerKey};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MacKeybindTriggerKey {
    pub kind: String,
    pub value: u32,
}

impl MacKeybindTriggerKey {
    pub fn physical(key: i32) -> Self {
        Self {
            kind: "physical".to_string(),
            value: key as u32,
        }
    }
    pub fn unicode(codepoint: u32) -> Self {
        Self {
            kind: "unicode".to_string(),
            value: codepoint,
        }
    }
    pub fn catch_all() -> Self {
        Self {
            kind: "catchAll".to_string(),
            value: 0,
        }
    }
    pub fn from_trigger_key(key: &TriggerKey) -> Self {
        match key {
            TriggerKey::Physical(k) => Self::physical(*k),
            TriggerKey::Unicode(cp) => Self::unicode(*cp),
            TriggerKey::CatchAll => Self::catch_all(),
        }
    }
    pub fn same_as(&self, other: &Self) -> bool {
        self.kind == other.kind && self.value == other.value
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MacKeybindTrigger {
    pub mods: u8,
    pub key: MacKeybindTriggerKey,
}

impl MacKeybindTrigger {
    pub fn same_as(&self, other: &Self) -> bool {
        self.mods == other.mods && self.key.same_as(&other.key)
    }
    pub fn sequence_equals(first: &[Self], second: &[Self]) -> bool {
        first.len() == second.len() && first.iter().zip(second).all(|(a, b)| a.same_as(b))
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MacKeybindAction {
    pub kind: String,
    pub name: String,
    pub parameter: Option<String>,
    pub text_base64: Option<String>,
}

impl MacKeybindAction {
    fn named(name: impl Into<String>, parameter: Option<String>) -> Self {
        Self {
            kind: "named".to_string(),
            name: name.into(),
            parameter,
            text_base64: None,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MacKeybindFlags {
    pub consumed: bool,
    pub all: bool,
    pub global: bool,
    pub performable: bool,
}

impl Default for MacKeybindFlags {
    fn default() -> Self {
        Self {
            consumed: true,
            all: false,
            global: false,
            performable: false,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MacKeybindLeaf {
    pub triggers: Vec<MacKeybindTrigger>,
    pub actions: Vec<MacKeybindAction>,
    pub flags: MacKeybindFlags,
    pub order: u64,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct MacKeybindIssue {
    pub severity: String,
    pub message: String,
}

impl MacKeybindIssue {
    fn error(message: impl Into<String>) -> Self {
        Self {
            severity: "error".to_string(),
            message: message.into(),
        }
    }
    fn warning(message: impl Into<String>) -> Self {
        Self {
            severity: "warning".to_string(),
            message: message.into(),
        }
    }
}

#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MacKeybindState {
    pub leaves: Vec<MacKeybindLeaf>,
    pub next_order: u64,
    pub chain_target: Option<Vec<MacKeybindTrigger>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MacKeybindResult {
    pub state: MacKeybindState,
    pub issues: Vec<MacKeybindIssue>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MacKeybindTriggersResult {
    pub triggers: Option<Vec<MacKeybindTrigger>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MacKeybindTriggerResult {
    pub trigger: Option<MacKeybindTrigger>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MacKeybindKeyResult {
    pub key: Option<MacKeybindTriggerKey>,
}

fn default_specs() -> Vec<String> {
    let mut specs: Vec<String> = vec![
        "super+n=new_window",
        "super+t=new_tab",
        "super+shift+w=close_tab:this",
        "super+w=close_surface",
        "super+d=new_split:right",
        "super+shift+d=new_split:down",
        "super+[=goto_split:previous",
        "super+]=goto_split:next",
        "super+shift+enter=toggle_split_zoom",
        "super+ctrl+==equalize_splits",
        "super+==increase_font_size:1",
        "super+plus=increase_font_size:1",
        "super+-=decrease_font_size:1",
        "super+0=reset_font_size",
        "super+c=copy_to_clipboard",
        "super+v=paste_from_clipboard",
        "super+a=select_all",
        "super+k=clear_screen",
        "super+f=start_search",
        "super+,=open_config",
        "super+shift+,=reload_config",
        "super+shift+p=toggle_command_palette",
        "super+shift+space=toggle_quick_terminal",
        "super+q=quit",
    ]
    .into_iter()
    .map(str::to_string)
    .collect();
    for slot in 1..=8 {
        specs.push(format!("super+digit_{slot}=goto_tab:{slot}"));
        specs.push(format!("super+{slot}=goto_tab:{slot}"));
    }
    specs.extend(
        [
            "super+g=navigate_search:next",
            "super+shift+g=navigate_search:previous",
            "super+e=search_selection",
            "performable:super+shift+f=end_search",
            "performable:escape=end_search",
            "performable:super+j=scroll_to_selection",
            "shift+home=scroll_to_top",
            "shift+end=scroll_to_bottom",
            "shift+page_up=scroll_page_up",
            "shift+page_down=scroll_page_down",
            "super+home=scroll_to_top",
            "super+end=scroll_to_bottom",
            "super+page_up=scroll_page_up",
            "super+page_down=scroll_page_down",
            "super+shift+arrow_up=jump_to_prompt:-1",
            "super+shift+arrow_down=jump_to_prompt:1",
            "super+alt+arrow_up=goto_split:up",
            "super+alt+arrow_down=goto_split:down",
            "super+alt+arrow_left=goto_split:left",
            "super+alt+arrow_right=goto_split:right",
            "super+ctrl+arrow_up=resize_split:up,10",
            "super+ctrl+arrow_down=resize_split:down,10",
            "super+ctrl+arrow_left=resize_split:left,10",
            "super+ctrl+arrow_right=resize_split:right,10",
            "super+ctrl+f=toggle_fullscreen",
        ]
        .into_iter()
        .map(str::to_string),
    );
    specs
}

pub fn create_defaults() -> MacKeybindState {
    let mut state = MacKeybindState::default();
    for spec in default_specs() {
        state = apply(Some(&state), &spec).state;
    }
    state
}

// ---------------- triggers ----------------

pub fn parse_triggers(input: &str, separator: &str) -> Option<Vec<MacKeybindTrigger>> {
    if input.is_empty() {
        return None;
    }
    let mut parts: Vec<String> = Vec::new();
    if separator.len() == 1 {
        let sep = separator.chars().next()?;
        let mut current = String::new();
        for ch in input.chars() {
            if ch == sep {
                parts.push(std::mem::take(&mut current));
            } else {
                current.push(ch);
            }
        }
        parts.push(current);
    } else {
        parts.push(input.to_string());
    }
    let mut triggers = Vec::with_capacity(parts.len());
    for part in parts {
        triggers.push(parse_trigger(&part)?);
    }
    if triggers.is_empty() {
        None
    } else {
        Some(triggers)
    }
}

pub fn parse_trigger(input: &str) -> Option<MacKeybindTrigger> {
    if input.is_empty() {
        return None;
    }
    let mut mods = 0u8;
    let mut key: Option<TriggerKey> = None;
    let mut rem = input;
    while !rem.is_empty() {
        let (part, rest) = match rem.find('+') {
            Some(index) => (&rem[..index], &rem[index + 1..]),
            None => (rem, ""),
        };
        rem = rest;
        if let Some(modifier) = parse_modifier(part) {
            if mods & modifier != 0 {
                return None;
            }
            mods |= modifier;
            continue;
        }
        if key.is_some() {
            return None;
        }
        key = key_names::parse_key(part);
        if key.is_none() {
            return None;
        }
    }
    let key = key?;
    Some(MacKeybindTrigger {
        mods,
        key: MacKeybindTriggerKey::from_trigger_key(&key),
    })
}

fn parse_modifier(token: &str) -> Option<u8> {
    match token {
        "shift" => Some(key_names::MOD_SHIFT as u8),
        "ctrl" | "control" => Some(key_names::MOD_CTRL as u8),
        "alt" | "opt" | "option" => Some(key_names::MOD_ALT as u8),
        "super" | "cmd" | "command" => Some(key_names::MOD_SUPER as u8),
        _ => None,
    }
}

// ---------------- state operations ----------------

fn is_prefix(prefix: &[MacKeybindTrigger], sequence: &[MacKeybindTrigger]) -> bool {
    if prefix.len() > sequence.len() {
        return false;
    }
    prefix.iter().zip(sequence).all(|(a, b)| a.same_as(b))
}

fn leaf_at<'a>(
    state: &'a MacKeybindState,
    triggers: &[MacKeybindTrigger],
) -> Option<&'a MacKeybindLeaf> {
    state
        .leaves
        .iter()
        .find(|leaf| MacKeybindTrigger::sequence_equals(&leaf.triggers, triggers))
}

fn leaf_at_mut<'a>(
    state: &'a mut MacKeybindState,
    triggers: &[MacKeybindTrigger],
) -> Option<&'a mut MacKeybindLeaf> {
    state
        .leaves
        .iter_mut()
        .find(|leaf| MacKeybindTrigger::sequence_equals(&leaf.triggers, triggers))
}

fn remove_leaves(state: &mut MacKeybindState, triggers: &[MacKeybindTrigger]) {
    state
        .leaves
        .retain(|leaf| !is_prefix(triggers, &leaf.triggers));
}

fn insert_leaf(
    state: &mut MacKeybindState,
    triggers: Vec<MacKeybindTrigger>,
    leaf: MacKeybindLeaf,
) {
    state.leaves.retain(|existing| {
        !is_prefix(&existing.triggers, &triggers) && !is_prefix(&triggers, &existing.triggers)
    });
    state.leaves.push(leaf);
}

fn physical_key_for_folded_codepoint(codepoint: u32) -> Option<i32> {
    let ch = char::from_u32(codepoint)?;
    let text = ch.to_string();
    key_names::US_LAYOUT_CHARACTERS
        .iter()
        .find(|(_, value)| *value == text)
        .map(|(key, _)| *key)
}

fn remove_with_physical_counterpart(state: &mut MacKeybindState, triggers: &[MacKeybindTrigger]) {
    remove_leaves(state, triggers);
    let Some(last) = triggers.last() else { return };
    let alternate_key = match last.key.kind.as_str() {
        "unicode" => {
            physical_key_for_folded_codepoint(last.key.value).map(MacKeybindTriggerKey::physical)
        }
        "physical" => key_names::us_layout_character(last.key.value as i32)
            .and_then(|text| text.chars().next())
            .map(|ch| MacKeybindTriggerKey::unicode(key_names::fold(ch as u32))),
        _ => None,
    };
    if let Some(alternate_key) = alternate_key {
        let mut alternate: Vec<MacKeybindTrigger> = triggers[..triggers.len() - 1].to_vec();
        alternate.push(MacKeybindTrigger {
            mods: last.mods,
            key: alternate_key,
        });
        remove_leaves(state, &alternate);
    }
}

// ---------------- apply config lines ----------------

pub fn apply(base_state: Option<&MacKeybindState>, raw_value: &str) -> MacKeybindResult {
    let mut state = base_state.cloned().unwrap_or_default();
    let mut issues: Vec<MacKeybindIssue> = Vec::new();

    let mut value = raw_value.trim().to_string();
    if value.len() >= 2 && value.starts_with('"') && value.ends_with('"') {
        value = value[1..value.len() - 1].to_string();
    }
    if value.is_empty() {
        return MacKeybindResult {
            state: create_defaults(),
            issues,
        };
    }
    if value == "clear" {
        state.leaves.clear();
        state.chain_target = None;
        return MacKeybindResult { state, issues };
    }

    let first_eq = value.find('=');
    let before_eq = match first_eq {
        Some(index) => &value[..index],
        None => value.as_str(),
    };
    if let Some(slash) = before_eq.find('/') {
        let table_name = &before_eq[..slash];
        if !table_name.is_empty() && !table_name.contains('+') && !table_name.contains('>') {
            issues.push(MacKeybindIssue::warning(format!(
                "unsupported keybind key table \"{table_name}\": key tables are not implemented by Gui"
            )));
            return MacKeybindResult { state, issues };
        }
    }

    if value.starts_with("chain=") {
        return apply_chain(state, &value);
    }

    let (flags_ok, flags, consumed, flag_issue) = parse_flags(&value);
    if !flags_ok {
        state.chain_target = None;
        issues.push(flag_issue.unwrap());
        return MacKeybindResult { state, issues };
    }

    let input = &value[consumed..];
    if input.starts_with("chain=") {
        issues.push(MacKeybindIssue::error(format!(
            "invalid keybind \"{value}\": chain cannot be combined with prefixes"
        )));
        return MacKeybindResult { state, issues };
    }

    let input_bytes = input.as_bytes();
    let mut eq_index: Option<usize> = None;
    let mut index = 0usize;
    while index < input_bytes.len() {
        if input_bytes[index] == b'=' {
            let next = input_bytes.get(index + 1).copied();
            if next == Some(b'+') || next == Some(b'=') {
                index += 1;
                continue;
            }
            eq_index = Some(index);
            break;
        }
        index += 1;
    }
    let Some(eq_index) = eq_index else {
        issues.push(MacKeybindIssue::error(format!(
            "invalid keybind \"{value}\": expected \"trigger=action\""
        )));
        return MacKeybindResult { state, issues };
    };

    let trigger_part = &input[..eq_index];
    let action_part = &input[eq_index + 1..];
    if trigger_part.is_empty() {
        issues.push(MacKeybindIssue::error(format!(
            "invalid keybind \"{value}\": missing trigger before \"=\""
        )));
        return MacKeybindResult { state, issues };
    }
    let Some(triggers) = parse_triggers(trigger_part, ">") else {
        issues.push(MacKeybindIssue::error(format!(
            "invalid keybind \"{value}\": invalid trigger \"{trigger_part}\""
        )));
        return MacKeybindResult { state, issues };
    };
    if (flags.global || flags.all) && triggers.len() > 1 {
        issues.push(MacKeybindIssue::error(format!(
            "invalid keybind \"{value}\": global:/all: bindings cannot be key sequences"
        )));
        return MacKeybindResult { state, issues };
    }

    let (action, action_issue) = parse_action(action_part);
    let Some(action) = action else {
        state.chain_target = None;
        issues.push(action_issue.unwrap());
        return MacKeybindResult { state, issues };
    };

    if action.kind == "unbind" {
        remove_with_physical_counterpart(&mut state, &triggers);
        state.chain_target = None;
        return MacKeybindResult { state, issues };
    }

    if flags.global {
        state.chain_target = None;
        issues.push(MacKeybindIssue::warning(format!(
            "unsupported keybind \"{value}\": global: bindings require global event monitoring, which is not implemented by Gui"
        )));
        return MacKeybindResult { state, issues };
    }
    if action.kind == "named"
        && recognized_but_unsupported()
            .iter()
            .any(|name| *name == action.name.as_str())
    {
        state.chain_target = None;
        issues.push(MacKeybindIssue::warning(format!(
            "unsupported keybind action \"{}\": not implemented by Gui",
            action.name
        )));
        return MacKeybindResult { state, issues };
    }

    let order = state.next_order;
    state.next_order = state.next_order.wrapping_add(1);
    let leaf = MacKeybindLeaf {
        triggers: triggers.clone(),
        actions: vec![action],
        flags,
        order,
    };
    insert_leaf(&mut state, triggers.clone(), leaf);
    state.chain_target = Some(triggers);
    MacKeybindResult { state, issues }
}

fn apply_chain(mut state: MacKeybindState, value: &str) -> MacKeybindResult {
    let mut issues = Vec::new();
    let Some(eq) = value.find('=') else {
        state.chain_target = None;
        issues.push(MacKeybindIssue::error(format!(
            "invalid keybind \"{value}\": expected \"chain=action\""
        )));
        return MacKeybindResult { state, issues };
    };
    let action_part = &value[eq + 1..];
    let (action, action_issue) = parse_action(action_part);
    let Some(action) = action else {
        state.chain_target = None;
        issues.push(action_issue.unwrap());
        return MacKeybindResult { state, issues };
    };
    if action.kind == "unbind" {
        state.chain_target = None;
        issues.push(MacKeybindIssue::error(format!(
            "invalid keybind \"{value}\": unbind cannot be chained"
        )));
        return MacKeybindResult { state, issues };
    }
    if action.kind == "named"
        && recognized_but_unsupported()
            .iter()
            .any(|name| *name == action.name.as_str())
    {
        state.chain_target = None;
        issues.push(MacKeybindIssue::warning(format!(
            "unsupported keybind action \"{}\": not implemented by Gui",
            action.name
        )));
        return MacKeybindResult { state, issues };
    }

    let Some(target) = state.chain_target.clone() else {
        state.chain_target = None;
        issues.push(MacKeybindIssue::error(format!(
            "invalid keybind \"{value}\": chain has no preceding keybind"
        )));
        return MacKeybindResult { state, issues };
    };
    if leaf_at(&state, &target).is_none() {
        state.chain_target = None;
        issues.push(MacKeybindIssue::error(format!(
            "invalid keybind \"{value}\": chain has no preceding keybind"
        )));
        return MacKeybindResult { state, issues };
    }
    let order = state.next_order;
    state.next_order = state.next_order.wrapping_add(1);
    if let Some(leaf) = leaf_at_mut(&mut state, &target) {
        leaf.actions.push(action);
        leaf.order = order;
    }
    state.chain_target = Some(target);
    MacKeybindResult { state, issues }
}

fn parse_flags(raw: &str) -> (bool, MacKeybindFlags, usize, Option<MacKeybindIssue>) {
    let mut flags = MacKeybindFlags::default();
    let mut consumed = 0usize;
    let mut rest_index = 0usize;
    loop {
        let Some(colon_rel) = raw[rest_index..].find(':') else {
            break;
        };
        let colon = rest_index + colon_rel;
        let prefix = &raw[rest_index..colon];
        match prefix {
            "all" => {
                if flags.all {
                    return (
                        false,
                        flags,
                        consumed,
                        Some(MacKeybindIssue::error(format!(
                            "invalid keybind \"{raw}\": duplicate all: prefix"
                        ))),
                    );
                }
                flags.all = true;
            }
            "global" => {
                if flags.global {
                    return (
                        false,
                        flags,
                        consumed,
                        Some(MacKeybindIssue::error(format!(
                            "invalid keybind \"{raw}\": duplicate global: prefix"
                        ))),
                    );
                }
                flags.global = true;
            }
            "unconsumed" => {
                if !flags.consumed {
                    return (
                        false,
                        flags,
                        consumed,
                        Some(MacKeybindIssue::error(format!(
                            "invalid keybind \"{raw}\": duplicate unconsumed: prefix"
                        ))),
                    );
                }
                flags.consumed = false;
            }
            "performable" => {
                if flags.performable {
                    return (
                        false,
                        flags,
                        consumed,
                        Some(MacKeybindIssue::error(format!(
                            "invalid keybind \"{raw}\": duplicate performable: prefix"
                        ))),
                    );
                }
                flags.performable = true;
            }
            _ => return (true, flags, consumed, None),
        }
        consumed += (colon - rest_index) + 1;
        rest_index = colon + 1;
    }
    (true, flags, consumed, None)
}

fn recognized_but_unsupported() -> &'static [&'static str] {
    &[
        "undo",
        "redo",
        "inspector",
        "show_gtk_inspector",
        "show_on_screen_keyboard",
        "set_window_theme",
        "toggle_window_decorations",
        "toggle_secure_input",
        "toggle_background_opacity",
        "check_for_updates",
        "crash",
        "toggle_tab_overview",
        "activate_key_table",
        "activate_key_table_once",
        "deactivate_key_table",
        "deactivate_all_key_tables",
    ]
}

fn supported_void_actions() -> &'static [&'static str] {
    &[
        "reset",
        "paste_from_clipboard",
        "paste_from_selection",
        "copy_url_to_clipboard",
        "copy_title_to_clipboard",
        "reset_font_size",
        "search_selection",
        "start_search",
        "end_search",
        "clear_screen",
        "select_all",
        "scroll_to_top",
        "scroll_to_bottom",
        "scroll_to_selection",
        "scroll_page_up",
        "scroll_page_down",
        "new_window",
        "new_tab",
        "previous_tab",
        "next_tab",
        "last_tab",
        "move_tab_to_new_window",
        "prompt_surface_title",
        "prompt_tab_title",
        "prompt_window_title",
        "toggle_split_zoom",
        "toggle_readonly",
        "equalize_splits",
        "reset_window_size",
        "reload_config",
        "close_surface",
        "close_window",
        "close_all_windows",
        "toggle_maximize",
        "toggle_fullscreen",
        "toggle_window_float_on_top",
        "toggle_mouse_reporting",
        "toggle_command_palette",
        "toggle_quick_terminal",
        "toggle_visibility",
        "end_key_sequence",
        "quit",
        "toggle_sidebar",
        "change_theme",
        "toggle_compact",
        "toggle_pane_header",
        "open_config_file",
    ]
}

struct VoidDefaultable {
    invalid: &'static str,
    canonical: &'static str,
    allowed: &'static [&'static str],
}

fn void_defaultable(name: &str) -> Option<VoidDefaultable> {
    match name {
        "copy_to_clipboard" => Some(VoidDefaultable {
            invalid: "expected plain, vt, html, or mixed",
            canonical: "copy_to_clipboard",
            allowed: &["plain", "vt", "html", "mixed"],
        }),
        "open_config" => Some(VoidDefaultable {
            invalid: "expected os_open or new_window",
            canonical: "open_config",
            allowed: &["os_open", "new_window"],
        }),
        "close_tab" => Some(VoidDefaultable {
            invalid: "expected this, other, or right",
            canonical: "close_tab:this",
            allowed: &["this", "other", "right"],
        }),
        "new_split" => Some(VoidDefaultable {
            invalid: "expected right, down, left, up, or auto",
            canonical: "new_split:auto",
            allowed: &["right", "down", "left", "up", "auto"],
        }),
        _ => None,
    }
}

fn enum_values(name: &str) -> Option<&'static [&'static str]> {
    match name {
        "navigate_search" => Some(&["previous", "next"]),
        "goto_split" => Some(&[
            "previous", "next", "up", "left", "down", "right", "top", "bottom",
        ]),
        "goto_window" => Some(&["previous", "next"]),
        "adjust_selection" => Some(&[
            "left",
            "right",
            "up",
            "down",
            "page_up",
            "page_down",
            "home",
            "end",
            "beginning_of_line",
            "end_of_line",
        ]),
        _ => None,
    }
}

fn int_spec(name: &str) -> Option<(i64, i64, bool)> {
    match name {
        "jump_to_prompt" | "scroll_page_lines" => Some((-32768, 32767, true)),
        "move_tab" => Some((i64::MIN, i64::MAX, true)),
        "scroll_to_row" | "goto_tab" => Some((0, i64::MAX, false)),
        _ => None,
    }
}

fn write_canonical(name: &str, parameter: Option<&str>) -> String {
    let Some(parameter) = parameter else {
        return name.to_string();
    };
    let parts: Vec<&str> = parameter.split(',').collect();
    let mode = parts.first().copied().unwrap_or(parameter);
    let format = parts.get(1).copied().unwrap_or("plain");
    if format == "plain" {
        format!("{name}:{mode}")
    } else {
        format!("{name}:{mode},{format}")
    }
}

fn normalize_double(value: f64) -> String {
    if value == value.round() && value.abs() < 1e15 {
        (value as i64).to_string()
    } else {
        format!("{value}")
    }
}

fn parse_action(input: &str) -> (Option<MacKeybindAction>, Option<MacKeybindIssue>) {
    let colon = input.find(':');
    let name = match colon {
        Some(index) => &input[..index],
        None => input,
    };
    let has_param = colon.is_some();
    let raw_param = colon.map(|index| &input[index + 1..]);

    if name.is_empty() {
        return fail(MacKeybindIssue::error(format!(
            "invalid keybind action \"{input}\": missing action name"
        )));
    }

    match name {
        "ignore" => {
            if has_param {
                return fail(MacKeybindIssue::error(format!(
                    "invalid action \"{input}\": ignore takes no parameter"
                )));
            }
            return ok(MacKeybindAction {
                kind: "ignore".to_string(),
                name: "ignore".to_string(),
                parameter: None,
                text_base64: None,
            });
        }
        "unbind" => {
            if has_param {
                return fail(MacKeybindIssue::error(format!(
                    "invalid action \"{input}\": unbind takes no parameter"
                )));
            }
            return ok(MacKeybindAction {
                kind: "unbind".to_string(),
                name: "unbind".to_string(),
                parameter: None,
                text_base64: None,
            });
        }
        "text" => {
            let Some(param) = raw_param else {
                return fail(MacKeybindIssue::error(format!(
                    "invalid action \"{input}\": text requires a parameter"
                )));
            };
            match config_string::try_parse_bytes(param) {
                Ok(bytes) => {
                    return ok(MacKeybindAction {
                        kind: "text".to_string(),
                        name: "text".to_string(),
                        parameter: Some(param.to_string()),
                        text_base64: Some(base64_encode(&bytes)),
                    });
                }
                Err(_) => {
                    return fail(MacKeybindIssue::error(format!(
                        "invalid action \"{input}\": invalid string escape in text action"
                    )));
                }
            }
        }
        "csi" => {
            let Some(param) = raw_param else {
                return fail(MacKeybindIssue::error(format!(
                    "invalid action \"{input}\": csi requires a parameter"
                )));
            };
            return ok(MacKeybindAction {
                kind: "csi".to_string(),
                name: "csi".to_string(),
                parameter: Some(param.to_string()),
                text_base64: None,
            });
        }
        "esc" => {
            let Some(param) = raw_param else {
                return fail(MacKeybindIssue::error(format!(
                    "invalid action \"{input}\": esc requires a parameter"
                )));
            };
            return ok(MacKeybindAction {
                kind: "esc".to_string(),
                name: "esc".to_string(),
                parameter: Some(param.to_string()),
                text_base64: None,
            });
        }
        "cursor_key" => {
            return fail(MacKeybindIssue::error(
                "invalid action \"cursor_key\": cursor_key cannot be set",
            ));
        }
        _ => {}
    }

    if recognized_but_unsupported().contains(&name) {
        if name.starts_with("activate_key_table") || name.starts_with("deactivate_") {
            return fail(MacKeybindIssue::warning(format!(
                "unsupported keybind action \"{name}\": key tables are not implemented by Gui"
            )));
        }
        return fail(MacKeybindIssue::warning(format!(
            "unsupported keybind action \"{name}\": not implemented by Gui"
        )));
    }

    if supported_void_actions().contains(&name) {
        if has_param {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": {name} takes no parameter"
            )));
        }
        return ok(MacKeybindAction::named(name, None));
    }

    if let Some(spec) = void_defaultable(name) {
        if let Some(param) = raw_param {
            if !spec.allowed.contains(&param) {
                return fail(MacKeybindIssue::error(format!(
                    "invalid action \"{input}\": {}",
                    spec.invalid
                )));
            }
            if name == "copy_to_clipboard" && param == "mixed" {
                return ok(MacKeybindAction::named(name, None));
            }
            if name == "open_config" && param == "os_open" {
                return ok(MacKeybindAction::named("open_config_file", None));
            }
            return ok(MacKeybindAction::named(name, Some(param.to_string())));
        }
        if name == "open_config" {
            return ok(MacKeybindAction::named("open_config", None));
        }
        return ok(MacKeybindAction::named(spec.canonical, None));
    }

    if let Some(values) = enum_values(name) {
        let Some(param) = raw_param else {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": {name} requires a parameter"
            )));
        };
        if !values.contains(&param) {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": invalid value \"{param}\" for {name}"
            )));
        }
        let canonical = match (name, param) {
            ("goto_split", "top") => "up",
            ("goto_split", "bottom") => "down",
            _ => param,
        };
        return ok(MacKeybindAction::named(name, Some(canonical.to_string())));
    }

    if let Some((min, max, signed)) = int_spec(name) {
        let Some(param) = raw_param else {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": {name} requires an integer parameter"
            )));
        };
        if !signed && param.starts_with('-') {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": invalid integer \"{param}\" for {name}"
            )));
        }
        let parsed = param.parse::<i64>().ok();
        let valid = parsed.is_some_and(|value| value >= min && value <= max);
        if !valid {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": invalid integer \"{param}\" for {name}"
            )));
        }
        return ok(MacKeybindAction::named(
            name,
            Some(parsed.unwrap().to_string()),
        ));
    }

    if matches!(
        name,
        "increase_font_size" | "decrease_font_size" | "set_font_size" | "scroll_page_fractional"
    ) {
        let Some(param) = raw_param else {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": {name} requires a number parameter"
            )));
        };
        match param.parse::<f64>() {
            Ok(value) if value.is_finite() => {
                return ok(MacKeybindAction::named(name, Some(normalize_double(value))));
            }
            _ => {
                return fail(MacKeybindIssue::error(format!(
                    "invalid action \"{input}\": invalid number \"{param}\" for {name}"
                )));
            }
        }
    }

    if matches!(
        name,
        "search" | "set_surface_title" | "set_tab_title" | "set_window_title"
    ) {
        let Some(param) = raw_param else {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": {name} requires a parameter"
            )));
        };
        return ok(MacKeybindAction::named(name, Some(param.to_string())));
    }

    if matches!(
        name,
        "write_screen_file" | "write_scrollback_file" | "write_selection_file"
    ) {
        let Some(param) = raw_param else {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": {name} requires copy, paste, or open"
            )));
        };
        let parts: Vec<&str> = param.split(',').collect();
        if parts.len() != 1 && parts.len() != 2 {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": too many parameters for {name}"
            )));
        }
        let mode = parts[0];
        let format = parts.get(1).copied().unwrap_or("plain");
        if !matches!(mode, "copy" | "paste" | "open") {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": expected copy, paste, or open"
            )));
        }
        if !matches!(format, "plain" | "vt" | "html") {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": expected plain, vt, or html format"
            )));
        }
        let canonical = write_canonical(name, Some(param));
        let parameter_part = canonical
            .find(':')
            .map(|index| canonical[index + 1..].to_string());
        return ok(MacKeybindAction::named(name, parameter_part));
    }

    if name == "resize_split" {
        let Some(param) = raw_param else {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": resize_split requires a direction and amount"
            )));
        };
        let parts: Vec<&str> = param.split(',').collect();
        let direction = parts.first().copied().unwrap_or("");
        if !matches!(direction, "up" | "down" | "left" | "right") {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": expected up, down, left, or right"
            )));
        }
        if parts.len() == 1 {
            return ok(MacKeybindAction::named(
                "resize_split",
                Some(direction.to_string()),
            ));
        }
        let amount = parts.get(1).and_then(|text| text.parse::<u16>().ok());
        if parts.len() != 2 || amount.is_none() {
            return fail(MacKeybindIssue::error(format!(
                "invalid action \"{input}\": invalid resize_split amount"
            )));
        }
        return ok(MacKeybindAction::named(
            "resize_split",
            Some(format!("{direction},{}", amount.unwrap())),
        ));
    }

    if name == "close_all_windows" {
        return ok(MacKeybindAction::named(name, None));
    }

    fail(MacKeybindIssue::error(format!(
        "unknown action \"{name}\" in keybind"
    )))
}

fn ok(action: MacKeybindAction) -> (Option<MacKeybindAction>, Option<MacKeybindIssue>) {
    (Some(action), None)
}

fn fail(issue: MacKeybindIssue) -> (Option<MacKeybindAction>, Option<MacKeybindIssue>) {
    (None, Some(issue))
}

fn base64_encode(bytes: &[u8]) -> String {
    const ALPHABET: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(bytes.len().div_ceil(3) * 4);
    let mut index = 0;
    while index < bytes.len() {
        let b0 = bytes[index];
        let b1 = bytes.get(index + 1).copied();
        let b2 = bytes.get(index + 2).copied();
        out.push(ALPHABET[(b0 >> 2) as usize] as char);
        let second = ((b0 & 0x03) << 4) | (b1.unwrap_or(0) >> 4);
        out.push(ALPHABET[second as usize] as char);
        if b1.is_some() {
            let third = ((b1.unwrap() & 0x0F) << 2) | (b2.unwrap_or(0) >> 6);
            out.push(ALPHABET[third as usize] as char);
        } else {
            out.push('=');
        }
        if b2.is_some() {
            out.push(ALPHABET[(b2.unwrap() & 0x3F) as usize] as char);
        } else {
            out.push('=');
        }
        index += 3;
    }
    out
}
