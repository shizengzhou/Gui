//! macOS-flavoured Ghostty config parser (`Gui.Core/Config/MacConfig.cs`).
//! Returns the same JSON shape as the former C# implementation.

use super::config_keys::{GHOSTTY_KNOWN_KEYS, SUPPORTED_KEYS};
use super::config_string;
use super::config_types::*;
use crate::theme::color;
use serde::{Deserialize, Serialize};
use std::collections::{BTreeMap, HashSet};
use std::path::Path;

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacConfig {
    // General
    pub command: String,
    pub working_directory: String,
    pub window_title: String,
    pub window_save_state: String,
    pub window_step_resize: bool,
    pub confirm_close_surface: String,
    pub auto_update: String,

    // Appearance
    pub language: String,
    pub window_theme_mode: String,
    pub tab_placement: String,
    pub pane_header: String,
    pub compact: bool,
    pub tab_bar_visibility: String,
    pub sidebar_width_left: f64,
    pub sidebar_width_right: f64,
    pub theme_light_name: String,
    pub theme_dark_name: String,
    pub window_background_opacity: f64,
    pub background_opacity: f64,
    pub background_blur: MacBackgroundBlur,
    pub background_image: String,
    pub background_image_opacity: f64,
    pub background_image_fit: String,
    pub background_image_position: String,
    pub background_image_repeat: bool,
    pub unfocused_split_opacity: f64,

    // Terminal
    pub font_family: String,
    pub font_fallback_families: Vec<String>,
    pub font_family_bold: String,
    pub font_family_italic: String,
    pub font_family_bold_italic: String,
    pub font_style: String,
    pub font_style_bold: String,
    pub font_style_italic: String,
    pub font_style_bold_italic: String,
    pub font_synthetic_style: MacFontSyntheticStyle,
    pub font_shaping_break_cursor: bool,
    pub font_features: Vec<String>,
    pub font_variations: Vec<MacFontVariation>,
    pub font_variations_bold: Vec<MacFontVariation>,
    pub font_variations_italic: Vec<MacFontVariation>,
    pub font_variations_bold_italic: Vec<MacFontVariation>,
    pub font_thicken: bool,
    pub font_thicken_strength: i32,
    pub font_codepoint_map: Vec<MacFontCodepointEntry>,
    pub font_size: f64,
    pub adjust_cell_width: MacMetricAdjust,
    pub adjust_cell_height: MacMetricAdjust,
    pub adjust_font_baseline: MacMetricAdjust,
    pub adjust_underline_position: MacMetricAdjust,
    pub adjust_underline_thickness: MacMetricAdjust,
    pub adjust_strikethrough_position: MacMetricAdjust,
    pub adjust_strikethrough_thickness: MacMetricAdjust,
    pub adjust_overline_position: MacMetricAdjust,
    pub adjust_overline_thickness: MacMetricAdjust,
    pub adjust_cursor_thickness: MacMetricAdjust,
    pub adjust_cursor_height: MacMetricAdjust,
    pub adjust_icon_height: MacMetricAdjust,
    pub adjust_box_thickness: MacMetricAdjust,
    pub bold_color: Option<MacRgb>,
    pub background_override: Option<MacRgb>,
    pub foreground_override: Option<MacRgb>,
    pub cursor_color_override: Option<MacRgb>,
    pub cursor_opacity: f64,
    pub cursor_text_color: Option<MacRgb>,
    pub selection_foreground_override: Option<MacRgb>,
    pub selection_background_override: Option<MacRgb>,
    pub search_foreground: MacColorChoice,
    pub search_background: MacColorChoice,
    pub search_selected_foreground: MacColorChoice,
    pub search_selected_background: MacColorChoice,
    pub background_opacity_cells: bool,
    pub palette_overrides: Vec<MacPaletteOverride>,
    pub palette_generate: bool,
    pub palette_harmonious: bool,
    pub cursor_style: String,
    pub cursor_blink: bool,
    pub cursor_click_to_move: bool,
    pub alpha_blending: String,
    pub window_colorspace: String,
    pub custom_shaders: Vec<String>,
    pub custom_shader_animation: String,
    pub faint_opacity: f64,
    pub minimum_contrast: f64,
    pub scrollback_limit: u64,
    pub scrollback_limit_lines: Option<u64>,
    pub scrollback_compression: bool,
    pub image_storage_limit: u32,
    pub grapheme_width_method: String,
    pub clipboard_read: String,
    pub clipboard_write: String,
    pub clipboard_write_limit_bytes: u64,
    pub clipboard_codepoint_map: Vec<MacClipboardMapEntry>,
    pub term: String,
    pub enquiry_response: String,
    pub env: BTreeMap<String, String>,
    pub input: Vec<MacInputSource>,
    pub selection_word_chars: Vec<u32>,
    pub shell_integration: String,
    pub shell_integration_cursor: bool,
    pub shell_integration_cursor_steady: bool,
    pub shell_integration_title: bool,
    pub shell_integration_sudo: bool,
    pub shell_integration_ssh_env: bool,
    pub shell_integration_ssh_terminfo: bool,
    pub shell_integration_path: bool,
    pub padding_left: i32,
    pub padding_right: i32,
    pub padding_top: i32,
    pub padding_bottom: i32,
    pub window_padding_balance: String,
    pub window_padding_color: String,
    pub new_tab_position: String,
    pub tab_inherit_working_directory: bool,
    pub split_inherit_working_directory: bool,
    pub window_inherit_working_directory: bool,
    pub copy_on_select: String,
    pub clipboard_trim_trailing_spaces: bool,
    pub paste_protection: bool,
    pub paste_bracketed_safe: bool,
    pub selection_clear_on_typing: bool,
    pub selection_clear_on_copy: bool,
    pub right_click_action: String,
    pub middle_click_action: String,
    pub mouse_reporting: bool,
    pub mouse_shift_capture: String,
    pub mouse_scroll_multiplier: MacMouseScrollMultiplier,
    pub mouse_hide_while_typing: bool,
    pub scroll_to_bottom: MacScrollToBottom,
    pub link_url: bool,
    pub link_osc8: bool,
    pub link_previews: String,
    pub drag_handle: String,
    pub focus_follows_mouse: bool,
    pub click_repeat_interval: u32,
    pub split_preserve_zoom: MacSplitPreserveZoom,
    pub unfocused_split_fill: Option<MacRgb>,
    pub split_divider_color: Option<MacRgb>,
    pub scrollbar: String,
    pub window_vsync: bool,
    pub window_decoration: String,
    pub window_width: u32,
    pub window_height: u32,
    pub window_position_x: Option<i16>,
    pub window_position_y: Option<i16>,
    pub maximize: bool,
    pub fullscreen: String,
    pub window_title_font_family: Option<String>,
    pub window_subtitle: String,
    pub window_inherit_font_size: bool,
    pub initial_command: Option<MacCommandSpec>,
    pub title_report: bool,
    pub vt_window_resize_allowed: bool,
    pub wait_after_command: bool,
    pub abnormal_command_exit_runtime: i32,

    // Notifications & bell
    pub desktop_notifications: bool,
    pub notify_on_program_block: bool,
    pub notify_on_program_done: bool,
    pub notify_on_program_fail: bool,
    pub bell_audio: bool,
    pub bell_title: bool,
    pub bell_border: bool,
    pub bell_attention: bool,
    pub bell_system: bool,
    pub bell_audio_path: Option<String>,
    pub bell_audio_volume: f64,
    pub notify_on_command_finish: String,
    pub notify_on_command_finish_action: MacNotifyAction,
    pub notify_on_command_finish_after: u64,
    pub progress_style: bool,

    // Quick terminal
    pub quick_terminal_position: String,
    pub quick_terminal_size: String,
    pub quick_terminal_autohide: bool,

    // Keybinds & shortcuts
    pub macos_shortcuts: String,

    // Raw lines preserved for round-tripping
    pub raw_values: BTreeMap<String, String>,
}

fn default_selection_word_chars() -> Vec<u32> {
    vec![
        0x0000, 0x0020, 0x0009, 0x0027, 0x0022, 0x2502, 0x0060, 0x007C, 0x003A, 0x003B, 0x002C,
        0x0028, 0x0029, 0x005B, 0x005D, 0x007B, 0x007D, 0x003C, 0x003E, 0x0024,
    ]
}

impl Default for MacConfig {
    fn default() -> Self {
        Self {
            command: String::new(),
            working_directory: String::new(),
            window_title: String::new(),
            window_save_state: "always".to_string(),
            window_step_resize: false,
            confirm_close_surface: "true".to_string(),
            auto_update: "check".to_string(),
            language: "auto".to_string(),
            window_theme_mode: "system".to_string(),
            tab_placement: "top".to_string(),
            pane_header: "show".to_string(),
            compact: false,
            tab_bar_visibility: "always".to_string(),
            sidebar_width_left: 240.0,
            sidebar_width_right: 240.0,
            theme_light_name: "Gui Light".to_string(),
            theme_dark_name: "Gui Dark".to_string(),
            window_background_opacity: 1.0,
            background_opacity: 1.0,
            background_blur: MacBackgroundBlur::default(),
            background_image: String::new(),
            background_image_opacity: 1.0,
            background_image_fit: "contain".to_string(),
            background_image_position: "center".to_string(),
            background_image_repeat: false,
            unfocused_split_opacity: 0.7,
            font_family: String::new(),
            font_fallback_families: Vec::new(),
            font_family_bold: String::new(),
            font_family_italic: String::new(),
            font_family_bold_italic: String::new(),
            font_style: "default".to_string(),
            font_style_bold: "default".to_string(),
            font_style_italic: "default".to_string(),
            font_style_bold_italic: "default".to_string(),
            font_synthetic_style: MacFontSyntheticStyle::default(),
            font_shaping_break_cursor: true,
            font_features: Vec::new(),
            font_variations: Vec::new(),
            font_variations_bold: Vec::new(),
            font_variations_italic: Vec::new(),
            font_variations_bold_italic: Vec::new(),
            font_thicken: false,
            font_thicken_strength: 255,
            font_codepoint_map: Vec::new(),
            font_size: 13.0,
            adjust_cell_width: MacMetricAdjust::default(),
            adjust_cell_height: MacMetricAdjust::default(),
            adjust_font_baseline: MacMetricAdjust::default(),
            adjust_underline_position: MacMetricAdjust::default(),
            adjust_underline_thickness: MacMetricAdjust::default(),
            adjust_strikethrough_position: MacMetricAdjust::default(),
            adjust_strikethrough_thickness: MacMetricAdjust::default(),
            adjust_overline_position: MacMetricAdjust::default(),
            adjust_overline_thickness: MacMetricAdjust::default(),
            adjust_cursor_thickness: MacMetricAdjust::default(),
            adjust_cursor_height: MacMetricAdjust::default(),
            adjust_icon_height: MacMetricAdjust::default(),
            adjust_box_thickness: MacMetricAdjust::default(),
            bold_color: None,
            background_override: None,
            foreground_override: None,
            cursor_color_override: None,
            cursor_opacity: 1.0,
            cursor_text_color: None,
            selection_foreground_override: None,
            selection_background_override: None,
            search_foreground: MacColorChoice {
                kind: "color".to_string(),
                color: Some(MacRgb::new(0, 0, 0)),
            },
            search_background: MacColorChoice {
                kind: "color".to_string(),
                color: Some(MacRgb::new(0xFF, 0xE0, 0x82)),
            },
            search_selected_foreground: MacColorChoice {
                kind: "color".to_string(),
                color: Some(MacRgb::new(0, 0, 0)),
            },
            search_selected_background: MacColorChoice {
                kind: "color".to_string(),
                color: Some(MacRgb::new(0xF2, 0xA5, 0x7E)),
            },
            background_opacity_cells: false,
            palette_overrides: Vec::new(),
            palette_generate: false,
            palette_harmonious: false,
            cursor_style: String::new(),
            cursor_blink: false,
            cursor_click_to_move: true,
            alpha_blending: "native".to_string(),
            window_colorspace: "srgb".to_string(),
            custom_shaders: Vec::new(),
            custom_shader_animation: "true".to_string(),
            faint_opacity: 0.5,
            minimum_contrast: 1.0,
            scrollback_limit: 50_000_000,
            scrollback_limit_lines: None,
            scrollback_compression: true,
            image_storage_limit: 320_000_000,
            grapheme_width_method: "unicode".to_string(),
            clipboard_read: "ask".to_string(),
            clipboard_write: "allow".to_string(),
            clipboard_write_limit_bytes: 64 * 1024 * 1024,
            clipboard_codepoint_map: Vec::new(),
            term: "xterm-256color".to_string(),
            enquiry_response: String::new(),
            env: BTreeMap::new(),
            input: Vec::new(),
            selection_word_chars: default_selection_word_chars(),
            shell_integration: "detect".to_string(),
            shell_integration_cursor: false,
            shell_integration_cursor_steady: false,
            shell_integration_title: true,
            shell_integration_sudo: false,
            shell_integration_ssh_env: false,
            shell_integration_ssh_terminfo: false,
            shell_integration_path: true,
            padding_left: 10,
            padding_right: 10,
            padding_top: 6,
            padding_bottom: 6,
            window_padding_balance: "false".to_string(),
            window_padding_color: "background".to_string(),
            new_tab_position: "current".to_string(),
            tab_inherit_working_directory: true,
            split_inherit_working_directory: true,
            window_inherit_working_directory: true,
            copy_on_select: "primary".to_string(),
            clipboard_trim_trailing_spaces: true,
            paste_protection: true,
            paste_bracketed_safe: true,
            selection_clear_on_typing: true,
            selection_clear_on_copy: false,
            right_click_action: "context-menu".to_string(),
            middle_click_action: "primary-paste".to_string(),
            mouse_reporting: true,
            mouse_shift_capture: "false".to_string(),
            mouse_scroll_multiplier: MacMouseScrollMultiplier::default(),
            mouse_hide_while_typing: false,
            scroll_to_bottom: MacScrollToBottom::default(),
            link_url: true,
            link_osc8: true,
            link_previews: "true".to_string(),
            drag_handle: "auto".to_string(),
            focus_follows_mouse: false,
            click_repeat_interval: 0,
            split_preserve_zoom: MacSplitPreserveZoom::default(),
            unfocused_split_fill: None,
            split_divider_color: None,
            scrollbar: "system".to_string(),
            window_vsync: true,
            window_decoration: "auto".to_string(),
            window_width: 0,
            window_height: 0,
            window_position_x: None,
            window_position_y: None,
            maximize: false,
            fullscreen: "false".to_string(),
            window_title_font_family: None,
            window_subtitle: "false".to_string(),
            window_inherit_font_size: true,
            initial_command: None,
            title_report: false,
            vt_window_resize_allowed: false,
            wait_after_command: false,
            abnormal_command_exit_runtime: 250,
            desktop_notifications: true,
            notify_on_program_block: true,
            notify_on_program_done: false,
            notify_on_program_fail: true,
            bell_audio: false,
            bell_title: true,
            bell_border: false,
            bell_attention: true,
            bell_system: false,
            bell_audio_path: None,
            bell_audio_volume: 0.5,
            notify_on_command_finish: "never".to_string(),
            notify_on_command_finish_action: MacNotifyAction::default(),
            notify_on_command_finish_after: 5_000_000_000,
            progress_style: true,
            quick_terminal_position: "top".to_string(),
            quick_terminal_size: "45%".to_string(),
            quick_terminal_autohide: true,
            macos_shortcuts: "ask".to_string(),
            raw_values: BTreeMap::new(),
        }
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacParseResult {
    pub config: MacConfig,
    pub diagnostics: Vec<MacConfigDiagnostic>,
    pub keybind_entries: Vec<MacRawEntry>,
    pub key_remap_entries: Vec<MacRawEntry>,
    pub link_entries: Vec<MacRawEntry>,
}

#[derive(Debug, Clone)]
struct Pending {
    path: String,
    optional: bool,
    file: Option<String>,
    line: i32,
}

#[derive(Debug, Default)]
struct IncludeState {
    queue: Vec<Pending>,
    loaded: HashSet<String>,
    include_count: usize,
}

const MAX_INCLUDES: usize = 128;

fn default_config_directory() -> String {
    let home = std::env::var("HOME").unwrap_or_default();
    format!("{home}/.config/gui")
}

fn expand_tilde(path: &str) -> String {
    let home = std::env::var("HOME").unwrap_or_default();
    if path == "~" {
        return home;
    }
    if let Some(rest) = path.strip_prefix("~/") {
        return format!("{home}/{rest}");
    }
    path.to_string()
}

fn parse_path_value(raw: &str) -> Option<(String, bool)> {
    if raw.is_empty() {
        return None;
    }
    let mut value = raw;
    let mut optional = false;
    if let Some(rest) = value.strip_prefix('?') {
        optional = true;
        value = rest;
    }
    value = strip_outer_quotes(value);
    Some((value.to_string(), optional))
}

fn canonical_path(path: &str) -> String {
    std::fs::canonicalize(path)
        .map(|p| p.to_string_lossy().to_string())
        .unwrap_or_else(|_| path.to_string())
}

fn resolve_relative(base_directory: &str, path: &str) -> String {
    if path.starts_with("~/") || path == "~" {
        return expand_tilde(path);
    }
    if path.starts_with('/') {
        return path.to_string();
    }
    let joined = Path::new(base_directory).join(path);
    // Lexically normalize `.`/`..` segments without touching the filesystem.
    let mut parts: Vec<String> = Vec::new();
    let absolute = joined.is_absolute();
    for component in joined.components() {
        use std::path::Component;
        match component {
            Component::CurDir => {}
            Component::ParentDir => {
                if !parts.is_empty() {
                    parts.pop();
                }
            }
            Component::RootDir => {}
            other => parts.push(other.as_os_str().to_string_lossy().to_string()),
        }
    }
    let prefix = if absolute { "/" } else { "" };
    format!("{prefix}{}", parts.join("/"))
}

fn decode_utf8(data: &[u8]) -> Option<String> {
    String::from_utf8(data.to_vec()).ok()
}

fn apply_config_file_entry(
    value: &str,
    base_directory: &str,
    file: Option<&str>,
    line: i32,
    state: &mut IncludeState,
) {
    if value.is_empty() {
        state.queue.clear();
        return;
    }
    let Some((path, optional)) = parse_path_value(value) else {
        return;
    };
    let resolved = resolve_relative(base_directory, &path);
    state.queue.push(Pending {
        path: resolved,
        optional,
        file: file.map(str::to_string),
        line,
    });
}

pub fn parse_text(
    text: &str,
    base_directory: Option<&str>,
    file: Option<&str>,
    theme_directories: Option<&[String]>,
    base_config: Option<MacConfig>,
) -> MacParseResult {
    let mut config = base_config.unwrap_or_default();
    let mut result = MacParseResult {
        config: MacConfig::default(),
        diagnostics: Vec::new(),
        keybind_entries: Vec::new(),
        key_remap_entries: Vec::new(),
        link_entries: Vec::new(),
    };
    let mut state = IncludeState::default();
    let directory = base_directory
        .map(str::to_string)
        .unwrap_or_else(default_config_directory);
    config.parse_file_contents(
        text,
        file,
        &directory,
        &mut result,
        &mut state,
        theme_directories,
    );
    config.process_includes(&mut result, &mut state, theme_directories);
    result.config = config;
    result
}

pub fn load_file(path: &str, theme_directories: Option<&[String]>) -> MacParseResult {
    let mut config = MacConfig::default();
    let mut result = MacParseResult {
        config: MacConfig::default(),
        diagnostics: Vec::new(),
        keybind_entries: Vec::new(),
        key_remap_entries: Vec::new(),
        link_entries: Vec::new(),
    };
    let mut state = IncludeState::default();
    let path_obj = Path::new(path);
    if path_obj.is_dir() {
        result.diagnostics.push(MacConfigDiagnostic::error(
            Some(path.to_string()),
            None,
            None,
            "configuration file is not a regular file",
        ));
    } else if path_obj.is_file() {
        match std::fs::read(path) {
            Err(error) => {
                result.diagnostics.push(MacConfigDiagnostic::error(
                    Some(path.to_string()),
                    None,
                    None,
                    format!("error reading configuration file: {error}"),
                ));
            }
            Ok(data) => match decode_utf8(&data) {
                None => {
                    result.diagnostics.push(MacConfigDiagnostic::error(
                        Some(path.to_string()),
                        None,
                        None,
                        "configuration file is not valid UTF-8",
                    ));
                }
                Some(text) => {
                    let canonical = canonical_path(path);
                    state.loaded.insert(canonical);
                    let directory = path_obj
                        .parent()
                        .map(|p| p.to_string_lossy().to_string())
                        .unwrap_or_default();
                    config.parse_file_contents(
                        &text,
                        Some(path),
                        &directory,
                        &mut result,
                        &mut state,
                        theme_directories,
                    );
                    config.process_includes(&mut result, &mut state, theme_directories);
                }
            },
        }
    }
    result.config = config;
    result
}

impl MacConfig {
    fn parse_file_contents(
        &mut self,
        text: &str,
        file: Option<&str>,
        base_directory: &str,
        result: &mut MacParseResult,
        state: &mut IncludeState,
        theme_directories: Option<&[String]>,
    ) {
        let mut content = text;
        if let Some(stripped) = content.strip_prefix('\u{FEFF}') {
            content = stripped;
        }
        let content = content.replace("\r\n", "\n").replace('\r', "\n");
        let lines: Vec<&str> = content.split('\n').collect();
        for (offset, raw_line) in lines.iter().enumerate() {
            let line_number = (offset + 1) as i32;
            let trimmed = raw_line.trim_matches([' ', '\t']);
            if trimmed.is_empty() || trimmed.starts_with('#') {
                continue;
            }
            let Some(eq) = trimmed.find('=') else {
                result.diagnostics.push(MacConfigDiagnostic::error(
                    file.map(str::to_string),
                    Some(line_number),
                    None,
                    "invalid configuration line: expected \"key = value\"",
                ));
                continue;
            };
            let raw_key = trimmed[..eq].trim_matches([' ', '\t']);
            let key = raw_key.to_lowercase();
            let value = trimmed[eq + 1..].trim_matches([' ', '\t']);
            if key.is_empty() {
                result.diagnostics.push(MacConfigDiagnostic::error(
                    file.map(str::to_string),
                    Some(line_number),
                    None,
                    "missing configuration key before \"=\"",
                ));
                continue;
            }
            self.raw_values.insert(key.clone(), value.to_string());

            if key == "config-file" {
                apply_config_file_entry(value, base_directory, file, line_number, state);
                continue;
            }
            if key == "link" {
                result.link_entries.push(MacRawEntry {
                    value: value.to_string(),
                    file: file.map(str::to_string),
                    line: line_number,
                });
                continue;
            }
            if key == "keybind" {
                result.keybind_entries.push(MacRawEntry {
                    value: value.to_string(),
                    file: file.map(str::to_string),
                    line: line_number,
                });
                continue;
            }
            if key == "key-remap" {
                result.key_remap_entries.push(MacRawEntry {
                    value: value.to_string(),
                    file: file.map(str::to_string),
                    line: line_number,
                });
                continue;
            }
            if key == "macos-shortcuts" {
                let trimmed_value = strip_outer_quotes(value).trim().to_lowercase();
                if trimmed_value.is_empty() {
                    self.macos_shortcuts = "ask".to_string();
                } else if matches!(trimmed_value.as_str(), "allow" | "deny" | "ask") {
                    self.macos_shortcuts = trimmed_value;
                } else {
                    result.diagnostics.push(MacConfigDiagnostic::error(
                        file.map(str::to_string),
                        Some(line_number),
                        Some(key.clone()),
                        format!("invalid value \"{value}\" for \"macos-shortcuts\": expected allow, deny, or ask"),
                    ));
                }
                continue;
            }

            if !SUPPORTED_KEYS.contains(&key.as_str()) {
                let message = if GHOSTTY_KNOWN_KEYS.contains(&key.as_str()) {
                    format!("unsupported configuration key \"{key}\": recognized by Ghostty but not implemented by Gui")
                } else {
                    format!("unknown configuration key \"{key}\"")
                };
                result.diagnostics.push(MacConfigDiagnostic::warning(
                    file.map(str::to_string),
                    Some(line_number),
                    Some(key),
                    message,
                ));
                continue;
            }

            if let Some(problem) =
                self.apply_key_value(&key, value, base_directory, theme_directories)
            {
                result.diagnostics.push(MacConfigDiagnostic::error(
                    file.map(str::to_string),
                    Some(line_number),
                    Some(key),
                    problem,
                ));
            }
        }
    }

    fn process_includes(
        &mut self,
        result: &mut MacParseResult,
        state: &mut IncludeState,
        theme_directories: Option<&[String]>,
    ) {
        let mut index = 0usize;
        while index < state.queue.len() {
            let pending = state.queue[index].clone();
            index += 1;
            if pending.path.is_empty() {
                continue;
            }
            let canonical = canonical_path(&pending.path);
            if state.loaded.contains(&canonical) {
                result.diagnostics.push(MacConfigDiagnostic::error(
                    pending.file.clone(),
                    Some(pending.line),
                    Some("config-file".to_string()),
                    format!("config-file \"{}\": cycle detected", pending.path),
                ));
                continue;
            }
            if state.include_count >= MAX_INCLUDES {
                result.diagnostics.push(MacConfigDiagnostic::error(
                    pending.file.clone(),
                    Some(pending.line),
                    Some("config-file".to_string()),
                    format!(
                        "config-file limit reached ({MAX_INCLUDES}); not reading \"{}\"",
                        pending.path
                    ),
                ));
                break;
            }

            let path_obj = Path::new(&pending.path);
            let exists = path_obj.is_file();
            let directory = path_obj.is_dir();
            if !exists && !directory {
                if pending.optional {
                    continue;
                }
                result.diagnostics.push(MacConfigDiagnostic::error(
                    pending.file.clone(),
                    Some(pending.line),
                    Some("config-file".to_string()),
                    format!(
                        "error opening config-file \"{}\": No such file or directory",
                        pending.path
                    ),
                ));
                continue;
            }
            if directory {
                result.diagnostics.push(MacConfigDiagnostic::error(
                    pending.file.clone(),
                    Some(pending.line),
                    Some("config-file".to_string()),
                    format!(
                        "config-file \"{}\": not reading because it is not a regular file",
                        pending.path
                    ),
                ));
                continue;
            }

            state.include_count += 1;
            state.loaded.insert(canonical);

            let data = match std::fs::read(&pending.path) {
                Ok(data) => data,
                Err(error) => {
                    result.diagnostics.push(MacConfigDiagnostic::error(
                        pending.file.clone(),
                        Some(pending.line),
                        Some("config-file".to_string()),
                        format!("error opening config-file \"{}\": {error}", pending.path),
                    ));
                    continue;
                }
            };
            let Some(text) = decode_utf8(&data) else {
                result.diagnostics.push(MacConfigDiagnostic::error(
                    pending.file.clone(),
                    Some(pending.line),
                    Some("config-file".to_string()),
                    format!("config-file \"{}\": file is not valid UTF-8", pending.path),
                ));
                continue;
            };
            let directory_path = path_obj
                .parent()
                .map(|p| p.to_string_lossy().to_string())
                .unwrap_or_default();
            self.parse_file_contents(
                &text,
                Some(&pending.path),
                &directory_path,
                result,
                state,
                theme_directories,
            );
        }
    }

    fn apply_key_value(
        &mut self,
        key: &str,
        value: &str,
        base_directory: &str,
        theme_directories: Option<&[String]>,
    ) -> Option<String> {
        let mut problems: Vec<String> = Vec::new();
        let fail_default = |problems: &mut Vec<String>| {
            problems.push(format!("invalid value \"{value}\" for \"{key}\""));
        };
        let invalid_bool = |problems: &mut Vec<String>| {
            if normalized_bool(value).is_none() {
                problems.push(format!("invalid value \"{value}\" for \"{key}\""));
            }
        };

        match key {
            "command" => self.command = value.to_string(),
            "working-directory" => self.working_directory = value.to_string(),
            "title" => self.window_title = strip_outer_quotes(value).to_string(),
            "window-save-state" => {
                let lower = value.to_lowercase();
                if matches!(lower.as_str(), "default" | "never" | "always") {
                    self.window_save_state = lower;
                } else {
                    fail_default(&mut problems);
                }
            }
            "confirm-close-surface" => {
                let lower = value.to_lowercase();
                if matches!(lower.as_str(), "true" | "always" | "false") {
                    self.confirm_close_surface = lower;
                } else {
                    fail_default(&mut problems);
                }
            }
            "auto-update" => {
                let lower = value.to_lowercase();
                if matches!(lower.as_str(), "off" | "check" | "download") {
                    self.auto_update = lower;
                } else {
                    fail_default(&mut problems);
                }
            }
            "language" => {
                let lower = value.to_lowercase();
                self.language = if lower.starts_with("zh") {
                    "zh-CN".to_string()
                } else if lower.starts_with("en") {
                    "en".to_string()
                } else {
                    "auto".to_string()
                };
            }
            "window-theme" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "system" | "light" | "dark") {
                    self.window_theme_mode = lower;
                } else {
                    fail_default(&mut problems);
                    self.window_theme_mode = "system".to_string();
                }
            }
            "tab-position" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "top" | "left" | "right") {
                    self.tab_placement = lower;
                } else {
                    fail_default(&mut problems);
                    self.tab_placement = "top".to_string();
                }
            }
            "pane-header" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "show" | "hidden") {
                    self.pane_header = lower;
                } else {
                    fail_default(&mut problems);
                    self.pane_header = "show".to_string();
                }
            }
            "compact" => {
                invalid_bool(&mut problems);
                self.compact = parse_bool(value, false);
            }
            "window-show-tab-bar" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "auto" | "always" | "never") {
                    self.tab_bar_visibility = lower;
                } else {
                    fail_default(&mut problems);
                    self.tab_bar_visibility = "auto".to_string();
                }
            }
            "sidebar-width-left" => {
                if let Some(width) = try_double(value) {
                    self.sidebar_width_left = width.clamp(160.0, 480.0);
                } else {
                    fail_default(&mut problems);
                }
            }
            "sidebar-width-right" => {
                if let Some(width) = try_double(value) {
                    self.sidebar_width_right = width.clamp(160.0, 480.0);
                } else {
                    fail_default(&mut problems);
                }
            }
            "theme" => {
                if let Some(problem) = self.parse_theme_option(value, theme_directories) {
                    problems.push(problem);
                }
            }
            "window-background-opacity" => {
                if let Some(opacity) = try_double(value) {
                    self.window_background_opacity = opacity.clamp(0.0, 1.0);
                } else {
                    fail_default(&mut problems);
                }
            }
            "background-opacity" => {
                if let Some(opacity) = try_double(value) {
                    self.background_opacity = opacity.clamp(0.1, 1.0);
                } else {
                    fail_default(&mut problems);
                }
            }
            "background-image" => {
                self.background_image = strip_outer_quotes(value).to_string();
            }
            "background-image-opacity" => {
                if let Some(opacity) = try_double(value) {
                    self.background_image_opacity = opacity.clamp(0.0, 1.0);
                } else {
                    fail_default(&mut problems);
                }
            }
            "background-image-fit" => {
                let lower = value.trim().to_lowercase();
                if matches!(
                    lower.as_str(),
                    "contain" | "cover" | "stretch" | "none" | "fill"
                ) {
                    self.background_image_fit = lower;
                } else {
                    fail_default(&mut problems);
                    self.background_image_fit = "contain".to_string();
                }
            }
            "background-image-position" => {
                let lower = value.trim().to_lowercase();
                if matches!(
                    lower.as_str(),
                    "top-left"
                        | "top-center"
                        | "top-right"
                        | "center-left"
                        | "center"
                        | "center-right"
                        | "bottom-left"
                        | "bottom-center"
                        | "bottom-right"
                ) {
                    self.background_image_position = lower;
                } else {
                    fail_default(&mut problems);
                    self.background_image_position = "center".to_string();
                }
            }
            "background-image-repeat" => {
                invalid_bool(&mut problems);
                self.background_image_repeat = parse_bool(value, false);
            }
            "unfocused-split-opacity" => {
                if let Some(opacity) = try_double(value) {
                    self.unfocused_split_opacity = opacity.clamp(0.15, 1.0);
                } else {
                    fail_default(&mut problems);
                }
            }
            "unfocused-split-fill" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.unfocused_split_fill = None;
                } else if let Some(rgb) = color::parse_color(trimmed) {
                    self.unfocused_split_fill = Some(MacRgb::from_rgb(rgb));
                } else {
                    fail_default(&mut problems);
                }
            }
            "split-divider-color" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.split_divider_color = None;
                } else if let Some(rgb) = color::parse_color(trimmed) {
                    self.split_divider_color = Some(MacRgb::from_rgb(rgb));
                } else {
                    fail_default(&mut problems);
                }
            }
            "split-preserve-zoom" => {
                if let Some(zoom) = try_parse_split_preserve_zoom(strip_outer_quotes(value)) {
                    self.split_preserve_zoom = zoom;
                } else {
                    fail_default(&mut problems);
                }
            }
            "font-family" => {
                let family = strip_outer_quotes(value.trim());
                if family.is_empty() {
                    self.font_family.clear();
                    self.font_fallback_families.clear();
                } else if self.font_family.is_empty() {
                    self.font_family = family.to_string();
                } else if family != self.font_family
                    && !self.font_fallback_families.iter().any(|f| f == family)
                {
                    self.font_fallback_families.push(family.to_string());
                }
            }
            "font-family-bold" => self.font_family_bold = value.to_string(),
            "font-family-italic" => self.font_family_italic = value.to_string(),
            "font-family-bold-italic" => self.font_family_bold_italic = value.to_string(),
            "font-style" => self.font_style = parse_font_style(value),
            "font-style-bold" => self.font_style_bold = parse_font_style(value),
            "font-style-italic" => self.font_style_italic = parse_font_style(value),
            "font-style-bold-italic" => self.font_style_bold_italic = parse_font_style(value),
            "font-synthetic-style" => self.font_synthetic_style = parse_font_synthetic_style(value),
            "font-shaping-break" => {
                for raw in value.to_lowercase().split(',') {
                    match raw.trim() {
                        "cursor" | "true" => self.font_shaping_break_cursor = true,
                        "no-cursor" | "false" => self.font_shaping_break_cursor = false,
                        _ => fail_default(&mut problems),
                    }
                }
            }
            "font-feature" => {
                let stripped = strip_outer_quotes(value);
                if stripped.is_empty() {
                    self.font_features.clear();
                } else {
                    for part in stripped.split(',') {
                        let feature = part.trim();
                        if !feature.is_empty() {
                            self.font_features.push(feature.to_string());
                        }
                    }
                }
            }
            "font-variation" => {
                if let Some(v) = parse_font_variation(value) {
                    self.font_variations.push(v);
                } else {
                    fail_default(&mut problems);
                }
            }
            "font-variation-bold" => {
                if let Some(v) = parse_font_variation(value) {
                    self.font_variations_bold.push(v);
                } else {
                    fail_default(&mut problems);
                }
            }
            "font-variation-italic" => {
                if let Some(v) = parse_font_variation(value) {
                    self.font_variations_italic.push(v);
                } else {
                    fail_default(&mut problems);
                }
            }
            "font-variation-bold-italic" => {
                if let Some(v) = parse_font_variation(value) {
                    self.font_variations_bold_italic.push(v);
                } else {
                    fail_default(&mut problems);
                }
            }
            "font-thicken" => {
                invalid_bool(&mut problems);
                self.font_thicken = parse_bool(value, false);
            }
            "font-thicken-strength" => {
                if let Some(strength) = try_int(value) {
                    if (0..=255).contains(&strength) {
                        self.font_thicken_strength = strength;
                    } else {
                        fail_default(&mut problems);
                    }
                } else {
                    fail_default(&mut problems);
                }
            }
            "font-codepoint-map" => {
                let stripped = strip_outer_quotes(value);
                if stripped.is_empty() {
                    self.font_codepoint_map.clear();
                } else if let Some(entries) = try_parse_font_codepoint_map(stripped) {
                    self.font_codepoint_map.extend(entries);
                } else {
                    fail_default(&mut problems);
                }
            }
            "font-size" => {
                if let Some(size) = try_double(value) {
                    if !size.is_nan() && !size.is_infinite() {
                        self.font_size = size.clamp(6.0, 72.0);
                    } else {
                        fail_default(&mut problems);
                    }
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-cell-width" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_cell_width = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-cell-height" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_cell_height = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-font-baseline" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_font_baseline = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-underline-position" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_underline_position = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-underline-thickness" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_underline_thickness = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-strikethrough-position" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_strikethrough_position = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-strikethrough-thickness" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_strikethrough_thickness = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-overline-position" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_overline_position = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-overline-thickness" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_overline_thickness = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-cursor-thickness" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_cursor_thickness = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-cursor-height" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_cursor_height = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-icon-height" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_icon_height = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "adjust-box-thickness" => {
                if let Some(v) = parse_metric_adjust(value) {
                    self.adjust_box_thickness = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "bold-color"
            | "background"
            | "foreground"
            | "cursor-color"
            | "cursor-text"
            | "selection-foreground"
            | "selection-background" => {
                let trimmed = value.trim();
                let target = match key {
                    "bold-color" => &mut self.bold_color,
                    "background" => &mut self.background_override,
                    "foreground" => &mut self.foreground_override,
                    "cursor-color" => &mut self.cursor_color_override,
                    "cursor-text" => &mut self.cursor_text_color,
                    "selection-foreground" => &mut self.selection_foreground_override,
                    _ => &mut self.selection_background_override,
                };
                if trimmed.is_empty() {
                    *target = None;
                } else if let Some(rgb) = color::parse_color(trimmed) {
                    *target = Some(MacRgb::from_rgb(rgb));
                } else {
                    fail_default(&mut problems);
                }
            }
            "cursor-opacity" => {
                if let Some(v) = try_double(value) {
                    self.cursor_opacity = v.clamp(0.0, 1.0);
                } else {
                    fail_default(&mut problems);
                }
            }
            "search-foreground" => {
                if let Some(v) = parse_color_choice(value) {
                    self.search_foreground = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "search-background" => {
                if let Some(v) = parse_color_choice(value) {
                    self.search_background = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "search-selected-foreground" => {
                if let Some(v) = parse_color_choice(value) {
                    self.search_selected_foreground = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "search-selected-background" => {
                if let Some(v) = parse_color_choice(value) {
                    self.search_selected_background = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "background-opacity-cells" => {
                invalid_bool(&mut problems);
                self.background_opacity_cells = parse_bool(value, false);
            }
            "background-blur" => {
                if let Some(v) = parse_background_blur(value) {
                    self.background_blur = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "palette" => {
                if let Some((index, color)) = try_parse_palette_entry(value) {
                    self.palette_overrides.retain(|entry| entry.index != index);
                    self.palette_overrides.push(MacPaletteOverride {
                        index,
                        color: MacRgb::from_rgb(color),
                    });
                } else {
                    fail_default(&mut problems);
                }
            }
            "palette-generate" => {
                invalid_bool(&mut problems);
                self.palette_generate = parse_bool(value, false);
            }
            "palette-harmonious" => {
                invalid_bool(&mut problems);
                self.palette_harmonious = parse_bool(value, false);
            }
            "cursor-style" => {
                let lower = value.trim().to_lowercase();
                if matches!(
                    lower.as_str(),
                    "" | "block" | "bar" | "underline" | "block_hollow"
                ) {
                    self.cursor_style = lower;
                } else {
                    fail_default(&mut problems);
                    self.cursor_style.clear();
                }
            }
            "cursor-style-blink" => {
                invalid_bool(&mut problems);
                self.cursor_blink = parse_bool(value, false);
            }
            "cursor-click-to-move" => {
                if let Some(flag) = strict_bool(value) {
                    self.cursor_click_to_move = flag;
                } else {
                    fail_default(&mut problems);
                }
            }
            "alpha-blending" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "native" | "linear" | "linear-corrected") {
                    self.alpha_blending = lower;
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-colorspace" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "srgb" | "display-p3") {
                    self.window_colorspace = lower;
                } else {
                    fail_default(&mut problems);
                }
            }
            "custom-shader" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.custom_shaders.clear();
                } else {
                    match parse_custom_shader_path(trimmed, base_directory) {
                        None => fail_default(&mut problems),
                        Some(path) if path.is_empty() => self.custom_shaders.clear(),
                        Some(path) => self.custom_shaders.push(path),
                    }
                }
            }
            "custom-shader-animation" => {
                let lower = value.trim().to_lowercase();
                match lower.as_str() {
                    "false" | "off" | "never" => self.custom_shader_animation = "false".to_string(),
                    "true" | "on" | "always" => {
                        self.custom_shader_animation =
                            if lower == "always" { "always" } else { "true" }.to_string();
                    }
                    _ => fail_default(&mut problems),
                }
            }
            "faint-opacity" => {
                if let Some(v) = try_double(value) {
                    self.faint_opacity = v.clamp(0.1, 1.0);
                } else {
                    fail_default(&mut problems);
                }
            }
            "minimum-contrast" => {
                if let Some(v) = try_double(value) {
                    self.minimum_contrast = v.clamp(1.0, 21.0);
                } else {
                    fail_default(&mut problems);
                }
            }
            "scrollback-limit" | "scrollback-limit-bytes" => {
                let trimmed = value.trim().to_lowercase();
                if trimmed.is_empty() {
                    self.scrollback_limit = 50_000_000;
                } else if trimmed == "unlimited" {
                    self.scrollback_limit = u64::MAX;
                } else if let Ok(limit) = trimmed.parse::<u64>() {
                    self.scrollback_limit = limit;
                } else {
                    fail_default(&mut problems);
                }
            }
            "scrollback-limit-lines" => {
                let trimmed = value.trim().to_lowercase();
                if trimmed.is_empty() || trimmed == "unlimited" {
                    self.scrollback_limit_lines = None;
                } else if let Ok(lines) = trimmed.parse::<u64>() {
                    self.scrollback_limit_lines = Some(lines);
                } else {
                    fail_default(&mut problems);
                }
            }
            "scrollback-compression" => {
                if let Some(flag) = strict_bool(value) {
                    self.scrollback_compression = flag;
                } else {
                    fail_default(&mut problems);
                }
            }
            "image-storage-limit" => {
                let trimmed = value.trim();
                if !trimmed.is_empty() && is_all_ascii_digits(trimmed) {
                    if let Ok(limit) = trimmed.parse::<u64>() {
                        if limit <= u64::from(u32::MAX) {
                            self.image_storage_limit = limit as u32;
                        } else {
                            fail_default(&mut problems);
                        }
                    } else {
                        fail_default(&mut problems);
                    }
                } else if !trimmed.is_empty() {
                    fail_default(&mut problems);
                }
            }
            "grapheme-width-method" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "legacy" | "unicode") {
                    self.grapheme_width_method = lower;
                } else {
                    fail_default(&mut problems);
                }
            }
            "clipboard-read" => {
                let trimmed = value.trim().to_lowercase();
                if matches!(trimmed.as_str(), "ask" | "allow" | "deny") {
                    self.clipboard_read = trimmed;
                } else if trimmed.is_empty() {
                    self.clipboard_read = "ask".to_string();
                } else {
                    fail_default(&mut problems);
                }
            }
            "clipboard-write" => {
                let trimmed = value.trim().to_lowercase();
                if matches!(trimmed.as_str(), "ask" | "allow" | "deny") {
                    self.clipboard_write = trimmed;
                } else if trimmed.is_empty() {
                    self.clipboard_write = "allow".to_string();
                } else {
                    problems.push(format!(
                        "invalid value \"{value}\" for \"clipboard-write\": expected ask, allow, or deny"
                    ));
                }
            }
            "clipboard-write-limit-bytes" => {
                let trimmed = value.trim();
                let lower = trimmed.to_lowercase();
                if trimmed.is_empty() {
                    self.clipboard_write_limit_bytes = 64 * 1024 * 1024;
                } else if lower == "unlimited" {
                    self.clipboard_write_limit_bytes = u64::MAX;
                } else if is_all_ascii_digits(trimmed) {
                    if let Ok(bytes) = trimmed.parse::<u64>() {
                        self.clipboard_write_limit_bytes = bytes;
                    } else {
                        problems.push(format!(
                            "invalid value \"{value}\" for \"clipboard-write-limit-bytes\": expected a non-negative integer or \"unlimited\""
                        ));
                    }
                } else {
                    problems.push(format!(
                        "invalid value \"{value}\" for \"clipboard-write-limit-bytes\": expected a non-negative integer or \"unlimited\""
                    ));
                }
            }
            "clipboard-codepoint-map" => {
                let raw = strip_outer_quotes(value);
                if raw.is_empty() {
                    self.clipboard_codepoint_map.clear();
                } else if let Some(entries) = try_parse_clipboard_codepoint_map(raw) {
                    self.clipboard_codepoint_map.extend(entries);
                } else {
                    problems.push(format!(
                        "invalid value \"{value}\" for \"clipboard-codepoint-map\""
                    ));
                }
            }
            "term" => {
                let parsed = parse_config_string(value);
                let cleaned = parsed.trim();
                self.term = if cleaned.is_empty() {
                    "xterm-256color".to_string()
                } else {
                    cleaned.to_string()
                };
            }
            "enquiry-response" => self.enquiry_response = parse_config_string(value),
            "env" => self.apply_env_entry(strip_outer_quotes(value), &mut problems),
            "input" => {
                let raw = strip_outer_quotes(value);
                if raw.is_empty() {
                    self.input.clear();
                } else {
                    match parse_input_source(raw) {
                        Ok(source) => self.input.push(source),
                        Err(InputSourceError::InvalidEscape) => {
                            problems.push("invalid escape in \"input\" value".to_string());
                        }
                        Err(InputSourceError::Invalid) => {
                            problems.push(format!("invalid value \"{value}\" for \"input\""));
                        }
                    }
                }
            }
            "selection-word-chars" => {
                let raw = strip_outer_quotes(value);
                if raw.is_empty() {
                    self.selection_word_chars = default_selection_word_chars();
                } else if let Ok(codepoints) = config_string::try_parse_codepoints(raw) {
                    let mut chars = vec![0];
                    chars.extend(codepoints);
                    self.selection_word_chars = chars;
                } else {
                    problems
                        .push("invalid escape sequence in \"selection-word-chars\"".to_string());
                }
            }
            "shell-integration" => self.shell_integration = normalize_shell_mode(value),
            "shell-integration-features" => {
                let features = apply_shell_features(Some(value));
                self.shell_integration_cursor = features.cursor;
                self.shell_integration_cursor_steady = features.cursor_steady;
                self.shell_integration_title = features.title;
                self.shell_integration_sudo = features.sudo;
                self.shell_integration_ssh_env = features.ssh_env;
                self.shell_integration_ssh_terminfo = features.ssh_terminfo;
                self.shell_integration_path = features.path;
            }
            "window-padding-x" => {
                if let Some((left, right)) = try_parse_padding(value) {
                    self.padding_left = left;
                    self.padding_right = right;
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-padding-y" => {
                if let Some((top, bottom)) = try_parse_padding(value) {
                    self.padding_top = top;
                    self.padding_bottom = bottom;
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-padding-balance" => {
                let lower = value.trim().to_lowercase();
                match lower.as_str() {
                    "true" | "1" | "t" | "yes" | "on" => {
                        self.window_padding_balance = "true".to_string()
                    }
                    "equal" => self.window_padding_balance = "equal".to_string(),
                    "false" | "0" | "f" | "no" | "off" => {
                        self.window_padding_balance = "false".to_string()
                    }
                    _ => {
                        fail_default(&mut problems);
                        self.window_padding_balance = "false".to_string();
                    }
                }
            }
            "window-padding-color" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "background" | "extend" | "extend-always") {
                    self.window_padding_color = lower;
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-new-tab-position" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "end" | "current") {
                    self.new_tab_position = lower;
                } else {
                    fail_default(&mut problems);
                    self.new_tab_position = "current".to_string();
                }
            }
            "tab-inherit-working-directory" => {
                invalid_bool(&mut problems);
                self.tab_inherit_working_directory = parse_bool(value, true);
            }
            "split-inherit-working-directory" => {
                invalid_bool(&mut problems);
                self.split_inherit_working_directory = parse_bool(value, true);
            }
            "window-inherit-working-directory" => {
                invalid_bool(&mut problems);
                self.window_inherit_working_directory = parse_bool(value, true);
            }
            "copy-on-select" => {
                let lower = value.trim().to_lowercase();
                let mode = match lower.as_str() {
                    "true" | "primary" => Some("primary"),
                    "false" | "none" => Some("none"),
                    "clipboard" => Some("clipboard"),
                    "both" => Some("both"),
                    _ => None,
                };
                if let Some(mode) = mode {
                    self.copy_on_select = mode.to_string();
                } else {
                    fail_default(&mut problems);
                }
            }
            "clipboard-trim-trailing-spaces" => {
                invalid_bool(&mut problems);
                self.clipboard_trim_trailing_spaces = parse_bool(value, true);
            }
            "clipboard-paste-protection" => {
                invalid_bool(&mut problems);
                self.paste_protection = parse_bool(value, true);
            }
            "clipboard-paste-bracketed-safe" => {
                invalid_bool(&mut problems);
                self.paste_bracketed_safe = parse_bool(value, true);
            }
            "selection-clear-on-typing" => {
                invalid_bool(&mut problems);
                self.selection_clear_on_typing = parse_bool(value, true);
            }
            "selection-clear-on-copy" => {
                invalid_bool(&mut problems);
                self.selection_clear_on_copy = parse_bool(value, false);
            }
            "right-click-action" => {
                let lower = value.trim().to_lowercase();
                if matches!(
                    lower.as_str(),
                    "context-menu" | "paste" | "copy" | "copy-or-paste" | "ignore"
                ) {
                    self.right_click_action = lower;
                } else {
                    fail_default(&mut problems);
                    self.right_click_action = "context-menu".to_string();
                }
            }
            "middle-click-action" => {
                let lower = value.trim().to_lowercase();
                if matches!(
                    lower.as_str(),
                    "primary-paste" | "clipboard-paste" | "ignore"
                ) {
                    self.middle_click_action = lower;
                } else {
                    fail_default(&mut problems);
                    self.middle_click_action = "primary-paste".to_string();
                }
            }
            "mouse-reporting" => {
                invalid_bool(&mut problems);
                self.mouse_reporting = parse_bool(value, true);
            }
            "mouse-shift-capture" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "false" | "true" | "always" | "never") {
                    self.mouse_shift_capture = lower;
                } else {
                    fail_default(&mut problems);
                }
            }
            "mouse-scroll-multiplier" => {
                if let Some(v) = try_parse_mouse_scroll_multiplier(value) {
                    self.mouse_scroll_multiplier = v;
                } else {
                    fail_default(&mut problems);
                }
            }
            "mouse-hide-while-typing" => {
                invalid_bool(&mut problems);
                self.mouse_hide_while_typing = parse_bool(value, false);
            }
            "scroll-to-bottom" => {
                let trimmed = value.trim().to_lowercase();
                if trimmed.is_empty() {
                    self.scroll_to_bottom = MacScrollToBottom::default();
                } else {
                    let mut option = MacScrollToBottom::default();
                    if matches!(trimmed.as_str(), "true" | "yes" | "1" | "on") {
                        option = MacScrollToBottom {
                            keystroke: true,
                            output: true,
                        };
                    } else if matches!(trimmed.as_str(), "false" | "no" | "0" | "off") {
                        option = MacScrollToBottom {
                            keystroke: false,
                            output: false,
                        };
                    } else {
                        for part in trimmed.split(',') {
                            match part.trim() {
                                "keystroke" => option.keystroke = true,
                                "no-keystroke" => option.keystroke = false,
                                "output" => option.output = true,
                                "no-output" => option.output = false,
                                _ => fail_default(&mut problems),
                            }
                        }
                    }
                    self.scroll_to_bottom = option;
                }
            }
            "window-step-resize" => {
                invalid_bool(&mut problems);
                self.window_step_resize = parse_bool(value, false);
            }
            "link-url" => {
                invalid_bool(&mut problems);
                self.link_url = parse_bool(value, true);
            }
            "link-osc8" => {
                invalid_bool(&mut problems);
                self.link_osc8 = parse_bool(value, true);
            }
            "link-previews" => {
                let trimmed = value.trim().to_lowercase();
                if trimmed.is_empty() {
                    self.link_previews = "true".to_string();
                } else if matches!(trimmed.as_str(), "false" | "true" | "osc8") {
                    self.link_previews = trimmed;
                } else {
                    problems.push(format!(
                        "invalid value \"{value}\" for \"link-previews\": expected false, true, or osc8"
                    ));
                }
            }
            "drag-handle" => {
                let lower = value.trim().to_lowercase();
                if matches!(lower.as_str(), "auto" | "always" | "never") {
                    self.drag_handle = lower;
                } else {
                    fail_default(&mut problems);
                }
            }
            "focus-follows-mouse" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.focus_follows_mouse = false;
                } else if let Some(flag) = normalized_bool(trimmed) {
                    self.focus_follows_mouse = flag;
                } else {
                    fail_default(&mut problems);
                }
            }
            "click-repeat-interval" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.click_repeat_interval = 0;
                } else if is_all_ascii_digits(trimmed) {
                    if let Ok(interval) = trimmed.parse::<u32>() {
                        self.click_repeat_interval = interval;
                    } else {
                        fail_default(&mut problems);
                    }
                } else {
                    fail_default(&mut problems);
                }
            }
            "scrollbar" => {
                let trimmed = value.trim().to_lowercase();
                if trimmed.is_empty() {
                    self.scrollbar = "system".to_string();
                } else if matches!(trimmed.as_str(), "system" | "never") {
                    self.scrollbar = trimmed;
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-vsync" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.window_vsync = true;
                } else if let Some(flag) = normalized_bool(trimmed) {
                    self.window_vsync = flag;
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-decoration" => {
                if let Ok(decoration) = try_parse_decoration(value) {
                    self.window_decoration = decoration;
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-width" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.window_width = 0;
                } else if is_all_ascii_digits(trimmed) {
                    if let Ok(width) = trimmed.parse::<u32>() {
                        self.window_width = if width > 0 { width.max(10) } else { 0 };
                    } else {
                        fail_default(&mut problems);
                    }
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-height" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.window_height = 0;
                } else if is_all_ascii_digits(trimmed) {
                    if let Ok(height) = trimmed.parse::<u32>() {
                        self.window_height = if height > 0 { height.max(4) } else { 0 };
                    } else {
                        fail_default(&mut problems);
                    }
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-position-x" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.window_position_x = None;
                } else if let Ok(x) = trimmed.parse::<i16>() {
                    self.window_position_x = Some(x);
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-position-y" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.window_position_y = None;
                } else if let Ok(y) = trimmed.parse::<i16>() {
                    self.window_position_y = Some(y);
                } else {
                    fail_default(&mut problems);
                }
            }
            "maximize" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.maximize = false;
                } else if let Some(flag) = normalized_bool(trimmed) {
                    self.maximize = flag;
                } else {
                    fail_default(&mut problems);
                }
            }
            "fullscreen" => {
                if let Ok(mode) = try_parse_fullscreen(value) {
                    self.fullscreen = mode;
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-title-font-family" => {
                let trimmed = strip_outer_quotes(value);
                self.window_title_font_family = if trimmed.is_empty() {
                    None
                } else {
                    Some(trimmed.to_string())
                };
            }
            "window-subtitle" => {
                if let Ok(mode) = try_parse_window_subtitle(value) {
                    self.window_subtitle = mode;
                } else {
                    fail_default(&mut problems);
                }
            }
            "window-inherit-font-size" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.window_inherit_font_size = true;
                } else if let Some(flag) = normalized_bool(trimmed) {
                    self.window_inherit_font_size = flag;
                } else {
                    fail_default(&mut problems);
                }
            }
            "initial-command" => {
                let trimmed = strip_outer_quotes(value);
                if trimmed.is_empty() {
                    self.initial_command = None;
                } else if let Some(spec) = parse_command_spec(trimmed) {
                    self.initial_command = Some(spec);
                } else {
                    fail_default(&mut problems);
                }
            }
            "title-report" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.title_report = false;
                } else if let Some(flag) = normalized_bool(trimmed) {
                    self.title_report = flag;
                } else {
                    fail_default(&mut problems);
                }
            }
            "vt-window-resize-allowed" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.vt_window_resize_allowed = false;
                } else if let Some(flag) = normalized_bool(trimmed) {
                    self.vt_window_resize_allowed = flag;
                } else {
                    fail_default(&mut problems);
                }
            }
            "wait-after-command" => {
                invalid_bool(&mut problems);
                self.wait_after_command = parse_bool(value, false);
            }
            "abnormal-command-exit-runtime" => {
                if let Some(runtime) = try_int(value) {
                    self.abnormal_command_exit_runtime = runtime.clamp(0, 600_000);
                } else {
                    fail_default(&mut problems);
                }
            }
            "desktop-notifications" => {
                invalid_bool(&mut problems);
                self.desktop_notifications = parse_bool(value, true);
            }
            "progress-style" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.progress_style = true;
                } else if let Some(flag) = normalized_bool(trimmed) {
                    self.progress_style = flag;
                } else {
                    fail_default(&mut problems);
                }
            }
            "bell-features" => {
                if let Some((system, audio, attention, title, border)) =
                    try_parse_bell_features(strip_outer_quotes(value))
                {
                    self.bell_system = system;
                    self.bell_audio = audio;
                    self.bell_attention = attention;
                    self.bell_title = title;
                    self.bell_border = border;
                } else {
                    problems.push(format!("invalid value \"{value}\" for \"bell-features\""));
                }
            }
            "bell-audio-path" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.bell_audio_path = None;
                } else if let Some((audio_path, _)) = parse_path_value(trimmed) {
                    if audio_path.is_empty() {
                        self.bell_audio_path = None;
                    } else {
                        let resolved = resolve_relative(base_directory, &audio_path);
                        self.bell_audio_path = Some(resolved);
                    }
                } else {
                    fail_default(&mut problems);
                }
            }
            "bell-audio-volume" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.bell_audio_volume = 0.5;
                } else if let Some(volume) = try_double(trimmed) {
                    if volume.is_nan() || volume.is_infinite() {
                        fail_default(&mut problems);
                    } else {
                        self.bell_audio_volume = volume.clamp(0.0, 1.0);
                    }
                } else {
                    fail_default(&mut problems);
                }
            }
            "notify-on-command-finish" => {
                let trimmed = value.trim().to_lowercase();
                if trimmed.is_empty() {
                    self.notify_on_command_finish = "never".to_string();
                } else if matches!(trimmed.as_str(), "never" | "unfocused" | "always") {
                    self.notify_on_command_finish = trimmed;
                } else {
                    problems.push(format!(
                        "invalid value \"{value}\" for \"notify-on-command-finish\": expected never, unfocused, or always"
                    ));
                }
            }
            "notify-on-command-finish-action" => {
                if let Some(action) = try_parse_notify_action(strip_outer_quotes(value)) {
                    self.notify_on_command_finish_action = action;
                } else {
                    problems.push(format!(
                        "invalid value \"{value}\" for \"notify-on-command-finish-action\": expected bell, notify or no- prefixed tokens"
                    ));
                }
            }
            "notify-on-command-finish-after" => {
                let trimmed = value.trim();
                if trimmed.is_empty() {
                    self.notify_on_command_finish_after = 5_000_000_000;
                } else if let Some(duration) = parse_duration(trimmed) {
                    self.notify_on_command_finish_after = duration;
                } else {
                    problems.push(format!(
                        "invalid duration \"{value}\" for \"notify-on-command-finish-after\""
                    ));
                }
            }
            "quick-terminal-position" => {
                let lower = value.trim().to_lowercase();
                if matches!(
                    lower.as_str(),
                    "top" | "bottom" | "left" | "right" | "center"
                ) {
                    self.quick_terminal_position = lower;
                } else {
                    fail_default(&mut problems);
                    self.quick_terminal_position = "top".to_string();
                }
            }
            "quick-terminal-size" => self.quick_terminal_size = value.to_string(),
            "quick-terminal-autohide" => {
                invalid_bool(&mut problems);
                self.quick_terminal_autohide = parse_bool(value, true);
            }
            _ => problems.push(format!("unknown configuration key \"{key}\"")),
        }

        if problems.is_empty() {
            None
        } else {
            Some(problems.join("; "))
        }
    }

    fn apply_env_entry(&mut self, raw: &str, problems: &mut Vec<String>) {
        if raw.is_empty() {
            self.env.clear();
            return;
        }
        let Some(equals) = raw.find('=') else {
            problems.push(format!(
                "invalid value \"{raw}\" for \"env\": expected KEY=VALUE"
            ));
            return;
        };
        let key = raw[..equals].trim();
        let value = raw[equals + 1..].trim();
        if key.is_empty() {
            problems.push(format!(
                "invalid value \"{raw}\" for \"env\": empty variable name"
            ));
            return;
        }
        if value.is_empty() {
            self.env.remove(key);
        } else {
            self.env.insert(key.to_string(), value.to_string());
        }
    }

    fn parse_theme_option(
        &mut self,
        value: &str,
        theme_directories: Option<&[String]>,
    ) -> Option<String> {
        let trimmed_value = strip_outer_quotes(value).trim();
        if trimmed_value.is_empty() {
            return None;
        }
        if trimmed_value.contains("light:") || trimmed_value.contains("dark:") {
            for part in trimmed_value.split(',') {
                let trimmed = part.trim();
                let lower = trimmed.to_lowercase();
                if let Some(rest) = lower.strip_prefix("light:") {
                    let _ = rest;
                    let name = trimmed[6..].trim();
                    if let Some(problem) = validate_absolute_theme_path(name) {
                        return Some(problem);
                    }
                    self.theme_light_name = name.to_string();
                } else if lower.starts_with("dark:") {
                    let name = trimmed[5..].trim();
                    if let Some(problem) = validate_absolute_theme_path(name) {
                        return Some(problem);
                    }
                    self.theme_dark_name = name.to_string();
                }
            }
            return None;
        }
        if let Some(problem) = validate_absolute_theme_path(trimmed_value) {
            return Some(problem);
        }
        if is_light_theme(trimmed_value, theme_directories) {
            self.theme_light_name = trimmed_value.to_string();
        } else {
            self.theme_dark_name = trimmed_value.to_string();
        }
        None
    }
}

fn is_all_ascii_digits(text: &str) -> bool {
    !text.is_empty() && text.chars().all(|ch| ch.is_ascii_digit())
}

fn try_parse_padding(value: &str) -> Option<(i32, i32)> {
    let parts: Vec<&str> = value.split(',').collect();
    if parts.is_empty() || parts.len() > 2 {
        return None;
    }
    let mut ints = Vec::with_capacity(parts.len());
    for part in parts {
        ints.push(part.trim().parse::<i32>().ok()?);
    }
    if ints.len() == 1 {
        let value = ints[0].max(0);
        Some((value, value))
    } else {
        Some((ints[0].max(0), ints[1].max(0)))
    }
}

fn validate_absolute_theme_path(name: &str) -> Option<String> {
    if name.is_empty() {
        return None;
    }
    if name.starts_with('/') || name.starts_with("~/") {
        let expanded = if name.starts_with("~/") {
            expand_tilde(name)
        } else {
            name.to_string()
        };
        let path = Path::new(&expanded);
        if !path.exists() {
            return Some(format!("failed to load theme from the path \"{name}\""));
        }
        if path.is_dir() {
            return Some(format!(
                "not reading theme from \"{name}\": it is not a regular file"
            ));
        }
        return None;
    }
    if name.contains('/') {
        return Some(format!(
            "theme \"{name}\" cannot include path separators unless it is an absolute path"
        ));
    }
    None
}

fn find_theme_file(name: &str, theme_directories: Option<&[String]>) -> Option<String> {
    if name.is_empty() {
        return None;
    }
    if name.starts_with('/') || name.starts_with("~/") {
        let expanded = if name.starts_with("~/") {
            expand_tilde(name)
        } else {
            name.to_string()
        };
        return if Path::new(&expanded).is_file() {
            Some(expanded)
        } else {
            None
        };
    }
    let dirs = theme_directories.unwrap_or(&[]);
    for dir in dirs {
        for candidate in [
            Path::new(dir).join("light").join(name),
            Path::new(dir).join("dark").join(name),
            Path::new(dir).join(name),
        ] {
            if candidate.is_file() {
                return Some(candidate.to_string_lossy().to_string());
            }
        }
    }
    None
}

fn is_light_theme(name: &str, theme_directories: Option<&[String]>) -> bool {
    let Some(file) = find_theme_file(name, theme_directories) else {
        return false;
    };
    let Ok(content) = std::fs::read_to_string(file) else {
        return false;
    };
    for raw in content.lines() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let Some(equals) = line.find('=') else {
            continue;
        };
        if equals == 0 {
            continue;
        }
        if !line[..equals].trim().eq_ignore_ascii_case("background") {
            continue;
        }
        let Some(background) = color::parse_color(line[equals + 1..].trim()) else {
            return false;
        };
        let luminance = 0.299 * (f64::from(background.r) / 255.0)
            + 0.587 * (f64::from(background.g) / 255.0)
            + 0.114 * (f64::from(background.b) / 255.0);
        return luminance > 0.5;
    }
    false
}

fn parse_custom_shader_path(value: &str, base_directory: &str) -> Option<String> {
    let mut body = value;
    let optional = if let Some(rest) = body.strip_prefix('?') {
        body = rest;
        true
    } else {
        false
    };
    body = strip_outer_quotes(body).trim();
    if body.is_empty() {
        return if optional { None } else { Some(String::new()) };
    }
    if body.starts_with("~/") {
        let home = std::env::var("HOME").unwrap_or_default();
        return Some(format!("{home}{}", &body[1..]));
    }
    if !body.starts_with('/') {
        return Some(resolve_relative(base_directory, body));
    }
    Some(body.to_string())
}

fn try_parse_palette_entry(value: &str) -> Option<(i32, color::Rgb)> {
    let trimmed = value.trim();
    let equals = trimmed.find('=')?;
    let left = trimmed[..equals].trim();
    let right = trimmed[equals + 1..].trim();
    let index = left.parse::<i32>().ok()?;
    if !(0..256).contains(&index) {
        return None;
    }
    let color = color::parse_color(right)?;
    Some((index, color))
}
