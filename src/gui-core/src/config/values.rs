//! Typed config value shapes (`Config.cs` "value shapes" section).
//!
//! Pure parsers for individual option values, one per shape, mirroring the C#
//! functions they are named after. Everything here takes only the raw value
//! (plus an optional diagnostics sink for the parsers that report notices) —
//! no filesystem, no OS queries. The OS-coupled resolve helpers
//! (`ResolveImagePath`, `ResolveShaderPath`, `DetectSystemLanguage`) stay in
//! the C# host until the resolution wave lands.

use super::config_syntax::{ConfigDiagnostic, DiagnosticSeverity};
use crate::input::key_remap::{parse_remap, KeyRemap};
use crate::theme::color::{parse_color, Rgb};
use std::time::Duration;

// ---------------------------------------------------------------------------
// Shared value types (Config.cs record structs)
// ---------------------------------------------------------------------------

/// `Language` from `Strings.cs`: which shipped UI language is active.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Language {
    #[default]
    English,
    Chinese,
}

/// `MetricAdjust`: a pixel or percentage adjustment, the shape Ghostty uses
/// for every "adjust-*" option.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct MetricAdjust {
    pub is_percent: bool,
    pub amount: f32,
}

impl MetricAdjust {
    /// A pixel amount is divided by the rasterization scale because the
    /// renderer works in DIPs.
    pub fn apply_scaled(&self, value: f32, scale: f32) -> f32 {
        value + self.delta_scaled(value, scale)
    }

    pub fn apply(&self, value: f32) -> f32 {
        self.apply_scaled(value, 1.0)
    }

    pub fn delta_scaled(&self, basis: f32, scale: f32) -> f32 {
        if self.is_percent {
            basis * self.amount / 100.0
        } else if scale > 0.0 {
            self.amount / scale
        } else {
            self.amount
        }
    }

    pub fn delta(&self, basis: f32) -> f32 {
        self.delta_scaled(basis, 1.0)
    }

    pub fn is_zero(&self) -> bool {
        self.amount == 0.0
    }
}

/// `SearchColorKind`: where a search highlight color comes from.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum SearchColorKind {
    #[default]
    Default,
    Explicit,
    CellForeground,
    CellBackground,
}

/// `SearchColor`: an explicit value or a per-cell reference.
#[derive(Debug, Clone, Copy, PartialEq, Default)]
pub struct SearchColor {
    pub kind: SearchColorKind,
    pub value: Rgb,
}

/// `CodepointMap`: one "clipboard-codepoint-map" entry.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CodepointMap {
    pub start: u32,
    pub end: u32,
    pub replacement: String,
}

/// `FontCodepointMap`: one "font-codepoint-map" entry.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FontCodepointMap {
    pub start: u32,
    pub end: u32,
    pub family: String,
}

/// `FontVariation`: one "font-variation" axis value, e.g. "wght=600".
#[derive(Debug, Clone, PartialEq)]
pub struct FontVariation {
    pub axis: String,
    pub value: f32,
}

/// The "bell-features" outcome; Ghostty's defaults are attention and title on,
/// audio/system/border off.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct BellFeatures {
    pub system: bool,
    pub audio: bool,
    pub attention: bool,
    pub title: bool,
    pub border: bool,
}

impl Default for BellFeatures {
    fn default() -> Self {
        BellFeatures {
            system: false,
            audio: false,
            attention: true,
            title: true,
            border: false,
        }
    }
}

/// The "font-synthetic-style" outcome; all three enabled by default.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct SyntheticStyle {
    pub bold: bool,
    pub italic: bool,
    pub bold_italic: bool,
}

impl Default for SyntheticStyle {
    fn default() -> Self {
        SyntheticStyle {
            bold: true,
            italic: true,
            bold_italic: true,
        }
    }
}

// ---------------------------------------------------------------------------
// Small normalizers
// ---------------------------------------------------------------------------

/// `ParseLanguage`: "language" names the UI language explicitly.
pub fn parse_language(value: Option<&str>) -> Option<Language> {
    let text = value?.trim().to_lowercase();
    match text.as_str() {
        "zh-cn" => Some(Language::Chinese),
        "en" => Some(Language::English),
        _ => None,
    }
}

/// `IsSimplifiedChinese`: true for Simplified Chinese cultures (zh, zh-CN,
/// zh-SG, zh-Hans) and false for the Traditional variants, which this build
/// does not ship.
pub fn is_simplified_chinese(culture_name: Option<&str>) -> bool {
    let name = match culture_name {
        Some(name) if !name.trim().is_empty() => name.trim().to_lowercase(),
        _ => return false,
    };
    if !name.starts_with("zh") {
        return false;
    }
    if name.contains("hant") {
        return false;
    }
    !name.contains("-tw") && !name.contains("-hk") && !name.contains("-mo")
}

/// `ParseShaderAnimation`: "false"/"off"/"never" → "false", "always" →
/// "always", anything else → "true".
pub fn parse_shader_animation(value: Option<&str>) -> &'static str {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("false" | "off" | "never") => "false",
        Some("always") => "always",
        _ => "true",
    }
}

/// The nine Ghostty position anchors; anything else falls back to center.
pub fn normalize_image_position(value: Option<&str>) -> &'static str {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("top-left") => "top-left",
        Some("top-center") => "top-center",
        Some("top-right") => "top-right",
        Some("center-left") => "center-left",
        Some("center") => "center",
        Some("center-right") => "center-right",
        Some("bottom-left") => "bottom-left",
        Some("bottom-center") => "bottom-center",
        Some("bottom-right") => "bottom-right",
        _ => "center",
    }
}

pub fn normalize_image_fit(value: Option<&str>) -> &'static str {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("contain") => "contain",
        Some("cover") => "cover",
        Some("stretch") => "stretch",
        Some("none") => "none",
        _ => "contain",
    }
}

/// `TryParseWindowBackdrop`: "window-backdrop" names the DWM material behind
/// the window; case and separators are ignored.
pub fn try_parse_window_backdrop(value: &str) -> Option<&'static str> {
    let text = value
        .trim()
        .to_lowercase()
        .replace(['-', '_'], "");
    match text.as_str() {
        "mica" | "micaalt" | "acrylic" => Some(match text.as_str() {
            "mica" => "mica",
            "micaalt" => "micaalt",
            _ => "acrylic",
        }),
        _ => None,
    }
}

pub fn parse_window_backdrop(value: Option<&str>) -> &'static str {
    match value {
        Some(value) if !value.trim().is_empty() => {
            try_parse_window_backdrop(value).unwrap_or("acrylic")
        }
        _ => "acrylic",
    }
}

/// `TryParseBool`: true/yes/on/1 and false/no/off/0.
pub fn try_parse_bool(value: &str) -> Option<bool> {
    match value.trim().to_lowercase().as_str() {
        "true" | "yes" | "on" | "1" => Some(true),
        "false" | "no" | "off" | "0" => Some(false),
        _ => None,
    }
}

/// `TryParseAdjust`: a bare number is a pixel delta, a trailing "%" is a
/// percentage of the base value.
pub fn try_parse_adjust(value: &str) -> Option<MetricAdjust> {
    let mut text = value.trim();
    if text.is_empty() {
        return None;
    }
    let mut percent = false;
    if text.ends_with('%') {
        percent = true;
        text = &text[..text.len() - 1];
    }
    let amount: f32 = text.parse().ok()?;
    if !amount.is_finite() {
        // .NET's NumberStyles.Float rejects Infinity/NaN; so do we.
        return None;
    }
    Some(MetricAdjust { is_percent: percent, amount })
}

fn parse_f32_csharp(text: &str) -> Option<f32> {
    // NumberStyles.Float parity: no whitespace, no Infinity/NaN.
    let value: f32 = text.parse().ok()?;
    if value.is_finite() {
        Some(value)
    } else {
        None
    }
}

/// `IsHex`: every char is a hex digit.
pub fn is_hex(text: &str) -> bool {
    !text.is_empty()
        && text.chars().all(|c| c.is_ascii_hexdigit())
}

/// `TryParseColor`: #RGB/#RRGGBB/#RRGGBBAA, bare hex of the same lengths, or
/// an X11 color name (`theme::color::parse_color` already mirrors this).
pub fn try_parse_color(value: &str) -> Option<Rgb> {
    parse_color(value)
}

/// `ParseScrollMultiplier`: Ghostty's shape is `{ precision = 1, discrete = 3
/// }`; a bare number sets both. The Windows pointer is a discrete wheel, so
/// the discrete value is the one used.
pub fn parse_scroll_multiplier(value: Option<&str>) -> f32 {
    let value = match value {
        Some(value) if !value.trim().is_empty() => value,
        _ => return 3.0,
    };
    let mut discrete = 3.0f32;
    for part in value.split(',') {
        let text = part.trim();
        if text.is_empty() {
            continue;
        }
        match text.find(':') {
            None => {
                if let Some(all) = parse_f32_csharp(text) {
                    discrete = all;
                }
            }
            Some(colon) => {
                let kind = text[..colon].trim().to_lowercase();
                if kind != "discrete" {
                    continue;
                }
                if let Some(number) = parse_f32_csharp(text[colon + 1..].trim()) {
                    discrete = number;
                }
            }
        }
    }
    discrete
}

/// `ParseCopyOnSelect`: Ghostty 1.4 none/primary/clipboard/both with
/// true/false aliases; Windows has no selection clipboard, so "both" means the
/// system clipboard.
pub fn parse_copy_on_select(value: Option<&str>) -> bool {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("true" | "yes" | "on" | "1" | "clipboard" | "both") => true,
        _ => false,
    }
}

/// `ParseFullscreen`: every non-false value means "on" (Windows always uses
/// the native fullscreen presenter).
pub fn parse_fullscreen(value: Option<&str>) -> bool {
    let text = match value.map(str::trim).map(str::to_lowercase) {
        Some(text) if !text.is_empty() => text,
        _ => return false,
    };
    if matches!(text.as_str(), "false" | "no" | "off" | "0") {
        return false;
    }
    matches!(text.as_str(), "true" | "yes" | "on" | "1") || text.starts_with("non-native")
}

/// `ParseSearchColor`: "search-*" colors accept a color, "cell-foreground" or
/// "cell-background". An unset or invalid value falls back to Ghostty's
/// golden/peach default.
pub fn parse_search_color(value: Option<&str>) -> SearchColor {
    let text = value.unwrap_or("").trim();
    if text.is_empty() {
        return SearchColor::default();
    }
    match text.to_lowercase().as_str() {
        "cell-foreground" => {
            return SearchColor {
                kind: SearchColorKind::CellForeground,
                value: Rgb::new(0, 0, 0),
            }
        }
        "cell-background" => {
            return SearchColor {
                kind: SearchColorKind::CellBackground,
                value: Rgb::new(0, 0, 0),
            }
        }
        _ => {}
    }
    match parse_color(text) {
        Some(color) => SearchColor {
            kind: SearchColorKind::Explicit,
            value: color,
        },
        None => SearchColor::default(),
    }
}

pub fn normalize_middle_click(value: Option<&str>) -> &'static str {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("clipboard-paste") => "clipboard-paste",
        Some("ignore") => "ignore",
        _ => "primary-paste",
    }
}

/// "confirm-close-surface": true (default), false, or always.
pub fn normalize_confirm_close(value: Option<&str>) -> &'static str {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("false") => "false",
        Some("always") => "always",
        _ => "true",
    }
}

/// `NormalizeShellIntegration`: "shell-integration" is detect, none, or a
/// shell name. This build injects into PowerShell and bash; the other Unix
/// shell names are accepted but cannot be honored, and each one is reported as
/// a notice so the configuration is visible about it.
pub fn normalize_shell_integration(
    value: Option<&str>,
    diagnostics: &mut Vec<ConfigDiagnostic>,
) -> String {
    let text = value.unwrap_or("").trim().to_lowercase();
    match text.as_str() {
        "" | "detect" | "auto" | "true" => "detect".to_owned(),
        "none" | "false" => "none".to_owned(),
        "pwsh" | "powershell" => "powershell".to_owned(),
        "bash" => "bash".to_owned(),
        "elvish" | "fish" | "nushell" | "zsh" => {
            diagnostics.push(ConfigDiagnostic {
                line: 0,
                severity: DiagnosticSeverity::Notice,
                key: "shell-integration".to_owned(),
                message: format!("{text} integration is not available on Windows"),
            });
            text
        }
        _ => "detect".to_owned(),
    }
}

/// "notify-on-command-finish": never (default), unfocused, or always.
pub fn normalize_notify_mode(value: Option<&str>) -> &'static str {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("always") => "always",
        Some("unfocused") => "unfocused",
        _ => "never",
    }
}

/// `ParseNotifyAction`: a comma separated list of bell/notify with "no-"
/// negations. Both are on by default.
pub fn parse_notify_action(value: Option<&str>) -> (bool, bool) {
    let mut bell = true;
    let mut toast = true;
    let value = match value {
        Some(value) if !value.trim().is_empty() => value,
        _ => return (bell, toast),
    };
    for raw in split_feature_tokens(value) {
        let (enable, token) = split_negation(&raw);
        match token.as_str() {
            "bell" => bell = enable,
            "notify" => toast = enable,
            _ => {}
        }
    }
    (bell, toast)
}

/// `ParseProgramStatusNotify`: block/done/fail with "no-" negations, all on
/// by default.
pub fn parse_program_status_notify(value: Option<&str>) -> (bool, bool, bool) {
    let mut block = true;
    let mut done = true;
    let mut fail = true;
    let value = match value {
        Some(value) if !value.trim().is_empty() => value,
        _ => return (block, done, fail),
    };
    for raw in split_feature_tokens(value) {
        let (enable, token) = split_negation(&raw);
        match token.as_str() {
            "block" => block = enable,
            "done" => done = enable,
            "fail" => fail = enable,
            _ => {}
        }
    }
    (block, done, fail)
}

/// `ParseDuration`: durations with unit suffixes added together ("1h30m",
/// "45s", "500ms"). An unparsable value keeps the default.
pub fn parse_duration(value: Option<&str>, fallback: Duration) -> Duration {
    let value = match value {
        Some(value) if !value.trim().is_empty() => value,
        _ => return fallback,
    };
    let chars: Vec<char> = value.chars().collect();
    let mut seconds = 0.0f64;
    let mut any = false;
    let mut i = 0usize;
    while i < chars.len() {
        let ch = chars[i];
        if ch.is_whitespace() || ch == ',' {
            i += 1;
            continue;
        }
        if !ch.is_ascii_digit() && ch != '.' {
            i += 1;
            continue;
        }
        let number_start = i;
        while i < chars.len() && (chars[i].is_ascii_digit() || chars[i] == '.') {
            i += 1;
        }
        let number: f64 = match chars[number_start..i].iter().collect::<String>().parse() {
            Ok(number) => number,
            Err(_) => break,
        };
        while i < chars.len() && chars[i].is_whitespace() {
            i += 1;
        }
        let unit_start = i;
        while i < chars.len() && chars[i].is_alphabetic() {
            i += 1;
        }
        let unit: String = chars[unit_start..i].iter().collect::<String>().to_lowercase();
        // NB: `continue` on an unknown unit matches the C# loop exactly — the
        // number already consumed is dropped without marking `any`.
        let factor: f64 = match unit.as_str() {
            "ns" => 1e-9,
            "us" | "\u{00b5}s" | "\u{03bc}s" => 1e-6,
            "ms" => 1e-3,
            "s" => 1.0,
            "m" => 60.0,
            "h" => 3600.0,
            "d" => 86400.0,
            "y" => 31536000.0,
            _ => continue,
        };
        seconds += number * factor;
        any = true;
    }
    if !any {
        return fallback;
    }
    if seconds <= 0.0 {
        return Duration::from_secs(0);
    }
    Duration::try_from_secs_f64(seconds).unwrap_or(Duration::MAX)
}

/// `ApplyBellFeatures`: parses "bell-features" into the flag struct.
pub fn parse_bell_features(value: Option<&str>) -> BellFeatures {
    let mut features = BellFeatures::default();
    let value = match value {
        Some(value) if !value.trim().is_empty() => value,
        _ => return features,
    };
    for raw in split_feature_tokens(value) {
        let (enable, token) = split_negation(&raw);
        match token.as_str() {
            "system" => features.system = enable,
            "audio" => features.audio = enable,
            "attention" => features.attention = enable,
            "title" => features.title = enable,
            "border" => features.border = enable,
            _ => {}
        }
    }
    features
}

/// `ParseXtChecksumExtension`: the result is xterm's CSBITS, which turn off
/// the default parts, so Ghostty's defaults map to zero.
pub fn parse_xt_checksum_extension(value: Option<&str>) -> u8 {
    let mut negate = true;
    let mut attributes = true;
    let mut trim = true;
    let mut undrawn = false;
    let mut full = false;
    if let Some(value) = value {
        if !value.trim().is_empty() {
            for raw in split_feature_tokens(value) {
                let (enable, token) = split_negation(&raw);
                match token.as_str() {
                    "negate" => negate = enable,
                    "attributes" => attributes = enable,
                    "trim" => trim = enable,
                    "undrawn" => undrawn = enable,
                    "full" => full = enable,
                    _ => {}
                }
            }
        }
    }
    (if !negate { 1 } else { 0 })
        | (if !attributes { 2 } else { 0 })
        | (if !trim { 4 } else { 0 })
        | (if undrawn { 8 } else { 0 })
        | (if full { 16 } else { 0 })
}

pub fn normalize_shift_capture(value: Option<&str>) -> &'static str {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("true") => "true",
        Some("always") => "always",
        Some("never") => "never",
        _ => "false",
    }
}

/// `ParseScrollToBottom`: the default is `keystroke, no-output`.
pub fn parse_scroll_to_bottom(value: Option<&str>) -> (bool, bool) {
    if let Some(value) = value {
        if !value.trim().is_empty() {
            let mut keystroke = true;
            let mut output = false;
            for raw in value.split([',', ' ', '\t']) {
                let token = raw.trim().to_lowercase();
                match token.as_str() {
                    "keystroke" => keystroke = true,
                    "no-keystroke" => keystroke = false,
                    "output" => output = true,
                    "no-output" => output = false,
                    _ => {}
                }
            }
            return (keystroke, output);
        }
    }
    (true, false)
}

pub fn normalize_right_click(value: Option<&str>) -> &'static str {
    match value.map(str::trim).map(str::to_lowercase).as_deref() {
        Some("context-menu") => "context-menu",
        Some("paste") => "paste",
        Some("copy") => "copy",
        Some("copy-or-paste") => "copy-or-paste",
        Some("ignore") => "ignore",
        _ => "context-menu",
    }
}

// ---------------------------------------------------------------------------
// Codepoint maps, families, variations
// ---------------------------------------------------------------------------

/// `TryParseCodepoint`: "U+2500" / "0x2500" (case-insensitive) hex forms in
/// the scalar range; a bare number is not a codepoint in Ghostty's syntax.
pub fn try_parse_codepoint(text: &str) -> Option<u32> {
    let mut value = text.trim();
    let upper = value.to_uppercase();
    if upper.starts_with("U+") || upper.starts_with("0X") {
        value = &value[2..];
    } else {
        return None;
    }
    let codepoint = u32::from_str_radix(value, 16).ok()?;
    if codepoint <= 0x10FFFF {
        Some(codepoint)
    } else {
        None
    }
}

/// `ParseCodepointMaps`: "U+2500=U+002D" replaces one codepoint,
/// "U+2500-U+257F=U+002D" a range, and the right-hand side may also be
/// literal text.
pub fn parse_codepoint_maps(entries: &[String]) -> Vec<CodepointMap> {
    let mut result = Vec::new();
    for entry in entries {
        let Some(equals) = entry.find('=') else { continue };
        if equals == 0 {
            continue;
        }
        let range_text = entry[..equals].trim();
        let replacement_text = entry[equals + 1..].trim();
        if range_text.is_empty() || replacement_text.is_empty() {
            continue;
        }
        let replacement = match try_parse_codepoint(replacement_text) {
            Some(mapped) => char::from_u32(mapped)
                .map(|c| c.to_string())
                .unwrap_or_else(|| replacement_text.to_owned()),
            None => replacement_text.to_owned(),
        };
        match range_text.find('-') {
            None => {
                if let Some(single) = try_parse_codepoint(range_text) {
                    result.push(CodepointMap {
                        start: single,
                        end: single,
                        replacement: replacement.clone(),
                    });
                }
            }
            Some(dash) => {
                if let (Some(start), Some(end)) = (
                    try_parse_codepoint(&range_text[..dash]),
                    try_parse_codepoint(&range_text[dash + 1..]),
                ) {
                    result.push(CodepointMap {
                        start: start.min(end),
                        end: start.max(end),
                        replacement,
                    });
                }
            }
        }
    }
    result
}

/// `ApplyClipboardCodepointMap`: rewrites copied text through the configured
/// codepoint map. Later entries take priority over earlier ones for
/// overlapping ranges.
pub fn apply_clipboard_codepoint_map(text: &str, maps: &[CodepointMap]) -> String {
    if maps.is_empty() {
        return text.to_owned();
    }
    let mut out = String::with_capacity(text.len());
    for ch in text.chars() {
        let codepoint = ch as u32;
        let replacement = maps
            .iter()
            .rev()
            .find(|map| codepoint >= map.start && codepoint <= map.end)
            .map(|map| map.replacement.clone());
        match replacement {
            None => out.push(ch),
            Some(replacement) => out.push_str(&replacement),
        }
    }
    out
}

/// `ParseFamilies`: "font-family" entries in order; the first is the primary
/// face, the rest are fallbacks consulted per glyph. Blank entries are
/// dropped; case-insensitive duplicates keep their first spelling.
pub fn parse_families(entries: &[String]) -> Vec<String> {
    let mut result: Vec<String> = Vec::new();
    for entry in entries {
        let family = entry.trim();
        if family.is_empty() {
            continue;
        }
        if result
            .iter()
            .any(|f| f.to_lowercase() == family.to_lowercase())
        {
            continue;
        }
        result.push(family.to_owned());
    }
    result
}

/// `ParseFontCodepointMaps`: "U+2500=Consolas" forces one codepoint,
/// "U+E000-U+F8FF=Symbols Nerd Font" a whole range.
pub fn parse_font_codepoint_maps(entries: &[String]) -> Vec<FontCodepointMap> {
    let mut result = Vec::new();
    for entry in entries {
        let Some(equals) = entry.find('=') else { continue };
        if equals == 0 {
            continue;
        }
        let range_text = entry[..equals].trim();
        let family = entry[equals + 1..].trim();
        if range_text.is_empty() || family.is_empty() {
            continue;
        }
        match range_text.find('-') {
            None => {
                if let Some(single) = try_parse_codepoint(range_text) {
                    result.push(FontCodepointMap {
                        start: single,
                        end: single,
                        family: family.to_owned(),
                    });
                }
            }
            Some(dash) => {
                if let (Some(start), Some(end)) = (
                    try_parse_codepoint(&range_text[..dash]),
                    try_parse_codepoint(&range_text[dash + 1..]),
                ) {
                    result.push(FontCodepointMap {
                        start: start.min(end),
                        end: start.max(end),
                        family: family.to_owned(),
                    });
                }
            }
        }
    }
    result
}

/// `ParseFontFeatures`: "font-feature" is repeatable, and one line may list
/// several features separated by commas ("ss01, -calt").
pub fn parse_font_features<'a, I>(entries: I) -> Vec<String>
where
    I: IntoIterator<Item = &'a String>,
{
    let mut result = Vec::new();
    for entry in entries {
        for part in entry.split(',') {
            let feature = part.trim();
            if !feature.is_empty() {
                result.push(feature.to_owned());
            }
        }
    }
    result
}

/// `ParseVariations`: each entry is "axis=value", and a single line may carry
/// several axes separated by commas ("wght=600,opsz=12").
pub fn parse_variations(entries: &[String]) -> Vec<FontVariation> {
    let mut result = Vec::new();
    for entry in entries {
        for part in entry.split(',') {
            let Some(equals) = part.find('=') else { continue };
            if equals == 0 {
                continue;
            }
            let axis = part[..equals].trim();
            if axis.is_empty() {
                continue;
            }
            let Some(value) = parse_f32_csharp(part[equals + 1..].trim()) else {
                continue;
            };
            result.push(FontVariation {
                axis: axis.to_lowercase(),
                value,
            });
        }
    }
    result
}

/// `ApplySyntheticStyle`: "font-synthetic-style" tokens applied in order.
pub fn parse_synthetic_style(entries: &[String]) -> SyntheticStyle {
    let mut style = SyntheticStyle::default();
    for entry in entries {
        for raw in entry.split([',', ' ', '\t']) {
            if raw.is_empty() {
                continue;
            }
            match raw.trim().to_lowercase().as_str() {
                "bold" => style.bold = true,
                "no-bold" => style.bold = false,
                "italic" => style.italic = true,
                "no-italic" => style.italic = false,
                "bold-italic" => style.bold_italic = true,
                "no-bold-italic" => style.bold_italic = false,
                _ => {}
            }
        }
    }
    style
}

/// `ParseKeyRemaps`: reports lines naming an unknown modifier instead of
/// dropping them silently — a typo here changes how every chord behaves.
pub fn parse_key_remaps(
    entries: &[String],
    diagnostics: &mut Vec<ConfigDiagnostic>,
) -> Vec<KeyRemap> {
    let mut result = Vec::with_capacity(entries.len());
    for entry in entries {
        match parse_remap(entry) {
            Ok(remap) => result.push(remap),
            Err(error) => diagnostics.push(ConfigDiagnostic {
                line: 0,
                severity: DiagnosticSeverity::Warning,
                key: "key-remap".to_owned(),
                message: error,
            }),
        }
    }
    result
}

/// `ParseEnvironment`: "NAME=VALUE" entries; the name is trimmed, the value
/// keeps its raw text.
pub fn parse_environment(entries: &[String]) -> Vec<(String, String)> {
    let mut result = Vec::new();
    for entry in entries {
        let Some(equals) = entry.find('=') else { continue };
        if equals == 0 {
            continue;
        }
        result.push((entry[..equals].trim().to_owned(), entry[equals + 1..].to_owned()));
    }
    result
}

// ---------------------------------------------------------------------------
// Token helpers
// ---------------------------------------------------------------------------

/// Splits a feature list on comma/space/tab, dropping empty tokens.
fn split_feature_tokens(value: &str) -> Vec<String> {
    value
        .split([',', ' ', '\t'])
        .filter(|t| !t.is_empty())
        .map(|t| t.trim().to_lowercase())
        .collect()
}

/// Splits a leading "no-" negation from a feature token.
fn split_negation(token: &str) -> (bool, String) {
    if let Some(rest) = token.strip_prefix("no-") {
        (false, rest.to_owned())
    } else {
        (true, token.to_owned())
    }
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn language_parsing() {
        assert_eq!(parse_language(Some(" zh-CN ")), Some(Language::Chinese));
        assert_eq!(parse_language(Some("en")), Some(Language::English));
        assert_eq!(parse_language(Some("fr")), None);
        assert_eq!(parse_language(Some("  ")), None);
        assert_eq!(parse_language(None), None);
    }

    #[test]
    fn simplified_chinese_cultures() {
        assert!(is_simplified_chinese(Some("zh")));
        assert!(is_simplified_chinese(Some("zh-CN")));
        assert!(is_simplified_chinese(Some("zh-Hans")));
        assert!(is_simplified_chinese(Some("ZH-SG")));
        assert!(!is_simplified_chinese(Some("zh-TW")));
        assert!(!is_simplified_chinese(Some("zh-HK")));
        assert!(!is_simplified_chinese(Some("zh-Hant")));
        assert!(!is_simplified_chinese(Some("en-US")));
        assert!(!is_simplified_chinese(Some("")));
        assert!(!is_simplified_chinese(None));
    }

    #[test]
    fn metric_adjust() {
        let pixels = try_parse_adjust("3").unwrap();
        assert_eq!(pixels, MetricAdjust { is_percent: false, amount: 3.0 });
        assert!((pixels.apply(10.0) - 13.0).abs() < 1e-6);
        let percent = try_parse_adjust("-10%").unwrap();
        assert!(percent.is_percent);
        assert!((percent.delta(200.0) - (-20.0)).abs() < 1e-4);
        // A pixel amount divides by the rasterization scale.
        assert!((pixels.apply_scaled(10.0, 2.0) - 11.5).abs() < 1e-6);
        assert!(try_parse_adjust("").is_none());
        assert!(try_parse_adjust("x").is_none());
        // .NET NumberStyles.Float rejects Infinity; so does the port.
        assert!(try_parse_adjust("inf").is_none());
    }

    #[test]
    fn bool_and_enumerations() {
        assert_eq!(try_parse_bool(" ON "), Some(true));
        assert_eq!(try_parse_bool("0"), Some(false));
        assert_eq!(try_parse_bool("maybe"), None);

        assert_eq!(parse_shader_animation(Some("off")), "false");
        assert_eq!(parse_shader_animation(Some("ALWAYS")), "always");
        assert_eq!(parse_shader_animation(Some("junk")), "true");
        assert_eq!(parse_shader_animation(None), "true");

        assert_eq!(normalize_image_position(Some("Top-Right")), "top-right");
        assert_eq!(normalize_image_position(Some("bogus")), "center");
        assert_eq!(normalize_image_fit(Some("COVER")), "cover");
        assert_eq!(normalize_image_fit(None), "contain");

        assert_eq!(parse_window_backdrop(Some("Mica-Alt")), "micaalt");
        assert_eq!(parse_window_backdrop(Some("ACRYLIC")), "acrylic");
        assert_eq!(parse_window_backdrop(Some("nope")), "acrylic");
        assert_eq!(parse_window_backdrop(None), "acrylic");

        assert!(parse_fullscreen(Some("non-native:visible-menu")));
        assert!(parse_fullscreen(Some("TRUE")));
        assert!(!parse_fullscreen(Some("off")));
        assert!(!parse_fullscreen(Some("vrai")));

        assert_eq!(normalize_confirm_close(Some("ALWAYS")), "always");
        assert_eq!(normalize_middle_click(Some("ignore")), "ignore");
        assert_eq!(normalize_middle_click(None), "primary-paste");
        assert_eq!(normalize_right_click(Some("copy-or-paste")), "copy-or-paste");
        assert_eq!(normalize_shift_capture(Some("never")), "never");
        assert_eq!(normalize_notify_mode(Some("unfocused")), "unfocused");
        assert_eq!(normalize_notify_mode(None), "never");
    }

    #[test]
    fn colors_and_search() {
        assert_eq!(try_parse_color("#FF0000"), Some(Rgb::new(255, 0, 0)));
        assert_eq!(try_parse_color("282c34"), Some(Rgb::new(0x28, 0x2c, 0x34)));
        assert_eq!(try_parse_color("RED"), Some(Rgb::new(255, 0, 0)));
        assert_eq!(try_parse_color("nope"), None);

        let explicit = parse_search_color(Some("#FF0000"));
        assert_eq!(explicit.kind, SearchColorKind::Explicit);
        assert_eq!(explicit.value, Rgb::new(255, 0, 0));
        assert_eq!(
            parse_search_color(Some("cell-foreground")).kind,
            SearchColorKind::CellForeground
        );
        assert_eq!(parse_search_color(Some("junk")).kind, SearchColorKind::Default);
        assert_eq!(parse_search_color(None).kind, SearchColorKind::Default);
    }

    #[test]
    fn scroll_and_copy_on_select() {
        assert_eq!(parse_scroll_multiplier(None), 3.0);
        assert_eq!(parse_scroll_multiplier(Some("2")), 2.0);
        assert_eq!(parse_scroll_multiplier(Some("precision:1,discrete:5")), 5.0);
        assert_eq!(parse_scroll_multiplier(Some("precision=1,discrete=5")), 3.0);
        assert_eq!(parse_scroll_multiplier(Some("precision=1")), 3.0);

        assert!(parse_copy_on_select(Some("BOTH")));
        assert!(parse_copy_on_select(Some("clipboard")));
        assert!(!parse_copy_on_select(Some("primary")));
        assert!(!parse_copy_on_select(None));
    }

    #[test]
    fn shell_integration_notices() {
        let mut diagnostics = Vec::new();
        assert_eq!(normalize_shell_integration(Some("PWSH"), &mut diagnostics), "powershell");
        assert_eq!(normalize_shell_integration(Some("Auto"), &mut diagnostics), "detect");
        assert_eq!(normalize_shell_integration(Some("none"), &mut diagnostics), "none");
        assert_eq!(normalize_shell_integration(Some("zsh"), &mut diagnostics), "zsh");
        assert_eq!(diagnostics.len(), 1);
        assert_eq!(diagnostics[0].severity, DiagnosticSeverity::Notice);
        assert_eq!(diagnostics[0].message, "zsh integration is not available on Windows");
        // Unknown names fall back to detect without a diagnostic.
        assert_eq!(normalize_shell_integration(Some("ksh"), &mut diagnostics), "detect");
        assert_eq!(diagnostics.len(), 1);
    }

    #[test]
    fn feature_lists() {
        assert_eq!(parse_notify_action(Some("no-bell,notify")), (false, true));
        assert_eq!(parse_notify_action(None), (true, true));
        assert_eq!(parse_program_status_notify(Some("block,no-done")), (true, false, true));
        assert_eq!(parse_program_status_notify(Some("")), (true, true, true));

        let bell = parse_bell_features(Some("audio,system,no-title"));
        assert!(bell.audio && bell.system && !bell.title);
        assert!(bell.attention && !bell.border);

        assert_eq!(parse_xt_checksum_extension(None), 0);
        assert_eq!(parse_xt_checksum_extension(Some("no-attributes")), 2);
        assert_eq!(parse_xt_checksum_extension(Some("undrawn,full,no-trim")), 4 | 8 | 16);

        assert_eq!(parse_scroll_to_bottom(None), (true, false));
        assert_eq!(parse_scroll_to_bottom(Some("output")), (true, true));
        assert_eq!(parse_scroll_to_bottom(Some("no-keystroke,output")), (false, true));
    }

    #[test]
    fn durations() {
        let fallback = Duration::from_secs(7);
        assert_eq!(parse_duration(None, fallback), fallback);
        assert_eq!(parse_duration(Some("junk"), fallback), fallback);
        assert_eq!(parse_duration(Some("45s"), fallback), Duration::from_secs(45));
        assert_eq!(parse_duration(Some("1h30m"), fallback), Duration::from_secs(5400));
        assert_eq!(parse_duration(Some("500ms"), fallback), Duration::from_millis(500));
        assert_eq!(parse_duration(Some("1h 30m"), fallback), Duration::from_secs(5400));
        assert_eq!(parse_duration(Some("1unknown,5s"), fallback), Duration::from_secs(5));
        assert_eq!(parse_duration(Some("0s"), fallback), Duration::from_secs(0));
    }

    #[test]
    fn codepoint_maps() {
        let maps = parse_codepoint_maps(&[
            "U+2500=U+002D".to_owned(),
            "U+2500-U+257F=SUM".to_owned(),
            "junk".to_owned(),
            "U+257F-U+2500=X".to_owned(),
        ]);
        assert_eq!(maps.len(), 3);
        assert_eq!(maps[0].start, 0x2500);
        assert_eq!(maps[0].end, 0x2500);
        assert_eq!(maps[0].replacement, "-");
        assert_eq!(maps[1].replacement, "SUM");
        // A reversed range normalizes to min/max.
        assert_eq!(maps[2].start, 0x2500);
        assert_eq!(maps[2].end, 0x257F);

        let text = apply_clipboard_codepoint_map("\u{2500}\u{257F}", &maps);
        // 0x2500 hits the later range entry ("SUM"); 0x257F also hits it.
        assert_eq!(text, "XX");

        assert_eq!(try_parse_codepoint("0x41"), Some(0x41));
        assert_eq!(try_parse_codepoint("u+10ffff"), Some(0x10FFFF));
        assert_eq!(try_parse_codepoint("U+110000"), None);
        assert_eq!(try_parse_codepoint("41"), None);
        assert_eq!(try_parse_codepoint("SUM"), None);
    }

    #[test]
    fn families_features_variations() {
        let families = parse_families(&[
            "JetBrains Mono".to_owned(),
            " jetbrains mono ".to_owned(),
            "".to_owned(),
            "Consolas".to_owned(),
        ]);
        assert_eq!(families, vec!["JetBrains Mono", "Consolas"]);

        let features = parse_font_features(&["ss01, -calt".to_owned(), "liga".to_owned()]);
        assert_eq!(features, vec!["ss01", "-calt", "liga"]);

        let variations = parse_variations(&["wght=600,opsz=12".to_owned(), "slnt=-5".to_owned()]);
        assert_eq!(variations.len(), 3);
        assert_eq!(variations[0].axis, "wght");
        assert_eq!(variations[0].value, 600.0);
        assert_eq!(variations[2].axis, "slnt");
        assert_eq!(variations[2].value, -5.0);

        let style = parse_synthetic_style(&["no-bold".to_owned(), "italic".to_owned()]);
        assert!(!style.bold && style.italic && style.bold_italic);
        assert!(parse_synthetic_style(&[]).bold);
    }

    #[test]
    fn font_codepoint_maps() {
        let maps = parse_font_codepoint_maps(&[
            "U+E000-U+F8FF=Symbols Nerd Font".to_owned(),
            "U+2500=Consolas".to_owned(),
        ]);
        assert_eq!(maps.len(), 2);
        assert_eq!(maps[0].family, "Symbols Nerd Font");
        assert_eq!(maps[1].start, 0x2500);
    }

    #[test]
    fn key_remap_diagnostics() {
        let mut diagnostics = Vec::new();
        let remaps = parse_key_remaps(
            &["ctrl+a=ctrl+b".to_owned(), "bogus-modifier+a=b".to_owned()],
            &mut diagnostics,
        );
        // The invalid line is reported, not silently dropped.
        assert!(!diagnostics.is_empty());
        assert_eq!(diagnostics[0].severity, DiagnosticSeverity::Warning);
        assert_eq!(diagnostics[0].key, "key-remap");
        assert!(remaps.len() <= 1);
    }

    #[test]
    fn environment_entries() {
        let env = parse_environment(&[
            "FOO=bar".to_owned(),
            " PATH = /usr/bin:/bin ".to_owned(),
            "novalue".to_owned(),
            "=empty".to_owned(),
        ]);
        assert_eq!(env.len(), 2);
        assert_eq!(env[0], ("FOO".to_owned(), "bar".to_owned()));
        // The name is trimmed; the value keeps its raw text.
        assert_eq!(env[1], ("PATH".to_owned(), " /usr/bin:/bin ".to_owned()));
    }
}
