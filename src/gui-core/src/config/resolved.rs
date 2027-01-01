//! Typed config resolution (`Config.cs` "resolution" section).
//!
//! Turns the raw `key = value` document into the typed [`ResolvedConfig`].
//! Everything the C# `Resolve()` reads from the process (culture, system
//! appearance, home directory, config directory, profiles, named theme files)
//! is injected through [`ResolveHost`] so the same core serves both frontends
//! and stays testable without an OS.

use super::config_syntax::{ConfigDiagnostic, DiagnosticSeverity, RawConfig};
use super::values::{
    normalize_confirm_close, normalize_image_fit, normalize_image_position, normalize_middle_click,
    normalize_notify_mode, normalize_right_click, normalize_shell_integration,
    normalize_shift_capture, parse_bell_features, parse_codepoint_maps, parse_copy_on_select,
    parse_duration, parse_environment, parse_families, parse_font_codepoint_maps,
    parse_font_features, parse_fullscreen, parse_key_remaps, parse_language,
    parse_notify_action, parse_program_status_notify, parse_scroll_multiplier,
    parse_scroll_to_bottom, parse_search_color, parse_shader_animation, parse_synthetic_style,
    parse_variations, parse_window_backdrop, parse_xt_checksum_extension, try_parse_adjust,
    try_parse_bool, try_parse_color, is_simplified_chinese,
    BellFeatures, CodepointMap, FontCodepointMap, FontVariation, Language, MetricAdjust,
    SearchColor, SyntheticStyle,
};
use crate::input::key_remap::KeyRemap;
use crate::termio::shell_plan::ShellIntegrationFeatures;
use crate::theme::color::{ColorPaletteMask, Rgb};
#[cfg(feature = "vt")]
use crate::theme::color::palette_generate;
use crate::theme::color_report;
use crate::theme::theme::{design_palette, is_light_background, TerminalTheme};
use std::time::Duration;

pub const LIGHT_THEME_NAME: &str = "Gui Light";
pub const DARK_THEME_NAME: &str = "Gui Dark";
pub const DEFAULT_THEME: &str = "light:Gui Light,dark:Gui Dark";
pub const MIN_FONT_SIZE_POINTS: f32 = 4.5;
pub const MAX_FONT_SIZE_POINTS: f32 = 72.0;
pub const DEFAULT_SELECTION_WORD_CHARS: &str = "\t'\"│`|:;,()[]{}<>$";

/// One named way to start a shell (mirrors `Gui.Term.TerminalProfile`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TerminalProfile {
    pub name: String,
    pub command: String,
    pub working_directory: String,
    pub administrator: bool,
    pub id: String,
}

/// Host inputs for [`resolve`]: everything `Resolve()` used to read from the
/// process or the filesystem.
pub struct ResolveHost<'a> {
    /// `CultureInfo.CurrentUICulture.Name`, used when "language" is unset.
    pub culture_name: Option<&'a str>,
    /// `SystemAppearance.UsesLightTheme()`, used when "window-theme" is system.
    pub system_light_theme: bool,
    /// The user profile directory: "~" expansion and the working-directory default.
    pub home_dir: &'a str,
    /// Directory of the config file, for relative path resolution.
    pub config_directory: &'a str,
    /// Profiles already loaded by the host (`TerminalProfiles.Load`).
    pub profiles: Vec<TerminalProfile>,
    /// Named theme lookup (`TerminalThemes.Load`); `None` falls back to design themes.
    pub theme_loader: Option<&'a dyn Fn(&str) -> Option<TerminalTheme>>,
}

impl Default for ResolveHost<'_> {
    fn default() -> Self {
        ResolveHost {
            culture_name: None,
            system_light_theme: false,
            home_dir: "",
            config_directory: "",
            profiles: Vec::new(),
            theme_loader: None,
        }
    }
}

/// The resolved typed configuration (the fields `Resolve()` populates).
#[derive(Debug, Clone)]
pub struct ResolvedConfig {
    pub command: String,
    pub language: Language,
    pub initial_command: String,
    pub working_directory: String,
    pub profiles: Vec<TerminalProfile>,
    pub window_title: String,
    pub maximize: bool,
    pub fullscreen: bool,

    pub font_families: Vec<String>,
    pub font_families_bold: Vec<String>,
    pub font_families_italic: Vec<String>,
    pub font_families_bold_italic: Vec<String>,
    pub font_family: String,
    pub font_family_bold: String,
    pub font_family_italic: String,
    pub font_family_bold_italic: String,
    pub font_style_name: String,
    pub font_style_bold: String,
    pub font_style_italic: String,
    pub font_style_bold_italic: String,
    pub font_features: Vec<String>,
    pub font_codepoint_map: Vec<FontCodepointMap>,
    pub font_variations: Vec<FontVariation>,
    pub font_variations_bold: Vec<FontVariation>,
    pub font_variations_italic: Vec<FontVariation>,
    pub font_variations_bold_italic: Vec<FontVariation>,
    pub synthetic: SyntheticStyle,
    pub font_shaping_break: bool,
    pub font_size: f32,
    pub unfocused_split_opacity: f32,
    pub has_unfocused_split_fill: bool,
    pub unfocused_split_fill: Rgb,

    pub cell_width_adjust: MetricAdjust,
    pub cell_height_adjust: MetricAdjust,
    pub font_baseline_adjust: MetricAdjust,
    pub underline_position_adjust: MetricAdjust,
    pub underline_thickness_adjust: MetricAdjust,
    pub strikethrough_position_adjust: MetricAdjust,
    pub strikethrough_thickness_adjust: MetricAdjust,
    pub overline_position_adjust: MetricAdjust,
    pub overline_thickness_adjust: MetricAdjust,
    pub cursor_thickness_adjust: MetricAdjust,
    pub cursor_height_adjust: MetricAdjust,
    pub icon_height_adjust: MetricAdjust,
    pub box_thickness_adjust: MetricAdjust,

    pub background_image: String,
    pub background_opacity: f32,
    pub background_opacity_cells: bool,
    pub window_background_opacity: f32,
    pub window_backdrop: String,
    pub background_image_opacity: f32,
    pub background_image_position: String,
    pub background_image_fit: String,
    pub background_image_repeat: bool,

    pub has_bold_color: bool,
    pub bold_color: Rgb,
    pub faint_opacity: f32,
    pub minimum_contrast: f32,
    pub has_selection_background: bool,
    pub selection_background: Rgb,
    pub has_selection_foreground: bool,
    pub selection_foreground: Rgb,
    pub search_foreground: SearchColor,
    pub search_background: SearchColor,
    pub search_selected_foreground: SearchColor,
    pub search_selected_background: SearchColor,
    pub has_cursor_text: bool,
    pub cursor_text: Rgb,
    pub cursor_opacity: f32,

    pub cursor_style: String,
    pub cursor_blink: Option<bool>,

    pub padding_left: i32,
    pub padding_top: i32,
    pub padding_right: i32,
    pub padding_bottom: i32,
    pub mouse_scroll_multiplier: f32,
    pub focus_follows_mouse: bool,

    pub copy_on_select: bool,
    pub right_click_action: String,
    pub middle_click_action: String,
    pub mouse_reporting: bool,
    pub mouse_shift_capture: String,
    pub mouse_hide_while_typing: bool,
    pub scroll_to_bottom_keystroke: bool,
    pub scroll_to_bottom_output: bool,
    pub link_url: bool,
    pub link_osc8: bool,
    pub link_previews: String,
    pub clipboard_trim_trailing_spaces: bool,
    pub clipboard_read: String,
    pub clipboard_write: String,
    pub clipboard_write_limit_bytes: u64,
    pub selection_clear_on_copy: bool,
    pub selection_clear_on_typing: bool,
    pub selection_word_chars: String,
    pub clipboard_codepoint_map: Vec<CodepointMap>,

    pub title_report: bool,
    pub enquiry_response: String,
    pub osc_color_report_format: String,
    pub vt_kam_allowed: bool,
    pub vt_window_resize_allowed: bool,
    pub xt_checksum_extension: u8,
    pub xt_checksum_report: bool,

    pub paste_protection: bool,
    pub paste_bracketed_safe: bool,
    pub click_repeat_interval: i32,
    pub confirm_close_surface: String,
    pub title_font_family: String,
    pub padding_balance: bool,

    pub window_width: i32,
    pub window_height: i32,
    pub has_window_position: bool,
    pub window_position_x: i32,
    pub window_position_y: i32,
    pub window_save_state: String,

    pub quick_terminal_position: String,
    pub quick_terminal_size: String,
    pub quick_terminal_screen: String,
    pub quick_terminal_autohide: bool,
    pub quick_terminal_animation_duration: f64,

    pub bell: BellFeatures,
    pub bell_audio_path: String,
    pub bell_audio_volume: f32,

    pub extra_environment: Vec<(String, String)>,
    pub input: String,
    pub key_remaps: Vec<KeyRemap>,
    pub wait_after_command: bool,
    pub abnormal_command_exit_runtime: i32,
    pub term_variable: String,
    pub shell_integration: String,
    pub shell_features: ShellIntegrationFeatures,
    pub notify_on_command_finish: String,
    pub notify_on_command_finish_bell: bool,
    pub notify_on_command_finish_toast: bool,
    pub notify_on_command_finish_after: Duration,
    pub notify_on_program_block: bool,
    pub notify_on_program_done: bool,
    pub notify_on_program_fail: bool,
    pub progress_style: bool,
    pub desktop_notifications: bool,

    pub tab_position: String,
    pub new_tab_position: String,
    pub new_tab_profile: String,
    pub show_tab_bar: bool,
    pub tab_inherit_working_directory: bool,
    pub window_inherit_working_directory: bool,
    pub split_inherit_working_directory: bool,
    pub inherit_font_size: bool,
    pub has_split_divider_color: bool,
    pub split_divider_color: Rgb,
    pub drag_handle: String,
    pub pane_header: String,
    pub compact: bool,
    pub sidebar_width_left: f64,
    pub sidebar_width_right: f64,
    pub scrollback_limit: u64,
    pub scrollback_limit_lines: u64,
    pub image_storage_limit: u32,
    pub custom_shaders: Vec<String>,
    pub custom_shader_animation: String,
    pub scrollbar: String,
    pub debug_tap: bool,
    pub crash_dumps: bool,
    pub auto_update: String,
    pub auto_update_channel: String,

    pub window_theme_mode: String,
    pub window_light: bool,
    pub theme_light_name: String,
    pub theme_dark_name: String,
    pub theme_value: String,
    pub terminal_theme: TerminalTheme,
    pub light_theme: bool,
    pub theme_mode: String,

    /// Diagnostics produced during resolution (shell-integration notices,
    /// key-remap warnings, missing shader files).
    pub diagnostics: Vec<ConfigDiagnostic>,
}

// ---------------------------------------------------------------------------
// RawConfig typed access (Config.cs "typed access" section)
// ---------------------------------------------------------------------------

fn parse_f32_csharp(text: &str) -> Option<f32> {
    let value: f32 = text.trim().parse().ok()?;
    if value.is_finite() {
        Some(value)
    } else {
        None
    }
}

fn parse_f64_csharp(text: &str) -> Option<f64> {
    let value: f64 = text.trim().parse().ok()?;
    if value.is_finite() {
        Some(value)
    } else {
        None
    }
}

impl RawConfig {
    fn get_bool(&self, key: &str, fallback: bool) -> bool {
        self.last(key).and_then(try_parse_bool).unwrap_or(fallback)
    }

    fn try_get_bool(&self, key: &str) -> Option<bool> {
        self.last(key).and_then(try_parse_bool)
    }

    fn get_int(&self, key: &str, fallback: i32) -> i32 {
        self.try_get_int(key).unwrap_or(fallback)
    }

    fn try_get_int(&self, key: &str) -> Option<i32> {
        self.last(key).and_then(|v| v.trim().parse::<i32>().ok())
    }

    fn get_float(&self, key: &str, fallback: f32) -> f32 {
        self.last(key).and_then(parse_f32_csharp).unwrap_or(fallback)
    }

    fn try_get_color(&self, key: &str) -> Option<Rgb> {
        self.last(key).and_then(try_parse_color)
    }

    fn get_adjust(&self, key: &str) -> MetricAdjust {
        self.last(key)
            .and_then(try_parse_adjust)
            .unwrap_or(MetricAdjust { is_percent: false, amount: 0.0 })
    }
}

// ---------------------------------------------------------------------------
// Small resolve helpers (Config.cs bottom section)
// ---------------------------------------------------------------------------

/// `TryParseCount`: a bare integer with optional 0x / 0o / 0b prefix; unit
/// suffixes are rejected.
pub fn try_parse_count(value: &str) -> Option<u64> {
    let mut text = value.trim();
    if text.is_empty() {
        return None;
    }
    let mut radix: u32 = 10;
    if text.len() > 2 && text.starts_with('0') {
        radix = match text.as_bytes()[1].to_ascii_lowercase() {
            b'x' => 16,
            b'o' => 8,
            b'b' => 2,
            _ => 10,
        };
        if radix != 10 {
            text = &text[2..];
        }
    }
    if text.is_empty() {
        return None;
    }
    let mut count: u64 = 0;
    for c in text.chars() {
        let digit: i32 = match c {
            '0'..='9' => (c as i32) - ('0' as i32),
            'a'..='f' => (c as i32) - ('a' as i32) + 10,
            'A'..='F' => (c as i32) - ('A' as i32) + 10,
            _ => -1,
        };
        if digit < 0 || digit as u32 >= radix {
            return None;
        }
        let digit = digit as u64;
        if count > (u64::MAX - digit) / radix as u64 {
            return None;
        }
        count = count * radix as u64 + digit;
    }
    Some(count)
}

/// `ParseLimit`: "unlimited" is `u64::MAX`; otherwise a count; unparsable
/// values keep the fallback.
pub fn parse_limit(value: Option<&str>, fallback: u64) -> u64 {
    let value = match value {
        Some(value) if !value.trim().is_empty() => value,
        _ => return fallback,
    };
    if value.trim().eq_ignore_ascii_case("unlimited") {
        return u64::MAX;
    }
    try_parse_count(value).unwrap_or(fallback)
}

/// `ResolvePadding`: one count for both sides or "first,second".
fn resolve_padding(value: Option<&str>, first: &mut i32, second: &mut i32) {
    let value = match value {
        Some(value) if !value.trim().is_empty() => value,
        _ => return,
    };
    let mut parts = value.split(',');
    let Some(first_text) = parts.next() else { return };
    let parse_padding = |text: &str| -> Option<i32> {
        let v: i32 = text.trim().parse().ok()?;
        if v >= 0 { Some(v) } else { None }
    };
    let Some(a) = parse_padding(first_text) else { return };
    let b = match parts.next() {
        Some(second_text) => match parse_padding(second_text) {
            Some(b) => b,
            None => return,
        },
        None => a,
    };
    *first = a;
    *second = b;
}

/// `ParseClipboardAccess`: ask / allow / deny; anything unknown keeps the
/// fallback so a typo cannot widen access.
fn parse_clipboard_access(value: Option<&str>, fallback: &str) -> String {
    let text = value.unwrap_or("").trim().to_lowercase();
    match text.as_str() {
        "allow" | "deny" | "ask" => text,
        _ => fallback.to_owned(),
    }
}

/// `ParseSeconds`: a duration in seconds clamped to 5, fallback when
/// unparsable or negative.
fn parse_seconds(value: Option<&str>, fallback: f64) -> f64 {
    let Some(seconds) = value.and_then(parse_f64_csharp) else {
        return fallback;
    };
    if seconds.is_nan() || seconds < 0.0 {
        return fallback;
    }
    seconds.min(5.0)
}

/// `ParseSidebarWidth`: usable range 120..=480; out-of-range keeps the default.
fn parse_sidebar_width(value: Option<&str>, fallback: f64) -> f64 {
    match value.and_then(parse_f64_csharp) {
        Some(width) if (120.0..=480.0).contains(&width) => width,
        _ => fallback,
    }
}

/// `QuickTerminalGeometry.NormalizePosition`: bottom/left/right/center, else top.
fn normalize_quick_terminal_position(value: Option<&str>) -> &'static str {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("bottom") => "bottom",
        Some("left") => "left",
        Some("right") => "right",
        Some("center") => "center",
        _ => "top",
    }
}

// ---------------------------------------------------------------------------
// Path resolution (ResolvePath / ResolveImagePath / ResolveShaderPath / ResolveShaders)
// ---------------------------------------------------------------------------

pub(crate) fn is_rooted(path: &str) -> bool {
    let bytes = path.as_bytes();
    if bytes.is_empty() {
        return false;
    }
    if bytes[0] == b'/' || bytes[0] == b'\\' {
        return true;
    }
    bytes.len() >= 2 && bytes[1] == b':'
}

/// Lexical full-path normalization (approximates `Path.GetFullPath` without
/// touching the filesystem: collapses `.` and `..` segments).
pub(crate) fn lexical_full_path(path: &str) -> String {
    let unified = path.replace('\\', "/");
    let prefix = if let Some(rest) = unified.strip_prefix("//") {
        // UNC: //server/share
        let mut parts = rest.split('/');
        let server = parts.next().unwrap_or("");
        let share = parts.next().unwrap_or("");
        format!("//{server}/{share}")
    } else if unified.len() >= 2 && unified.as_bytes()[1] == b':' {
        unified[..2].to_owned()
    } else if unified.starts_with('/') {
        "/".to_owned()
    } else {
        String::new()
    };
    let skip = prefix.len();
    let mut segments: Vec<&str> = Vec::new();
    for segment in unified[skip..].split('/') {
        match segment {
            "" | "." => {}
            ".." => {
                segments.pop();
            }
            other => segments.push(other),
        }
    }
    let joined = segments.join("/");
    if prefix.is_empty() {
        joined
    } else if prefix == "/" {
        format!("/{joined}")
    } else {
        format!("{prefix}/{joined}")
    }
}

/// `ResolvePath`: expands "~" and makes a relative path absolute against
/// `directory`. Returns an empty string when the value cannot be turned into
/// a path.
pub(crate) fn resolve_path(value: &str, directory: &str, home: &str) -> String {
    let mut path = value.trim().to_owned();
    if path.is_empty() {
        return String::new();
    }
    if path.len() > 1 && path.starts_with('~') && matches!(path.as_bytes()[1], b'\\' | b'/') {
        path = if home.is_empty() {
            path[2..].to_owned()
        } else {
            format!("{home}/{}", &path[2..])
        };
    }
    if !is_rooted(&path) && !directory.is_empty() {
        path = format!("{directory}/{path}");
    }
    lexical_full_path(&path)
}

fn resolve_image_path(value: &str, host: &ResolveHost<'_>) -> String {
    resolve_path(value, host.config_directory, host.home_dir)
}

/// `ResolveShaders`: a leading "?" makes a missing file optional; any other
/// missing file is reported so a typo is visible in the diagnostics.
fn resolve_shaders(
    values: &[String],
    host: &ResolveHost<'_>,
    diagnostics: &mut Vec<ConfigDiagnostic>,
) -> Vec<String> {
    let mut paths = Vec::new();
    for raw in values {
        let mut entry = raw.trim();
        let optional = entry.starts_with('?');
        if optional {
            entry = &entry[1..];
        }
        if entry.is_empty() {
            continue;
        }
        let path = if is_rooted(entry) {
            entry.to_owned()
        } else {
            resolve_image_path(entry, host)
        };
        if path.is_empty() {
            continue;
        }
        if !std::path::Path::new(&path).exists() {
            if !optional {
                diagnostics.push(ConfigDiagnostic {
                    line: 0,
                    severity: DiagnosticSeverity::Notice,
                    key: "custom-shader".to_owned(),
                    message: format!("file not found: {path}"),
                });
            }
            continue;
        }
        paths.push(path);
    }
    paths
}

// ---------------------------------------------------------------------------
// Theme resolution (ResolveWindowTheme / ResolveTheme / ResolveThemeFor)
// ---------------------------------------------------------------------------

/// `ParseThemeValue`: splits "light:X,dark:Y"; an unprefixed entry applies to
/// both sides.
pub fn parse_theme_value(raw: &str) -> (Option<String>, Option<String>) {
    let mut light: Option<String> = None;
    let mut dark: Option<String> = None;
    for part in raw.split(',') {
        let entry = part.trim();
        if entry.is_empty() {
            continue;
        }
        let lower = entry.to_lowercase();
        if lower.starts_with("light:") {
            let name = entry[6..].trim();
            if !name.is_empty() {
                light = Some(name.to_owned());
            }
        } else if lower.starts_with("dark:") {
            let name = entry[5..].trim();
            if !name.is_empty() {
                dark = Some(name.to_owned());
            }
        } else {
            light = Some(entry.to_owned());
            dark = Some(entry.to_owned());
        }
    }
    (light, dark)
}

/// `ResolveThemeFor`: builds a palette from one theme name and layers the
/// explicit background/foreground/cursor/palette keys on top, like Ghostty's
/// precedence.
fn resolve_theme_for(
    raw: &RawConfig,
    name: &str,
    window_light: bool,
    host: &ResolveHost<'_>,
    light: &mut bool,
    canonical: &mut String,
) -> TerminalTheme {
    let name = name.trim();
    *canonical = name.to_owned();
    let key = name.to_lowercase();
    let design_light = key == "light" || key == "gui light";
    let design_dark = key == "dark" || key == "gui dark";
    *light = design_light;

    let mut theme;
    if !name.is_empty() && !design_light && !design_dark {
        match host.theme_loader.and_then(|loader| loader(name)) {
            Some(loaded) => {
                *light = is_light_background(loaded.background);
                theme = loaded;
            }
            None => {
                // Unknown name: the design palette for this appearance is the fallback.
                *canonical = if window_light { LIGHT_THEME_NAME } else { DARK_THEME_NAME }.to_owned();
                *light = window_light;
                theme = TerminalTheme::create_design(*light);
            }
        }
    } else {
        if design_light {
            *canonical = LIGHT_THEME_NAME.to_owned();
        } else if design_dark {
            *canonical = DARK_THEME_NAME.to_owned();
        }
        theme = TerminalTheme::create_design(*light);
    }

    let have_background = raw.try_get_color("background");
    let have_foreground = raw.try_get_color("foreground");
    let have_cursor = raw.try_get_color("cursor-color");
    let palette_entries = raw.all("palette");

    if have_background.is_none()
        && have_foreground.is_none()
        && have_cursor.is_none()
        && palette_entries.is_empty()
    {
        return theme;
    }

    let mut palette: [Rgb; 256] = if theme.design {
        design_palette(*light)
    } else {
        theme.palette
    };
    let background = have_background.unwrap_or(theme.background);
    let foreground = have_foreground.unwrap_or(theme.foreground);
    if let Some(cursor) = have_cursor {
        theme.cursor_set = true;
        theme.cursor = cursor;
    }

    let mut mask = ColorPaletteMask::new();
    for entry in palette_entries {
        let Some(split) = entry.find('=') else { continue };
        let index: i32 = match entry[..split].trim().parse() {
            Ok(index) => index,
            Err(_) => continue,
        };
        if !(0..=255).contains(&index) {
            continue;
        }
        let Some(color) = try_parse_color(&entry[split + 1..]) else { continue };
        palette[index as usize] = color;
        mask.set(index as usize);
    }

    // palette-generate fills 16-255 from the base 16; without it the configured
    // entries are used verbatim and every other slot keeps its previous value.
    if raw.get_bool("palette-generate", false) {
        #[cfg(feature = "vt")]
        {
            let generated = palette_generate(
                &palette,
                Some(&mask),
                background,
                foreground,
                raw.get_bool("palette-harmonious", false),
            );
            theme.palette = generated;
        }
        #[cfg(not(feature = "vt"))]
        {
            // Without the vt feature the native palette generator is unavailable;
            // keep the explicit palette verbatim.
            let _ = &mask;
            theme.palette = palette;
        }
    } else {
        theme.palette = palette;
    }

    theme.background = background;
    theme.foreground = foreground;
    theme.custom = true;
    theme.design = false;
    *light = is_light_background(background);
    theme
}

// ---------------------------------------------------------------------------
// Resolve
// ---------------------------------------------------------------------------

fn clamp_f32(value: f32, min: f32, max: f32) -> f32 {
    value.clamp(min, max)
}

impl ResolvedConfig {
    /// `FontSizeDip`: "font-size" is in points like Ghostty and WezTerm;
    /// 1pt = 96/72 DIP, independent of the display DPI.
    pub fn font_size_dip(&self) -> f32 {
        self.font_size * (96.0 / 72.0)
    }

    /// `IsAbnormalExit`: the process ran shorter than the threshold and did
    /// not exit cleanly. A process we killed reports no code (-1) and is not
    /// judged; like Ghostty on Linux, the code has to be non-zero.
    pub fn is_abnormal_exit(&self, exit_code: i32, runtime: Duration) -> bool {
        if self.abnormal_command_exit_runtime <= 0 {
            return false;
        }
        if exit_code == 0 || exit_code == -1 {
            return false;
        }
        runtime < Duration::from_millis(self.abnormal_command_exit_runtime as u64)
    }

    /// `VariationsFor`: a bold/italic face with no axes of its own inherits
    /// "font-variation", which is Ghostty's documented fallback.
    pub fn variations_for(&self, bold: bool, italic: bool) -> &[FontVariation] {
        let specific = match (bold, italic) {
            (true, false) => &self.font_variations_bold,
            (false, true) => &self.font_variations_italic,
            (true, true) => &self.font_variations_bold_italic,
            (false, false) => return &self.font_variations,
        };
        if !specific.is_empty() {
            return specific;
        }
        &self.font_variations
    }
}

/// `PaddingDips`: converts a window-padding value from Ghostty's points into
/// the DIPs the layout works in — `floor(points * dpi / 72) / scale`, where
/// `dpi = 96 * scale`.
pub fn padding_dips(points: i32, scale: f64) -> f64 {
    let scale = if scale <= 0.0 { 1.0 } else { scale };
    let dpi = 96.0 * scale;
    (points as f64 * dpi / 72.0).floor() / scale
}

/// Resolves the typed configuration from the raw values, mirroring
/// `Config.Resolve()`. Diagnostics produced during resolution (notices for
/// shell-integration names, key-remap warnings, missing shader files) are
/// returned in [`ResolvedConfig::diagnostics`].
pub fn resolve(raw: &RawConfig, host: &ResolveHost<'_>) -> ResolvedConfig {
    let mut diagnostics: Vec<ConfigDiagnostic> = Vec::new();

    let last = |key: &str| raw.last(key);

    let command = last("command").unwrap_or("").to_owned();
    // An unset option follows the system language; an explicit value this build
    // does not ship falls back to English. A rejected value never reaches the
    // values map, so it is tracked separately via the recorded warning.
    let language_rejected = raw
        .diagnostics()
        .iter()
        .any(|d| d.key == "language" && d.severity == DiagnosticSeverity::Warning);
    let language = match last("language") {
        Some(language) => parse_language(Some(language)).unwrap_or(Language::English),
        None => {
            if language_rejected {
                Language::English
            } else if is_simplified_chinese(host.culture_name) {
                Language::Chinese
            } else {
                Language::English
            }
        }
    };
    let initial_command = last("initial-command").unwrap_or("").to_owned();
    let working_directory = last("working-directory").unwrap_or("").to_owned();
    let profiles = host.profiles.clone();
    let window_title = last("title").unwrap_or("").to_owned();
    let maximize = raw.get_bool("maximize", false);
    let fullscreen = parse_fullscreen(last("fullscreen"));

    // "font-family" is repeatable: the first entry is the primary face and
    // every following entry is a fallback.
    let font_families = parse_families(raw.all("font-family"));
    let font_families_bold = parse_families(raw.all("font-family-bold"));
    let font_families_italic = parse_families(raw.all("font-family-italic"));
    let font_families_bold_italic = parse_families(raw.all("font-family-bold-italic"));
    let font_family = font_families.first().cloned().unwrap_or_default();
    let font_family_bold = font_families_bold.first().cloned().unwrap_or_default();
    let font_family_italic = font_families_italic.first().cloned().unwrap_or_default();
    let font_family_bold_italic = font_families_bold_italic.first().cloned().unwrap_or_default();
    let font_style_name = last("font-style").unwrap_or("").to_owned();
    let font_style_bold = last("font-style-bold").unwrap_or("").to_owned();
    let font_style_italic = last("font-style-italic").unwrap_or("").to_owned();
    let font_style_bold_italic = last("font-style-bold-italic").unwrap_or("").to_owned();
    let font_features = parse_font_features(raw.all("font-feature").iter());
    let font_codepoint_map = parse_font_codepoint_maps(raw.all("font-codepoint-map"));
    let font_variations = parse_variations(raw.all("font-variation"));
    let font_variations_bold = parse_variations(raw.all("font-variation-bold"));
    let font_variations_italic = parse_variations(raw.all("font-variation-italic"));
    let font_variations_bold_italic = parse_variations(raw.all("font-variation-bold-italic"));
    let synthetic = parse_synthetic_style(raw.all("font-synthetic-style"));

    // Ghostty breaks shaping runs at the cursor by default; "no-cursor" turns
    // that off so ligatures keep forming across the cell the cursor is on.
    let shaping_break = last("font-shaping-break").unwrap_or("").to_lowercase();
    let font_shaping_break = !shaping_break.contains("no-cursor");

    let font_size = clamp_f32(raw.get_float("font-size", 12.0), MIN_FONT_SIZE_POINTS, MAX_FONT_SIZE_POINTS);
    let unfocused_split_opacity = clamp_f32(raw.get_float("unfocused-split-opacity", 0.7), 0.15, 1.0);
    let unfocused_split_fill = raw.try_get_color("unfocused-split-fill");
    let (has_unfocused_split_fill, unfocused_split_fill) =
        (unfocused_split_fill.is_some(), unfocused_split_fill.unwrap_or_default());

    let cell_width_adjust = raw.get_adjust("adjust-cell-width");
    let cell_height_adjust = raw.get_adjust("adjust-cell-height");
    let font_baseline_adjust = raw.get_adjust("adjust-font-baseline");
    let underline_position_adjust = raw.get_adjust("adjust-underline-position");
    let underline_thickness_adjust = raw.get_adjust("adjust-underline-thickness");
    let strikethrough_position_adjust = raw.get_adjust("adjust-strikethrough-position");
    let strikethrough_thickness_adjust = raw.get_adjust("adjust-strikethrough-thickness");
    let overline_position_adjust = raw.get_adjust("adjust-overline-position");
    let overline_thickness_adjust = raw.get_adjust("adjust-overline-thickness");
    let cursor_thickness_adjust = raw.get_adjust("adjust-cursor-thickness");
    let cursor_height_adjust = raw.get_adjust("adjust-cursor-height");
    let icon_height_adjust = raw.get_adjust("adjust-icon-height");
    let box_thickness_adjust = raw.get_adjust("adjust-box-thickness");

    let background_image = resolve_image_path(last("background-image").unwrap_or(""), host);
    let background_opacity = clamp_f32(raw.get_float("background-opacity", 1.0), 0.0, 1.0);
    let background_opacity_cells = raw.get_bool("background-opacity-cells", false);
    let window_background_opacity = clamp_f32(raw.get_float("window-background-opacity", 1.0), 0.0, 1.0);
    let window_backdrop = parse_window_backdrop(last("window-backdrop")).to_owned();
    let background_image_opacity = clamp_f32(raw.get_float("background-image-opacity", 1.0), 0.0, 1.0);
    let background_image_position = normalize_image_position(last("background-image-position")).to_owned();
    let background_image_fit = normalize_image_fit(last("background-image-fit")).to_owned();
    let background_image_repeat = raw.get_bool("background-image-repeat", false);

    let bold_color = raw.try_get_color("bold-color");
    let (has_bold_color, bold_color) = (bold_color.is_some(), bold_color.unwrap_or_default());
    let faint_opacity = clamp_f32(raw.get_float("faint-opacity", 0.5), 0.0, 1.0);
    let minimum_contrast = clamp_f32(raw.get_float("minimum-contrast", 1.0), 1.0, 21.0);
    let selection_background = raw.try_get_color("selection-background");
    let (has_selection_background, selection_background) =
        (selection_background.is_some(), selection_background.unwrap_or_default());
    let selection_foreground = raw.try_get_color("selection-foreground");
    let (has_selection_foreground, selection_foreground) =
        (selection_foreground.is_some(), selection_foreground.unwrap_or_default());
    let search_foreground = parse_search_color(last("search-foreground"));
    let search_background = parse_search_color(last("search-background"));
    let search_selected_foreground = parse_search_color(last("search-selected-foreground"));
    let search_selected_background = parse_search_color(last("search-selected-background"));
    let cursor_text = raw.try_get_color("cursor-text");
    let (has_cursor_text, cursor_text) = (cursor_text.is_some(), cursor_text.unwrap_or_default());
    let cursor_opacity = clamp_f32(raw.get_float("cursor-opacity", 1.0), 0.0, 1.0);

    let cursor_style = match last("cursor-style").unwrap_or("").to_lowercase().as_str() {
        "block" => "block",
        "bar" => "bar",
        "underline" => "underline",
        "block_hollow" => "block_hollow",
        _ => "",
    }
    .to_owned();
    let mut cursor_blink: Option<bool> = Some(false);
    if let Some(blink) = raw.try_get_bool("cursor-style-blink") {
        cursor_blink = Some(blink);
    }

    let mut padding_left = 2;
    let mut padding_right = 2;
    resolve_padding(last("window-padding-x"), &mut padding_left, &mut padding_right);
    let mut padding_top = 2;
    let mut padding_bottom = 2;
    resolve_padding(last("window-padding-y"), &mut padding_top, &mut padding_bottom);
    let mouse_scroll_multiplier = clamp_f32(parse_scroll_multiplier(last("mouse-scroll-multiplier")), 0.01, 10000.0);
    let focus_follows_mouse = raw.get_bool("focus-follows-mouse", false);

    let copy_on_select = parse_copy_on_select(last("copy-on-select"));
    let right_click_action = normalize_right_click(last("right-click-action")).to_owned();
    let middle_click_action = normalize_middle_click(last("middle-click-action")).to_owned();
    let mouse_reporting = raw.get_bool("mouse-reporting", true);
    let mouse_shift_capture = normalize_shift_capture(last("mouse-shift-capture")).to_owned();
    let mouse_hide_while_typing = raw.get_bool("mouse-hide-while-typing", false);
    let (scroll_to_bottom_keystroke, scroll_to_bottom_output) = parse_scroll_to_bottom(last("scroll-to-bottom"));
    let link_url = raw.get_bool("link-url", true);
    let link_osc8 = raw.get_bool("link-osc8", true);
    let link_previews = match last("link-previews").unwrap_or("").trim().to_lowercase().as_str() {
        "false" => "false",
        "osc8" => "osc8",
        _ => "true",
    }
    .to_owned();
    let clipboard_trim_trailing_spaces = raw.get_bool("clipboard-trim-trailing-spaces", true);
    let clipboard_read = parse_clipboard_access(last("clipboard-read"), "ask");
    let clipboard_write = parse_clipboard_access(last("clipboard-write"), "allow");
    let clipboard_write_limit_bytes = parse_limit(last("clipboard-write-limit-bytes"), 64 * 1024 * 1024);
    let selection_clear_on_copy = raw.get_bool("selection-clear-on-copy", false);
    let selection_clear_on_typing = raw.get_bool("selection-clear-on-typing", true);
    let title_report = raw.get_bool("title-report", false);
    let enquiry_response = last("enquiry-response").unwrap_or("").to_owned();
    let osc_color_report_format = color_report::normalize(last("osc-color-report-format").unwrap_or(""));
    let vt_kam_allowed = raw.get_bool("vt-kam-allowed", false);
    let vt_window_resize_allowed = raw.get_bool("vt-window-resize-allowed", false);
    let xt_checksum_extension = parse_xt_checksum_extension(last("vt-xt-checksum-extension"));
    let xt_checksum_report = raw.get_bool("vt-xt-checksum-report", false);
    let selection_word_chars = last("selection-word-chars").unwrap_or(DEFAULT_SELECTION_WORD_CHARS).to_owned();
    let clipboard_codepoint_map = parse_codepoint_maps(raw.all("clipboard-codepoint-map"));
    let paste_protection = raw.get_bool("clipboard-paste-protection", true);
    let paste_bracketed_safe = raw.get_bool("clipboard-paste-bracketed-safe", true);
    let click_repeat_interval = raw.get_int("click-repeat-interval", 0).clamp(0, 10000);
    let confirm_close_surface = normalize_confirm_close(last("confirm-close-surface")).to_owned();

    let title_font_family = last("window-title-font-family").unwrap_or("").trim().to_owned();
    let padding_balance = raw.get_bool("window-padding-balance", false);

    // "window-width"/"window-height" are grid cells and only apply as a pair.
    let mut window_width = 0;
    let mut window_height = 0;
    let width_value = raw.get_int("window-width", 0);
    let height_value = raw.get_int("window-height", 0);
    if width_value >= 10 && height_value >= 4 {
        window_width = width_value;
        window_height = height_value;
    }
    // "window-position-x"/"window-position-y" are pixels and also apply as a pair.
    let mut has_window_position = false;
    let mut window_position_x = 0;
    let mut window_position_y = 0;
    if let (Some(x), Some(y)) = (raw.try_get_int("window-position-x"), raw.try_get_int("window-position-y")) {
        has_window_position = true;
        window_position_x = x;
        window_position_y = y;
    }
    let window_save_state = if last("window-save-state").unwrap_or("").trim().to_lowercase() == "never" {
        "never"
    } else {
        "always"
    }
    .to_owned();

    let quick_terminal_position = normalize_quick_terminal_position(last("quick-terminal-position")).to_owned();
    let quick_terminal_size = last("quick-terminal-size").unwrap_or("").trim().to_owned();
    let quick_terminal_screen = if last("quick-terminal-screen").unwrap_or("").trim().to_lowercase() == "main" {
        "main"
    } else {
        "mouse"
    }
    .to_owned();
    let quick_terminal_autohide = raw.get_bool("quick-terminal-autohide", true);
    let quick_terminal_animation_duration = parse_seconds(last("quick-terminal-animation-duration"), 0.2);

    let bell = parse_bell_features(last("bell-features"));
    let bell_audio_path = resolve_image_path(last("bell-audio-path").unwrap_or(""), host);
    let bell_audio_volume = clamp_f32(raw.get_float("bell-audio-volume", 0.5), 0.0, 1.0);

    let extra_environment = parse_environment(raw.all("env"));
    let input: String = raw.all("input").iter().map(String::as_str).collect();
    let key_remaps = parse_key_remaps(raw.all("key-remap"), &mut diagnostics);
    let wait_after_command = raw.get_bool("wait-after-command", false);
    let abnormal_command_exit_runtime = raw.get_int("abnormal-command-exit-runtime", 250).clamp(0, 3_600_000);
    let term_variable = last("term").unwrap_or("xterm-ghostty").to_owned();
    let shell_integration = normalize_shell_integration(last("shell-integration"), &mut diagnostics);
    let shell_features = ShellIntegrationFeatures::parse_opt(last("shell-integration-features"));
    let notify_on_command_finish = normalize_notify_mode(last("notify-on-command-finish")).to_owned();
    let (notify_on_command_finish_bell, notify_on_command_finish_toast) =
        parse_notify_action(last("notify-on-command-finish-action"));
    let notify_on_command_finish_after =
        parse_duration(last("notify-on-command-finish-after"), Duration::from_secs(5));
    let (notify_on_program_block, notify_on_program_done, notify_on_program_fail) =
        parse_program_status_notify(last("notify-on-program-status"));
    let progress_style = raw.get_bool("progress-style", true);
    let desktop_notifications = raw.get_bool("desktop-notifications", true);

    let tab_position = last("tab-position").unwrap_or("").to_lowercase();
    let new_tab_position = if last("window-new-tab-position").unwrap_or("").trim().to_lowercase() == "end" {
        "end"
    } else {
        "current"
    }
    .to_owned();
    let new_tab_profile = last("new-tab-profile").unwrap_or("").trim().to_owned();
    let show_tab_bar = last("window-show-tab-bar").unwrap_or("").trim().to_lowercase() != "never";
    let tab_inherit_working_directory = raw.get_bool("tab-inherit-working-directory", true);
    let window_inherit_working_directory = raw.get_bool("window-inherit-working-directory", true);
    let split_inherit_working_directory = raw.get_bool("split-inherit-working-directory", true);
    let inherit_font_size = raw.get_bool("window-inherit-font-size", true);
    let split_divider_color = raw.try_get_color("split-divider-color");
    let (has_split_divider_color, split_divider_color) =
        (split_divider_color.is_some(), split_divider_color.unwrap_or_default());
    let drag_handle = match last("drag-handle").unwrap_or("").trim().to_lowercase().as_str() {
        "always" => "always",
        "never" => "never",
        _ => "auto",
    }
    .to_owned();
    let pane_header = if last("pane-header").unwrap_or("").trim().to_lowercase() == "hidden" {
        "hidden"
    } else {
        "show"
    }
    .to_owned();
    let compact = raw.get_bool("compact", true);
    let sidebar_width_left = parse_sidebar_width(last("sidebar-width-left"), 240.0);
    let sidebar_width_right = parse_sidebar_width(last("sidebar-width-right"), 240.0);
    let scrollback_limit = parse_limit(last("scrollback-limit-bytes"), 50_000_000);
    let scrollback_limit_lines = parse_limit(last("scrollback-limit-lines"), u64::MAX);
    let image_storage_limit = parse_limit(last("image-storage-limit"), 320_000_000).min(u32::MAX as u64) as u32;
    let custom_shaders = resolve_shaders(raw.all("custom-shader"), host, &mut diagnostics);
    let custom_shader_animation = parse_shader_animation(last("custom-shader-animation")).to_owned();
    let scrollbar = if last("scrollbar").unwrap_or("").trim().to_lowercase() == "never" {
        "never"
    } else {
        "system"
    }
    .to_owned();
    let debug_tap = raw.get_bool("debug-tap", false);
    let crash_dumps = raw.get_bool("crash-dumps", false);
    let auto_update = if last("auto-update").unwrap_or("").trim().to_lowercase() == "off" {
        "off"
    } else {
        "check"
    }
    .to_owned();
    let auto_update_channel = if last("auto-update-channel").unwrap_or("").trim().to_lowercase() == "tip" {
        "tip"
    } else {
        "stable"
    }
    .to_owned();

    let working_directory = if working_directory.is_empty() {
        host.home_dir.to_owned()
    } else {
        working_directory
    };

    // ResolveWindowTheme
    let mut window_theme_mode = last("window-theme").unwrap_or("").to_lowercase();
    let window_light;
    if window_theme_mode == "light" {
        window_light = true;
    } else if window_theme_mode == "dark" {
        window_light = false;
    } else {
        window_theme_mode = "system".to_owned();
        window_light = host.system_light_theme;
    }

    // ResolveTheme
    let raw_theme = last("theme").unwrap_or("").trim();
    let (light_name, dark_name) = parse_theme_value(raw_theme);
    let theme_light_name = light_name.unwrap_or_else(|| LIGHT_THEME_NAME.to_owned());
    let theme_dark_name = dark_name.unwrap_or_else(|| DARK_THEME_NAME.to_owned());
    let theme_value = format!("light:{theme_light_name},dark:{theme_dark_name}");
    let chosen = if window_light { &theme_light_name } else { &theme_dark_name };
    let mut light_theme = false;
    let mut theme_mode = String::new();
    let terminal_theme = resolve_theme_for(
        raw,
        chosen,
        window_light,
        host,
        &mut light_theme,
        &mut theme_mode,
    );

    ResolvedConfig {
        command,
        language,
        initial_command,
        working_directory,
        profiles,
        window_title,
        maximize,
        fullscreen,
        font_families,
        font_families_bold,
        font_families_italic,
        font_families_bold_italic,
        font_family,
        font_family_bold,
        font_family_italic,
        font_family_bold_italic,
        font_style_name,
        font_style_bold,
        font_style_italic,
        font_style_bold_italic,
        font_features,
        font_codepoint_map,
        font_variations,
        font_variations_bold,
        font_variations_italic,
        font_variations_bold_italic,
        synthetic,
        font_shaping_break,
        font_size,
        unfocused_split_opacity,
        has_unfocused_split_fill,
        unfocused_split_fill,
        cell_width_adjust,
        cell_height_adjust,
        font_baseline_adjust,
        underline_position_adjust,
        underline_thickness_adjust,
        strikethrough_position_adjust,
        strikethrough_thickness_adjust,
        overline_position_adjust,
        overline_thickness_adjust,
        cursor_thickness_adjust,
        cursor_height_adjust,
        icon_height_adjust,
        box_thickness_adjust,
        background_image,
        background_opacity,
        background_opacity_cells,
        window_background_opacity,
        window_backdrop,
        background_image_opacity,
        background_image_position,
        background_image_fit,
        background_image_repeat,
        has_bold_color,
        bold_color,
        faint_opacity,
        minimum_contrast,
        has_selection_background,
        selection_background,
        has_selection_foreground,
        selection_foreground,
        search_foreground,
        search_background,
        search_selected_foreground,
        search_selected_background,
        has_cursor_text,
        cursor_text,
        cursor_opacity,
        cursor_style,
        cursor_blink,
        padding_left,
        padding_top,
        padding_right,
        padding_bottom,
        mouse_scroll_multiplier,
        focus_follows_mouse,
        copy_on_select,
        right_click_action,
        middle_click_action,
        mouse_reporting,
        mouse_shift_capture,
        mouse_hide_while_typing,
        scroll_to_bottom_keystroke,
        scroll_to_bottom_output,
        link_url,
        link_osc8,
        link_previews,
        clipboard_trim_trailing_spaces,
        clipboard_read,
        clipboard_write,
        clipboard_write_limit_bytes,
        selection_clear_on_copy,
        selection_clear_on_typing,
        selection_word_chars,
        clipboard_codepoint_map,
        title_report,
        enquiry_response,
        osc_color_report_format,
        vt_kam_allowed,
        vt_window_resize_allowed,
        xt_checksum_extension,
        xt_checksum_report,
        paste_protection,
        paste_bracketed_safe,
        click_repeat_interval,
        confirm_close_surface,
        title_font_family,
        padding_balance,
        window_width,
        window_height,
        has_window_position,
        window_position_x,
        window_position_y,
        window_save_state,
        quick_terminal_position,
        quick_terminal_size,
        quick_terminal_screen,
        quick_terminal_autohide,
        quick_terminal_animation_duration,
        bell,
        bell_audio_path,
        bell_audio_volume,
        extra_environment,
        input,
        key_remaps,
        wait_after_command,
        abnormal_command_exit_runtime,
        term_variable,
        shell_integration,
        shell_features,
        notify_on_command_finish,
        notify_on_command_finish_bell,
        notify_on_command_finish_toast,
        notify_on_command_finish_after,
        notify_on_program_block,
        notify_on_program_done,
        notify_on_program_fail,
        progress_style,
        desktop_notifications,
        tab_position,
        new_tab_position,
        new_tab_profile,
        show_tab_bar,
        tab_inherit_working_directory,
        window_inherit_working_directory,
        split_inherit_working_directory,
        inherit_font_size,
        has_split_divider_color,
        split_divider_color,
        drag_handle,
        pane_header,
        compact,
        sidebar_width_left,
        sidebar_width_right,
        scrollback_limit,
        scrollback_limit_lines,
        image_storage_limit,
        custom_shaders,
        custom_shader_animation,
        scrollbar,
        debug_tap,
        crash_dumps,
        auto_update,
        auto_update_channel,
        window_theme_mode,
        window_light,
        theme_light_name,
        theme_dark_name,
        theme_value,
        terminal_theme,
        light_theme,
        theme_mode,
        diagnostics,
    }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

#[cfg(test)]
mod tests {
    use super::*;

    fn resolve_text(text: &str) -> ResolvedConfig {
        let raw = RawConfig::parse(text);
        resolve(&raw, &ResolveHost::default())
    }

    #[test]
    fn defaults_match_config_cs() {
        let config = resolve_text("");
        assert_eq!(config.language, Language::English);
        assert_eq!(config.font_size, 12.0);
        assert_eq!(config.font_family, "");
        assert_eq!(config.window_backdrop, "acrylic");
        assert_eq!(config.background_opacity, 1.0);
        assert_eq!(config.faint_opacity, 0.5);
        assert_eq!(config.cursor_opacity, 1.0);
        assert_eq!(config.cursor_blink, Some(false));
        assert_eq!(config.padding_left, 2);
        assert_eq!(config.padding_bottom, 2);
        assert_eq!(config.mouse_scroll_multiplier, 3.0);
        assert_eq!(config.clipboard_read, "ask");
        assert_eq!(config.clipboard_write, "allow");
        assert_eq!(config.clipboard_write_limit_bytes, 64 * 1024 * 1024);
        assert_eq!(config.selection_word_chars, DEFAULT_SELECTION_WORD_CHARS);
        assert_eq!(config.term_variable, "xterm-ghostty");
        assert_eq!(config.shell_integration, "detect");
        assert_eq!(config.scrollback_limit, 50_000_000);
        assert_eq!(config.scrollback_limit_lines, u64::MAX);
        assert_eq!(config.image_storage_limit, 320_000_000);
        assert_eq!(config.sidebar_width_left, 240.0);
        assert_eq!(config.quick_terminal_position, "top");
        assert_eq!(config.quick_terminal_screen, "mouse");
        assert_eq!(config.quick_terminal_animation_duration, 0.2);
        assert_eq!(config.window_save_state, "always");
        assert_eq!(config.theme_light_name, LIGHT_THEME_NAME);
        assert_eq!(config.theme_dark_name, DARK_THEME_NAME);
        assert_eq!(config.theme_value, DEFAULT_THEME);
        assert_eq!(config.window_theme_mode, "system");
        assert_eq!(config.auto_update, "check");
        assert_eq!(config.auto_update_channel, "stable");
        assert_eq!(config.notify_on_command_finish_after, Duration::from_secs(5));
        assert!(config.mouse_reporting);
        assert!(config.clipboard_trim_trailing_spaces);
        assert!(config.desktop_notifications);
        assert!(config.shell_features.title);
        assert!(!config.shell_features.cursor);
        // Empty "working-directory" falls back to the host home directory.
        assert_eq!(config.working_directory, "");
    }

    #[test]
    fn clamping_and_pairs() {
        let config = resolve_text(
            "font-size = 999\nbackground-opacity = 2\nminimum-contrast = 0.5\n\
             window-padding-x = 4,8\nwindow-padding-y = 3\nwindow-width = 80\n\
             window-height = 2\nwindow-position-x = 10\nwindow-position-y = 20\n\
             mouse-scroll-multiplier = 0\nclick-repeat-interval = 999999\n",
        );
        assert_eq!(config.font_size, MAX_FONT_SIZE_POINTS);
        assert_eq!(config.background_opacity, 1.0);
        assert_eq!(config.minimum_contrast, 1.0);
        assert_eq!(config.padding_left, 4);
        assert_eq!(config.padding_right, 8);
        assert_eq!(config.padding_top, 3);
        assert_eq!(config.padding_bottom, 3);
        // window-width/height only apply as a valid pair.
        assert_eq!(config.window_width, 0);
        assert_eq!(config.window_height, 0);
        assert!(config.has_window_position);
        assert_eq!(config.window_position_x, 10);
        assert_eq!(config.window_position_y, 20);
        assert_eq!(config.mouse_scroll_multiplier, 0.01);
        assert_eq!(config.click_repeat_interval, 10000);
    }

    #[test]
    fn language_resolution() {
        let raw = RawConfig::parse("language = zh-cn\n");
        assert_eq!(resolve(&raw, &ResolveHost::default()).language, Language::Chinese);

        // Unset follows the system culture.
        let raw = RawConfig::parse("");
        let host = ResolveHost { culture_name: Some("zh-CN"), ..Default::default() };
        assert_eq!(resolve(&raw, &host).language, Language::Chinese);
        let host = ResolveHost { culture_name: Some("en-US"), ..Default::default() };
        assert_eq!(resolve(&raw, &host).language, Language::English);

        // A rejected explicit value falls back to English even on a Chinese system.
        let raw = RawConfig::parse("language = klingon\n");
        let host = ResolveHost { culture_name: Some("zh-CN"), ..Default::default() };
        assert_eq!(resolve(&raw, &host).language, Language::English);
    }

    #[test]
    fn font_families_and_styles() {
        let config = resolve_text(
            "font-family = JetBrains Mono\nfont-family = Consolas\nfont-family-bold = Cascadia Mono\n\
             font-style = italic\nfont-feature = ss01, -calt\nfont-variation = wght=600\n\
             font-synthetic-style = no-bold\nfont-shaping-break = no-cursor\n",
        );
        assert_eq!(config.font_families, vec!["JetBrains Mono", "Consolas"]);
        assert_eq!(config.font_family, "JetBrains Mono");
        assert_eq!(config.font_family_bold, "Cascadia Mono");
        assert_eq!(config.font_style_name, "italic");
        assert_eq!(config.font_features, vec!["ss01", "-calt"]);
        assert_eq!(config.font_variations.len(), 1);
        assert!(!config.synthetic.bold);
        assert!(!config.font_shaping_break);
    }

    #[test]
    fn window_theme_and_theme_selection() {
        let raw = RawConfig::parse("window-theme = dark\n");
        let host = ResolveHost { system_light_theme: true, ..Default::default() };
        let config = resolve(&raw, &host);
        assert_eq!(config.window_theme_mode, "dark");
        assert!(!config.window_light);
        assert_eq!(config.theme_mode, DARK_THEME_NAME);
        assert!(!config.light_theme);

        // system follows the host appearance.
        let raw = RawConfig::parse("");
        let host = ResolveHost { system_light_theme: true, ..Default::default() };
        let config = resolve(&raw, &host);
        assert!(config.window_light);
        assert_eq!(config.theme_mode, LIGHT_THEME_NAME);
        assert!(config.light_theme);

        // An explicit "theme" with light:/dark: sides.
        let raw = RawConfig::parse("theme = light:Gui Light,dark:Gui Dark\n");
        let config = resolve(&raw, &ResolveHost::default());
        assert_eq!(config.theme_value, "light:Gui Light,dark:Gui Dark");
        assert_eq!(config.theme_mode, DARK_THEME_NAME);
    }

    #[test]
    fn explicit_colors_layer_over_theme() {
        let raw = RawConfig::parse("background = #102030\nforeground = #F0F0F0\npalette = 0=#FF0000\n");
        let config = resolve(&raw, &ResolveHost::default());
        assert_eq!(config.terminal_theme.background, Rgb::new(0x10, 0x20, 0x30));
        assert_eq!(config.terminal_theme.foreground, Rgb::new(0xF0, 0xF0, 0xF0));
        assert_eq!(config.terminal_theme.palette[0], Rgb::new(255, 0, 0));
        assert!(config.terminal_theme.custom);
        assert!(!config.terminal_theme.design);
    }

    #[test]
    fn paths_and_shaders() {
        let host = ResolveHost {
            home_dir: "/home/u",
            config_directory: "/etc/gui",
            ..Default::default()
        };
        assert_eq!(resolve_image_path("bg.png", &host), "/etc/gui/bg.png");
        assert_eq!(resolve_image_path("~/pic.png", &host), "/home/u/pic.png");
        assert_eq!(resolve_image_path("/abs/x.png", &host), "/abs/x.png");

        // Missing shaders become notices; optional ones stay silent.
        let raw = RawConfig::parse("custom-shader = ?optional.glsl\ncustom-shader = missing.glsl\n");
        let config = resolve(&raw, &host);
        assert!(config.custom_shaders.is_empty());
        let shader_notices: Vec<_> = config
            .diagnostics
            .iter()
            .filter(|d| d.key == "custom-shader")
            .collect();
        assert_eq!(shader_notices.len(), 1);
        assert!(shader_notices[0].message.starts_with("file not found:"));
    }

    #[test]
    fn diagnostics_from_resolution() {
        let raw = RawConfig::parse(
            "shell-integration = fish\nkey-remap = bogus-mod+a=b\n",
        );
        let config = resolve(&raw, &ResolveHost::default());
        assert_eq!(config.shell_integration, "fish");
        assert!(config.diagnostics.iter().any(|d| d.key == "shell-integration"));
        assert!(config.diagnostics.iter().any(|d| d.key == "key-remap"));
    }

    #[test]
    fn counts_and_limits() {
        assert_eq!(try_parse_count("1234"), Some(1234));
        assert_eq!(try_parse_count("0x10"), Some(16));
        assert_eq!(try_parse_count("0o17"), Some(15));
        assert_eq!(try_parse_count("0b101"), Some(5));
        assert_eq!(try_parse_count("10MB"), None);
        assert_eq!(try_parse_count(""), None);
        assert_eq!(parse_limit(Some("unlimited"), 7), u64::MAX);
        assert_eq!(parse_limit(Some("junk"), 7), 7);
        assert_eq!(parse_limit(None, 7), 7);

        let config = resolve_text("scrollback-limit-bytes = unlimited\n");
        assert_eq!(config.scrollback_limit, u64::MAX);
    }

    #[test]
    fn working_directory_falls_back_to_home() {
        let raw = RawConfig::parse("");
        let host = ResolveHost { home_dir: "/home/u", ..Default::default() };
        let config = resolve(&raw, &host);
        assert_eq!(config.working_directory, "/home/u");
        let raw = RawConfig::parse("working-directory = /work\n");
        assert_eq!(resolve(&raw, &host).working_directory, "/work");
    }

    #[test]
    fn theme_value_parsing() {
        assert_eq!(parse_theme_value(""), (None, None));
        assert_eq!(
            parse_theme_value("light:A,dark:B"),
            (Some("A".to_owned()), Some("B".to_owned()))
        );
        // An unprefixed entry applies to both sides.
        assert_eq!(
            parse_theme_value("Solarized"),
            (Some("Solarized".to_owned()), Some("Solarized".to_owned()))
        );
        assert_eq!(
            parse_theme_value("LIGHT: A , dark: B"),
            (Some("A".to_owned()), Some("B".to_owned()))
        );
    }
}
