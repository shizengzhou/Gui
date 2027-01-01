//! macOS config DTOs and value parsers (`Gui.Core/Config/MacConfigTypes.cs`).

use serde::{Deserialize, Serialize};

use crate::theme::color::{self, Rgb};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
pub struct MacRgb {
    pub r: u8,
    pub g: u8,
    pub b: u8,
}

impl MacRgb {
    pub fn new(r: u8, g: u8, b: u8) -> Self {
        Self { r, g, b }
    }
    pub fn from_rgb(color: Rgb) -> Self {
        Self::new(color.r, color.g, color.b)
    }
    pub fn to_rgb(self) -> Rgb {
        Rgb::new(self.r, self.g, self.b)
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacConfigDiagnostic {
    pub severity: String,
    pub file: Option<String>,
    pub line: Option<i32>,
    pub key: Option<String>,
    pub message: String,
}

impl MacConfigDiagnostic {
    pub fn error(
        file: Option<String>,
        line: Option<i32>,
        key: Option<String>,
        message: impl Into<String>,
    ) -> Self {
        Self {
            severity: "error".to_string(),
            file,
            line,
            key,
            message: message.into(),
        }
    }
    pub fn warning(
        file: Option<String>,
        line: Option<i32>,
        key: Option<String>,
        message: impl Into<String>,
    ) -> Self {
        Self {
            severity: "warning".to_string(),
            file,
            line,
            key,
            message: message.into(),
        }
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacRawEntry {
    pub value: String,
    pub file: Option<String>,
    pub line: i32,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacMetricAdjust {
    pub is_percent: bool,
    pub amount: f64,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacColorChoice {
    pub kind: String,
    pub color: Option<MacRgb>,
}

impl MacColorChoice {
    fn color(rgb: Rgb) -> Self {
        Self {
            kind: "color".to_string(),
            color: Some(MacRgb::from_rgb(rgb)),
        }
    }
    fn cell_foreground() -> Self {
        Self {
            kind: "cellForeground".to_string(),
            color: None,
        }
    }
    fn cell_background() -> Self {
        Self {
            kind: "cellBackground".to_string(),
            color: None,
        }
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacFontVariation {
    pub id: String,
    pub value: f64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacFontSyntheticStyle {
    pub bold: bool,
    pub italic: bool,
    pub bold_italic: bool,
}

impl Default for MacFontSyntheticStyle {
    fn default() -> Self {
        Self {
            bold: true,
            italic: true,
            bold_italic: true,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacBackgroundBlur {
    pub kind: String,
    pub radius: i32,
}

impl Default for MacBackgroundBlur {
    fn default() -> Self {
        Self {
            kind: "disabled".to_string(),
            radius: 0,
        }
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacFontCodepointEntry {
    pub lower: u32,
    pub upper: u32,
    pub family: String,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacClipboardMapEntry {
    pub lower: u32,
    pub upper: u32,
    pub replacement_kind: String,
    pub replacement_codepoint: u32,
    pub replacement: String,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacInputSource {
    pub kind: String,
    pub path: String,
    pub base64: String,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacCommandSpec {
    pub kind: String,
    pub shell: String,
    pub direct: Option<Vec<String>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacNotifyAction {
    pub bell: bool,
    pub notify: bool,
}

impl Default for MacNotifyAction {
    fn default() -> Self {
        Self {
            bell: true,
            notify: false,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacScrollToBottom {
    pub keystroke: bool,
    pub output: bool,
}

impl Default for MacScrollToBottom {
    fn default() -> Self {
        Self {
            keystroke: true,
            output: false,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacMouseScrollMultiplier {
    pub precision: f64,
    pub discrete: f64,
}

impl Default for MacMouseScrollMultiplier {
    fn default() -> Self {
        Self {
            precision: 1.0,
            discrete: 3.0,
        }
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacSplitPreserveZoom {
    pub navigation: bool,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", default)]
pub struct MacPaletteOverride {
    pub index: i32,
    pub color: MacRgb,
}

// ---------------- value parsers ----------------

pub fn strip_outer_quotes(value: &str) -> &str {
    if value.len() >= 2 && value.starts_with('"') && value.ends_with('"') {
        &value[1..value.len() - 1]
    } else {
        value
    }
}

pub fn strict_bool(raw: &str) -> Option<bool> {
    match raw.trim() {
        "1" | "t" | "T" | "true" | "yes" | "on" => Some(true),
        "0" | "f" | "F" | "false" | "no" | "off" => Some(false),
        _ => None,
    }
}

pub fn normalized_bool(raw: &str) -> Option<bool> {
    match raw.trim().to_lowercase().as_str() {
        "true" | "yes" | "1" | "on" | "t" => Some(true),
        "false" | "no" | "0" | "off" | "f" => Some(false),
        _ => None,
    }
}

pub fn parse_bool(raw: &str, fallback: bool) -> bool {
    match raw.to_lowercase().as_str() {
        "true" | "yes" | "1" | "on" => true,
        "false" | "no" | "0" | "off" => false,
        _ => fallback,
    }
}

pub fn try_double(raw: &str) -> Option<f64> {
    raw.trim().parse::<f64>().ok()
}

pub fn try_int(raw: &str) -> Option<i32> {
    raw.trim().parse::<i32>().ok()
}

pub fn parse_metric_adjust(raw: &str) -> Option<MacMetricAdjust> {
    let text = raw.trim();
    if text.is_empty() {
        return None;
    }
    let percent = text.ends_with('%');
    let body = if percent {
        text[..text.len() - 1].trim()
    } else {
        text
    };
    let amount = try_double(body)?;
    Some(MacMetricAdjust {
        is_percent: percent,
        amount,
    })
}

pub fn parse_font_style(raw: &str) -> String {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return "default".to_string();
    }
    let lower = trimmed.to_lowercase();
    if lower == "default" || lower == "false" {
        return lower;
    }
    trimmed.to_string()
}

pub fn parse_font_synthetic_style(raw: &str) -> MacFontSyntheticStyle {
    let mut style = MacFontSyntheticStyle::default();
    let lower = raw.trim().to_lowercase();
    if lower == "true" {
        return style;
    }
    if lower == "false" {
        return MacFontSyntheticStyle {
            bold: false,
            italic: false,
            bold_italic: false,
        };
    }
    for part in lower.split(',') {
        let mut token = part.trim();
        let enabled = if let Some(rest) = token.strip_prefix("no-") {
            token = rest;
            false
        } else {
            true
        };
        match token {
            "bold" => style.bold = enabled,
            "italic" => style.italic = enabled,
            "bold-italic" => style.bold_italic = enabled,
            _ => {}
        }
    }
    style
}

pub fn parse_font_variation(text: &str) -> Option<MacFontVariation> {
    let equals = text.find('=')?;
    let key = text[..equals].trim();
    let raw_value = text[equals + 1..].trim();
    if key.chars().count() != 4 {
        return None;
    }
    if key.chars().any(|ch| {
        let v = ch as u32;
        !(0x20..=0x7E).contains(&v)
    }) {
        return None;
    }
    let value = try_double(raw_value)?;
    if value.is_nan() || value.is_infinite() {
        return None;
    }
    Some(MacFontVariation {
        id: key.to_string(),
        value,
    })
}

pub fn parse_background_blur(value: &str) -> Option<MacBackgroundBlur> {
    let lower = value.trim().to_lowercase();
    match lower.as_str() {
        "false" | "no" | "0" | "off" => Some(MacBackgroundBlur {
            kind: "disabled".to_string(),
            radius: 0,
        }),
        "true" | "yes" | "on" => Some(MacBackgroundBlur {
            kind: "enabled".to_string(),
            radius: 20,
        }),
        "macos-glass-regular" => Some(MacBackgroundBlur {
            kind: "macosGlassRegular".to_string(),
            radius: 20,
        }),
        "macos-glass-clear" => Some(MacBackgroundBlur {
            kind: "macosGlassClear".to_string(),
            radius: 20,
        }),
        _ => {
            let radius = lower.parse::<i32>().ok()?;
            if !(0..=255).contains(&radius) {
                return None;
            }
            if radius == 0 {
                Some(MacBackgroundBlur {
                    kind: "disabled".to_string(),
                    radius: 0,
                })
            } else {
                Some(MacBackgroundBlur {
                    kind: "enabled".to_string(),
                    radius,
                })
            }
        }
    }
}

pub fn parse_color_choice(text: &str) -> Option<MacColorChoice> {
    let trimmed = text.trim();
    if trimmed.is_empty() {
        return None;
    }
    match trimmed.to_lowercase().as_str() {
        "cell-foreground" => Some(MacColorChoice::cell_foreground()),
        "cell-background" => Some(MacColorChoice::cell_background()),
        _ => color::parse_color(trimmed).map(MacColorChoice::color),
    }
}

pub fn try_parse_bell_features(raw: &str) -> Option<(bool, bool, bool, bool, bool)> {
    let mut system = false;
    let mut audio = false;
    let mut attention = true;
    let mut title = true;
    let mut border = false;
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Some((system, audio, attention, title, border));
    }
    if let Some(flag) = strict_bool(trimmed) {
        return Some((flag, flag, flag, flag, flag));
    }
    for part in trimmed.split(',') {
        let mut token = part.trim().to_lowercase();
        let enabled = if let Some(rest) = token.strip_prefix("no-") {
            token = rest.to_string();
            false
        } else {
            true
        };
        match token.as_str() {
            "system" => system = enabled,
            "audio" => audio = enabled,
            "attention" => attention = enabled,
            "title" => title = enabled,
            "border" => border = enabled,
            _ => return None,
        }
    }
    Some((system, audio, attention, title, border))
}

pub fn try_parse_notify_action(raw: &str) -> Option<MacNotifyAction> {
    let mut action = MacNotifyAction::default();
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Some(action);
    }
    if let Some(flag) = strict_bool(trimmed) {
        return Some(MacNotifyAction {
            bell: flag,
            notify: flag,
        });
    }
    for part in trimmed.split(',') {
        let mut token = part.trim();
        let enabled = if let Some(rest) = token.strip_prefix("no-") {
            token = rest;
            false
        } else {
            true
        };
        match token {
            "bell" => action.bell = enabled,
            "notify" => action.notify = enabled,
            _ => return None,
        }
    }
    Some(action)
}

pub fn parse_duration(raw: &str) -> Option<u64> {
    let bytes = raw.as_bytes();
    let mut index = 0usize;
    let is_ws = |b: u8| matches!(b, 0x20 | 0x09 | 0x0A | 0x0B | 0x0C | 0x0D);
    let mut total: Option<u64> = None;
    while index < bytes.len() {
        while index < bytes.len() && is_ws(bytes[index]) {
            index += 1;
        }
        if index >= bytes.len() {
            break;
        }
        let number_start = index;
        while index < bytes.len() && bytes[index].is_ascii_digit() {
            index += 1;
        }
        if index == number_start {
            return None;
        }
        let mut number = 0u64;
        for &b in &bytes[number_start..index] {
            let digit = u64::from(b - b'0');
            if number > (u64::MAX - digit) / 10 {
                return None;
            }
            number = number * 10 + digit;
        }
        while index < bytes.len() && is_ws(bytes[index]) {
            index += 1;
        }
        if index >= bytes.len() {
            if number == 0 {
                total = Some(0);
                break;
            }
            return None;
        }
        let units: [(&str, u64); 10] = [
            ("y", 365 * 86_400 * 1_000_000_000),
            ("w", 7 * 86_400 * 1_000_000_000),
            ("d", 86_400 * 1_000_000_000),
            ("h", 3_600 * 1_000_000_000),
            ("m", 60 * 1_000_000_000),
            ("s", 1_000_000_000),
            ("ms", 1_000_000),
            ("µs", 1_000),
            ("us", 1_000),
            ("ns", 1),
        ];
        let mut matched: Option<(u64, usize)> = None;
        for (name, factor) in units {
            let unit_bytes = name.as_bytes();
            if index + unit_bytes.len() > bytes.len() {
                continue;
            }
            if &bytes[index..index + unit_bytes.len()] != unit_bytes {
                continue;
            }
            if matched.map_or(true, |(_, len)| unit_bytes.len() > len) {
                matched = Some((factor, unit_bytes.len()));
            }
        }
        let Some((factor, length)) = matched else {
            return None;
        };
        index += length;
        let product = if number > u64::MAX / factor {
            u64::MAX
        } else {
            number * factor
        };
        let current = total.unwrap_or(0);
        total = Some(if current > u64::MAX - product {
            u64::MAX
        } else {
            current + product
        });
    }
    total
}

pub fn parse_command_spec(raw: &str) -> Option<MacCommandSpec> {
    let trimmed = raw.trim_matches(' ');
    if trimmed.is_empty() {
        return None;
    }
    if let Some(colon) = trimmed.find(':') {
        let prefix = &trimmed[..colon];
        let remainder = &trimmed[colon + 1..];
        if prefix == "direct" {
            let args: Vec<String> = remainder
                .split(' ')
                .filter(|part| !part.is_empty())
                .map(str::to_string)
                .collect();
            if args.is_empty() {
                return None;
            }
            return Some(MacCommandSpec {
                kind: "direct".to_string(),
                shell: String::new(),
                direct: Some(args),
            });
        }
        if prefix == "shell" {
            let command = remainder.trim_matches(' ');
            if command.is_empty() {
                return None;
            }
            return Some(MacCommandSpec {
                kind: "shell".to_string(),
                shell: command.to_string(),
                direct: None,
            });
        }
    }
    Some(MacCommandSpec {
        kind: "shell".to_string(),
        shell: trimmed.to_string(),
        direct: None,
    })
}

pub enum InputSourceError {
    InvalidEscape,
    Invalid,
}

pub fn parse_input_source(raw: &str) -> Result<MacInputSource, InputSourceError> {
    let mut tag = "raw";
    let mut body = raw;
    if let Some(colon) = raw.find(':') {
        let candidate = raw[..colon].trim();
        if candidate == "raw" || candidate == "path" {
            tag = candidate;
            body = &raw[colon + 1..];
        }
    }
    if tag == "path" {
        let path_body = strip_outer_quotes(body);
        let data = super::config_string::try_parse_bytes(path_body)
            .map_err(|_| InputSourceError::InvalidEscape)?;
        let path = String::from_utf8(data).map_err(|_| InputSourceError::Invalid)?;
        return Ok(MacInputSource {
            kind: "path".to_string(),
            path,
            base64: String::new(),
        });
    }
    let raw_bytes =
        super::config_string::try_parse_bytes(body).map_err(|_| InputSourceError::InvalidEscape)?;
    Ok(MacInputSource {
        kind: "raw".to_string(),
        path: String::new(),
        base64: base64_encode(&raw_bytes),
    })
}

fn clamp_scroll(value: f64) -> f64 {
    10_000.0f64.min(0.01f64.max(value))
}

pub fn try_parse_mouse_scroll_multiplier(raw: &str) -> Option<MacMouseScrollMultiplier> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Some(MacMouseScrollMultiplier::default());
    }
    if let Some(single) = try_double(trimmed) {
        if single.is_nan() || single.is_infinite() {
            return None;
        }
        let clamped = clamp_scroll(single);
        return Some(MacMouseScrollMultiplier {
            precision: clamped,
            discrete: clamped,
        });
    }
    if !trimmed.contains(':') {
        return None;
    }
    let mut result = MacMouseScrollMultiplier::default();
    for entry in trimmed.split(',') {
        let token = entry.trim();
        if token.is_empty() {
            return None;
        }
        let colon = token.find(':')?;
        let key = token[..colon].trim();
        let number = token[colon + 1..].trim();
        let value = try_double(number)?;
        if value.is_nan() || value.is_infinite() {
            return None;
        }
        match key {
            "precision" => result.precision = clamp_scroll(value),
            "discrete" => result.discrete = clamp_scroll(value),
            _ => return None,
        }
    }
    Some(result)
}

pub fn try_parse_decoration(raw: &str) -> Result<String, ()> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Ok("auto".to_string());
    }
    if let Some(flag) = strict_bool(trimmed) {
        return Ok(if flag { "auto" } else { "none" }.to_string());
    }
    match trimmed.to_lowercase().as_str() {
        "auto" | "client" | "server" | "none" => Ok(trimmed.to_lowercase()),
        _ => Err(()),
    }
}

pub fn try_parse_fullscreen(raw: &str) -> Result<String, ()> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Ok("false".to_string());
    }
    if let Some(flag) = strict_bool(trimmed) {
        return Ok(if flag { "true" } else { "false" }.to_string());
    }
    match trimmed.to_lowercase().as_str() {
        "false" | "true" | "non-native" | "non-native-visible-menu" | "non-native-padded-notch" => {
            Ok(trimmed.to_lowercase())
        }
        _ => Err(()),
    }
}

pub fn try_parse_window_subtitle(raw: &str) -> Result<String, ()> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Ok("false".to_string());
    }
    let lower = trimmed.to_lowercase();
    if lower == "false" || lower == "working-directory" {
        Ok(lower)
    } else {
        Err(())
    }
}

pub fn try_parse_split_preserve_zoom(raw: &str) -> Option<MacSplitPreserveZoom> {
    let mut result = MacSplitPreserveZoom::default();
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Some(result);
    }
    if let Some(flag) = strict_bool(trimmed) {
        result.navigation = flag;
        return Some(result);
    }
    for part in trimmed.split(',') {
        let mut token = part.trim();
        let enabled = if let Some(rest) = token.strip_prefix("no-") {
            token = rest;
            false
        } else {
            true
        };
        if token != "navigation" {
            return None;
        }
        result.navigation = enabled;
    }
    Some(result)
}

fn is_hex_char(ch: char) -> bool {
    ch.is_ascii_hexdigit()
}

pub fn try_parse_codepoint_ranges(key: &str, require_prefix: bool) -> Option<Vec<(u32, u32)>> {
    let bytes = key.as_bytes();
    let mut index = 0usize;
    let mut result: Vec<(u32, u32)> = Vec::new();
    let is_space = |b: u8| b == b' ' || b == b'\t';
    let parse_codepoint = |index: &mut usize, require: bool| -> Option<u32> {
        if *index < bytes.len() && bytes[*index] == b'U' {
            *index += 1;
            if *index >= bytes.len() || bytes[*index] != b'+' {
                return None;
            }
            *index += 1;
        } else if require {
            return None;
        }
        let start = *index;
        while *index < bytes.len() && bytes[*index].is_ascii_hexdigit() {
            *index += 1;
        }
        if *index == start {
            return None;
        }
        let text = std::str::from_utf8(&bytes[start..*index]).ok()?;
        let value = u32::from_str_radix(text, 16).ok()?;
        if value > 0x10FFFF {
            return None;
        }
        Some(value)
    };
    let skip_spaces = |index: &mut usize| {
        while *index < bytes.len() && is_space(bytes[*index]) {
            *index += 1;
        }
    };
    skip_spaces(&mut index);
    if index >= bytes.len() {
        return None;
    }
    while index < bytes.len() {
        let lower = parse_codepoint(&mut index, require_prefix)?;
        skip_spaces(&mut index);
        if index >= bytes.len() {
            result.push((lower, lower));
            break;
        }
        if bytes[index] == b'-' {
            index += 1;
            skip_spaces(&mut index);
            let upper = parse_codepoint(&mut index, false)?;
            if lower > upper {
                return None;
            }
            skip_spaces(&mut index);
            if index < bytes.len() && bytes[index] != b',' {
                return None;
            }
            result.push((lower, upper));
            if index < bytes.len() {
                index += 1;
                skip_spaces(&mut index);
                if index >= bytes.len() {
                    return None;
                }
            }
            continue;
        }
        if index >= bytes.len() || bytes[index] != b',' {
            return None;
        }
        index += 1;
        skip_spaces(&mut index);
        if index >= bytes.len() {
            return None;
        }
        result.push((lower, lower));
    }
    if result.is_empty() {
        None
    } else {
        Some(result)
    }
}

pub fn try_parse_font_codepoint_map(value: &str) -> Option<Vec<MacFontCodepointEntry>> {
    let trimmed = value.trim();
    let equals = trimmed.find('=')?;
    let key = trimmed[..equals].trim();
    let mut family = trimmed[equals + 1..].trim();
    family = strip_outer_quotes(family);
    if key.is_empty() || family.is_empty() {
        return None;
    }
    let ranges = try_parse_codepoint_ranges(key, true)?;
    Some(
        ranges
            .into_iter()
            .map(|(lower, upper)| MacFontCodepointEntry {
                lower,
                upper,
                family: family.to_string(),
            })
            .collect(),
    )
}

pub fn try_parse_clipboard_codepoint_map(value: &str) -> Option<Vec<MacClipboardMapEntry>> {
    let equals = value.find('=')?;
    let key = value[..equals].trim_matches([' ', '\t']);
    let replacement_text = value[equals + 1..].trim_matches([' ', '\t']);
    if key.is_empty() {
        return None;
    }
    let mut replacement_kind = "string".to_string();
    let mut replacement_codepoint = 0u32;
    let mut replacement_string = String::new();
    if let Some(hex) = replacement_text.strip_prefix("U+") {
        if hex.is_empty() || !hex.chars().all(is_hex_char) {
            return None;
        }
        let code = u32::from_str_radix(hex, 16).ok()?;
        if code > 0x10FFFF || (0xD800..=0xDFFF).contains(&code) {
            return None;
        }
        replacement_kind = "codepoint".to_string();
        replacement_codepoint = code;
    } else {
        replacement_string = replacement_text.to_string();
    }
    let ranges = try_parse_codepoint_ranges(key, true)?;
    Some(
        ranges
            .into_iter()
            .map(|(lower, upper)| MacClipboardMapEntry {
                lower,
                upper,
                replacement_kind: replacement_kind.clone(),
                replacement_codepoint,
                replacement: replacement_string.clone(),
            })
            .collect(),
    )
}

pub fn parse_config_string(raw: &str) -> String {
    let trimmed = raw.trim();
    if trimmed.len() < 2 || !trimmed.starts_with('"') || !trimmed.ends_with('"') {
        return raw.to_string();
    }
    let body = trimmed[1..trimmed.len() - 1].as_bytes();
    let mut output: Vec<u8> = Vec::new();
    let mut index = 0usize;
    let hex = |b: u8| -> i32 {
        match b {
            b'0'..=b'9' => i32::from(b - b'0'),
            b'A'..=b'F' => i32::from(b - b'A' + 10),
            b'a'..=b'f' => i32::from(b - b'a' + 10),
            _ => -1,
        }
    };
    while index < body.len() {
        let value = body[index];
        if value != b'\\' || index + 1 >= body.len() {
            output.push(value);
            index += 1;
            continue;
        }
        index += 1;
        let escape = body[index];
        index += 1;
        match escape {
            b'n' => output.push(10),
            b'r' => output.push(13),
            b't' => output.push(9),
            b'\\' => output.push(92),
            b'"' => output.push(34),
            b'\'' => output.push(39),
            b'0' => output.push(0),
            b'x' => {
                if index + 1 < body.len() && hex(body[index]) >= 0 && hex(body[index + 1]) >= 0 {
                    output.push(((hex(body[index]) << 4) | hex(body[index + 1])) as u8);
                    index += 2;
                } else {
                    output.push(b'x');
                }
            }
            b'u' if index + 1 < body.len() && body[index] == b'{' => {
                let mut j = index + 1;
                let mut code = 0u32;
                let mut valid = false;
                while j < body.len() && body[j] != b'}' {
                    let digit = hex(body[j]);
                    if digit < 0 || code > (0x10FFFF >> 4) {
                        valid = false;
                        break;
                    }
                    code = (code << 4) | (digit as u32);
                    valid = true;
                    j += 1;
                }
                if valid && j < body.len() && body[j] == b'}' && is_scalar(code) {
                    if let Some(ch) = char::from_u32(code) {
                        let mut buf = [0u8; 4];
                        output.extend_from_slice(ch.encode_utf8(&mut buf).as_bytes());
                        index = j + 1;
                        continue;
                    }
                }
                output.push(b'u');
            }
            _ => output.push(escape),
        }
    }
    String::from_utf8(output).unwrap_or_default()
}

fn is_scalar(codepoint: u32) -> bool {
    codepoint <= 0x10FFFF && !(0xD800..=0xDFFF).contains(&codepoint)
}

pub fn normalize_shell_mode(value: &str) -> String {
    let text = value.trim().to_lowercase();
    match text.as_str() {
        "" | "detect" | "auto" | "true" => "detect".to_string(),
        "none" | "false" => "none".to_string(),
        "nu" | "nushell" => "nushell".to_string(),
        _ => text,
    }
}

pub struct ShellFeatures {
    pub cursor: bool,
    pub cursor_steady: bool,
    pub title: bool,
    pub sudo: bool,
    pub ssh_env: bool,
    pub ssh_terminfo: bool,
    pub path: bool,
}

pub fn apply_shell_features(value: Option<&str>) -> ShellFeatures {
    let mut result = ShellFeatures {
        cursor: false,
        cursor_steady: false,
        title: true,
        sudo: false,
        ssh_env: false,
        ssh_terminfo: false,
        path: true,
    };
    let Some(value) = value else {
        return result;
    };
    let lower = value.to_lowercase();
    for raw in lower.split([',', ' ', '\t']).filter(|s| !s.is_empty()) {
        if raw == "true" {
            result.cursor = true;
            result.title = true;
            result.sudo = true;
            result.ssh_env = true;
            result.ssh_terminfo = true;
            result.path = true;
            continue;
        }
        if raw == "false" {
            result.cursor = false;
            result.cursor_steady = false;
            result.title = false;
            result.sudo = false;
            result.ssh_env = false;
            result.ssh_terminfo = false;
            result.path = false;
            continue;
        }
        let mut token = raw;
        let enable = if let Some(rest) = token.strip_prefix("no-") {
            token = rest;
            false
        } else {
            true
        };
        let steady = token.contains(":steady");
        if let Some(colon) = token.find(':') {
            token = &token[..colon];
        }
        match token {
            "cursor" => {
                result.cursor = enable;
                result.cursor_steady = enable && steady;
            }
            "title" => result.title = enable,
            "sudo" => result.sudo = enable,
            "ssh-env" => result.ssh_env = enable,
            "ssh-terminfo" => result.ssh_terminfo = enable,
            "path" => result.path = enable,
            _ => {}
        }
    }
    result
}

pub fn base64_encode(bytes: &[u8]) -> String {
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
