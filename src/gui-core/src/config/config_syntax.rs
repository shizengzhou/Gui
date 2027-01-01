//! Raw Ghostty/GUI config document line syntax (`Config.cs` `Parse` / `ApplyOverrides`).
//!
//! Pure text syntax and option schema handling: no filesystem includes, no typed theme or
//! OS resolution. Values are stored per canonical lowercase option name in order for
//! repeatable (`ConfigKind.List`) options; non-repeatable options keep the latest valid
//! value, and an empty value (`""` included) clears the key like C# `Parse`.

use std::collections::BTreeMap;
use std::path::Path;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DiagnosticSeverity {
    Warning,
    Notice,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ConfigDiagnostic {
    /// 1-based line number in a file, or 0 for a command-line override.
    pub line: usize,
    pub severity: DiagnosticSeverity,
    pub key: String,
    pub message: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum OptionKind {
    Bool,
    Integer,
    Float,
    Number,
    Color,
    Text,
    Enum,
    List,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Platform {
    All,
    MacOS,
    Linux,
}

#[derive(Debug, Clone, Copy)]
struct OptionSpec {
    name: &'static str,
    kind: OptionKind,
    platform: Platform,
}

fn lookup_schema(key: &str) -> Option<OptionSpec> {
    let lower = key.to_ascii_lowercase();
    let canonical = match lower.as_str() {
        "shell" => "command",
        "cwd" => "working-directory",
        "scrollback-limit" => "scrollback-limit-bytes",
        "adw-toolbar-style" => "gtk-toolbar-style",
        other => other,
    };
    SCHEMA
        .iter()
        .find(|(n, _, _)| *n == canonical)
        .map(|&(name, kind, platform)| OptionSpec {
            name,
            kind,
            platform,
        })
}

/// Canonical option name for a known key or Ghostty alias (case-insensitive).
pub fn canonical_key(key: &str) -> Option<&'static str> {
    lookup_schema(key).map(|s| s.name)
}

pub fn is_known_option(key: &str) -> bool {
    lookup_schema(key).is_some()
}

pub fn is_list_option(key: &str) -> bool {
    lookup_schema(key).is_some_and(|s| s.kind == OptionKind::List)
}

/// C# `Config.Unquote`: only strips a matching outer pair of `"` and expands
/// `\\`, `\"`, `\n`, `\t`, `\r`; unrecognized escapes keep their backslash.
pub fn unquote(value: &str) -> String {
    if value.len() < 2 || !value.starts_with('"') || !value.ends_with('"') {
        return value.to_string();
    }
    let inner = &value[1..value.len() - 1];
    let mut out = String::with_capacity(inner.len());
    let mut chars = inner.chars();
    while let Some(c) = chars.next() {
        if c != '\\' {
            out.push(c);
            continue;
        }
        match chars.next() {
            Some('\\') => out.push('\\'),
            Some('"') => out.push('"'),
            Some('n') => out.push('\n'),
            Some('t') => out.push('\t'),
            Some('r') => out.push('\r'),
            Some(other) => {
                out.push('\\');
                out.push(other);
            }
            None => out.push('\\'),
        }
    }
    out
}

fn encode_value(value: &str) -> String {
    let trimmed = value.trim_matches(|c| matches!(c, ' ' | '\t' | '\r' | '\u{FEFF}'));
    let needs_quotes = trimmed.len() != value.len()
        || value.is_empty()
        || value.contains(['\\', '"', '\n', '\r', '\t']);
    if !needs_quotes {
        return value.to_string();
    }
    let mut out = String::with_capacity(value.len() + 2);
    out.push('"');
    for c in value.chars() {
        match c {
            '\\' => out.push_str("\\\\"),
            '"' => out.push_str("\\\""),
            '\n' => out.push_str("\\n"),
            '\t' => out.push_str("\\t"),
            '\r' => out.push_str("\\r"),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

/// Raw configuration key/value store with non-fatal diagnostics.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct RawConfig {
    values: BTreeMap<String, Vec<String>>,
    pub diagnostics: Vec<ConfigDiagnostic>,
}

/// Alias emphasizing the document nature of [`RawConfig`].
pub type ConfigDocument = RawConfig;

fn normalize_lookup_key(key: &str) -> String {
    let lower = key.trim().to_ascii_lowercase();
    lookup_schema(&lower).map_or(lower, |s| s.name.to_string())
}

impl RawConfig {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn parse(text: &str) -> Self {
        let mut doc = Self::default();
        doc.parse_into(text);
        doc
    }

    pub fn parse_file(path: impl AsRef<Path>) -> std::io::Result<Self> {
        let bytes = std::fs::read(path)?;
        let text = String::from_utf8_lossy(&bytes);
        Ok(Self::parse(&text))
    }

    fn parse_into(&mut self, text: &str) {
        for (i, raw) in text.split('\n').enumerate() {
            let line_no = i + 1;
            let trimmed = raw.trim_matches(|c| matches!(c, ' ' | '\t' | '\r' | '\u{FEFF}'));
            if trimmed.is_empty() || trimmed.starts_with('#') {
                continue;
            }
            let Some(separator) = trimmed.find('=') else {
                self.diagnostics.push(ConfigDiagnostic {
                    line: line_no,
                    severity: DiagnosticSeverity::Warning,
                    key: String::new(),
                    message: "line has no '=' separator".to_string(),
                });
                continue;
            };

            let key = trimmed[..separator]
                .trim_matches([' ', '\t'])
                .to_lowercase();
            let value = unquote(trimmed[separator + 1..].trim_matches([' ', '\t']));
            if key.is_empty() {
                continue;
            }

            let Some(spec) = lookup_schema(&key) else {
                self.diagnostics.push(ConfigDiagnostic {
                    line: line_no,
                    severity: DiagnosticSeverity::Warning,
                    key,
                    message: "unknown option".to_string(),
                });
                continue;
            };

            if let Some(diag) = self.apply_value(spec, value, line_no) {
                self.diagnostics.push(diag);
            }
        }
    }

    fn apply_value(
        &mut self,
        spec: OptionSpec,
        value: String,
        line: usize,
    ) -> Option<ConfigDiagnostic> {
        let canonical = spec.name.to_string();
        if value.is_empty() {
            self.values.remove(&canonical);
            return None;
        }

        if let Some(reason) = validate_value(spec.name, spec.kind, &value) {
            return Some(ConfigDiagnostic {
                line,
                severity: DiagnosticSeverity::Warning,
                key: canonical,
                message: reason,
            });
        }

        if spec.kind == OptionKind::List {
            self.values
                .entry(canonical.clone())
                .or_default()
                .push(value);
        } else {
            self.values.insert(canonical.clone(), vec![value]);
        }

        if spec.platform != Platform::All {
            let plat = if spec.platform == Platform::MacOS {
                "macOS"
            } else {
                "Linux"
            };
            return Some(ConfigDiagnostic {
                line,
                severity: DiagnosticSeverity::Notice,
                key: canonical,
                message: format!("{plat} only; ignored on this platform"),
            });
        }
        None
    }

    /// Last value for a key (`Config.Last`); repeatable keys with several entries return
    /// the most recent entry, while `get_all` returns the full list.
    pub fn get(&self, key: &str) -> Option<&str> {
        let k = normalize_lookup_key(key);
        self.values
            .get(&k)
            .and_then(|v| v.last())
            .map(String::as_str)
    }

    pub fn last(&self, key: &str) -> Option<&str> {
        self.get(key)
    }

    pub fn get_all(&self, key: &str) -> &[String] {
        let k = normalize_lookup_key(key);
        self.values.get(&k).map(Vec::as_slice).unwrap_or(&[])
    }

    pub fn all(&self, key: &str) -> &[String] {
        self.get_all(key)
    }

    pub fn contains_key(&self, key: &str) -> bool {
        let k = normalize_lookup_key(key);
        self.values.contains_key(&k)
    }

    /// Replaces all values of `key` (like writing `key = value` in the file).
    /// An empty value removes the key, matching C# `Parse`.
    pub fn set(&mut self, key: &str, value: &str) {
        let k = normalize_lookup_key(key);
        if value.is_empty() {
            self.values.remove(&k);
        } else {
            self.values.insert(k, vec![value.to_string()]);
        }
    }

    /// Appends a value to `key` (even for non-list options, `get` still returns the last).
    /// An empty value removes the key, matching C# `Parse`.
    pub fn add(&mut self, key: &str, value: &str) {
        if value.is_empty() {
            self.remove(key);
            return;
        }
        let k = normalize_lookup_key(key);
        self.values.entry(k).or_default().push(value.to_string());
    }

    pub fn remove(&mut self, key: &str) -> bool {
        let k = normalize_lookup_key(key);
        self.values.remove(&k).is_some()
    }

    /// Replaces one option's parsed values wholesale (`Config.ReplaceValues`),
    /// used after the settings page rewrote a repeatable key so a live rebuild
    /// sees the change without re-reading the file.
    pub fn replace_values(&mut self, key: &str, values: &[String]) {
        let k = normalize_lookup_key(key);
        self.values.insert(k, values.to_vec());
    }

    /// Merges another parsed document into this one, the way `Config.Parse`
    /// folds an included file into the same values map: repeatable keys append,
    /// everything else replaces, and diagnostics carry over.
    pub fn merge_from(&mut self, other: &RawConfig) {
        for (key, values) in &other.values {
            if is_list_option(key) {
                self.values.entry(key.clone()).or_default().extend(values.iter().cloned());
            } else {
                self.values.insert(key.clone(), values.clone());
            }
        }
        self.diagnostics.extend(other.diagnostics.iter().cloned());
    }

    /// Applies one Ghostty-style `"key=value"` command-line override (`ApplyOverrides` for
    /// a single entry). Repeatable keys append, non-repeatable keys replace, an empty value
    /// clears, and `config-file` is rejected. Returns the problems raised by this entry and
    /// also appends them to `self.diagnostics`.
    pub fn apply_override(&mut self, entry: &str) -> Vec<ConfigDiagnostic> {
        let mut problems = Vec::new();
        let Some(separator) = entry.find('=') else {
            problems.push(ConfigDiagnostic {
                line: 0,
                severity: DiagnosticSeverity::Warning,
                key: entry.to_string(),
                message: "expected key=value".to_string(),
            });
            self.diagnostics.extend(problems.iter().cloned());
            return problems;
        };
        if separator == 0 {
            problems.push(ConfigDiagnostic {
                line: 0,
                severity: DiagnosticSeverity::Warning,
                key: entry.to_string(),
                message: "expected key=value".to_string(),
            });
            self.diagnostics.extend(problems.iter().cloned());
            return problems;
        }

        let key = entry[..separator].trim().to_lowercase();
        let value = unquote(entry[separator + 1..].trim());
        if key.is_empty() {
            return problems;
        }

        let Some(spec) = lookup_schema(&key) else {
            problems.push(ConfigDiagnostic {
                line: 0,
                severity: DiagnosticSeverity::Warning,
                key,
                message: "unknown option".to_string(),
            });
            self.diagnostics.extend(problems.iter().cloned());
            return problems;
        };

        if spec.name == "config-file" {
            problems.push(ConfigDiagnostic {
                line: 0,
                severity: DiagnosticSeverity::Warning,
                key: spec.name.to_string(),
                message: "cannot be set on the command line".to_string(),
            });
        } else if let Some(mut diag) = self.apply_value(spec, value, 0) {
            // Validation warnings and platform-only notices are both collected, as in C#.
            diag.line = 0;
            problems.push(diag);
        }

        self.diagnostics.extend(problems.iter().cloned());
        problems
    }

    pub fn apply_overrides<I, S>(&mut self, entries: I) -> Vec<ConfigDiagnostic>
    where
        I: IntoIterator<Item = S>,
        S: AsRef<str>,
    {
        let mut all = Vec::new();
        for entry in entries {
            all.extend(self.apply_override(entry.as_ref()));
        }
        all
    }

    pub fn diagnostics(&self) -> &[ConfigDiagnostic] {
        &self.diagnostics
    }

    /// `ValidateOverride`: checks one command-line override ("font-size=18")
    /// the way a config line would be checked, without changing anything. The
    /// CLI calls this before it talks to the app, so a typo fails in the shell
    /// that typed it instead of in the app's log.
    pub fn validate_override(entry: &str) -> Result<(), String> {
        let Some(separator) = entry.find('=') else {
            return Err("expected --key=value".to_owned());
        };
        if separator == 0 {
            return Err("expected --key=value".to_owned());
        }
        let key = entry[..separator].trim();
        let value = unquote(entry[separator + 1..].trim());
        if key.is_empty() {
            return Err("expected --key=value".to_owned());
        }
        let Some(spec) = lookup_schema(key) else {
            return Err(format!("unknown config key '{key}'"));
        };
        if spec.name == "config-file" {
            return Err(
                "config-file picks the file to read (--config-file=PATH), it is not an override"
                    .to_owned(),
            );
        }
        // An empty value resets the key, which is always valid.
        if value.is_empty() {
            return Ok(());
        }
        match validate_value(spec.name, spec.kind, &value) {
            Some(reason) => Err(format!("'{}': {reason}", spec.name)),
            None => Ok(()),
        }
    }

    pub fn is_empty(&self) -> bool {
        self.values.is_empty()
    }

    pub fn len(&self) -> usize {
        self.values.len()
    }

    /// Canonical `key = value` lines (sorted by key, values in order) that round-trip
    /// through [`RawConfig::parse`] without losing multi-values or escapes.
    pub fn encode(&self) -> String {
        let mut out = String::new();
        for (key, values) in &self.values {
            for value in values {
                out.push_str(key);
                out.push_str(" = ");
                out.push_str(&encode_value(value));
                out.push('\n');
            }
        }
        out
    }

    pub fn iter(&self) -> impl Iterator<Item = (&str, &[String])> {
        self.values.iter().map(|(k, v)| (k.as_str(), v.as_slice()))
    }
}

fn validate_value(name: &str, kind: OptionKind, value: &str) -> Option<String> {
    if name == "language" {
        return if matches!(value.trim().to_ascii_lowercase().as_str(), "en" | "zh-cn") {
            None
        } else {
            Some("expected en or zh-CN (leave empty to follow the system language)".to_string())
        };
    }
    if name == "window-backdrop" {
        let text: String = value
            .trim()
            .to_ascii_lowercase()
            .chars()
            .filter(|c| *c != '-' && *c != '_')
            .collect();
        return if matches!(text.as_str(), "mica" | "micaalt" | "acrylic") {
            None
        } else {
            Some("expected one of mica, micaalt, acrylic".to_string())
        };
    }

    let ok = match kind {
        OptionKind::Bool => matches!(
            value.trim().to_ascii_lowercase().as_str(),
            "true" | "yes" | "on" | "1" | "false" | "no" | "off" | "0"
        ),
        OptionKind::Integer => value.trim().parse::<i32>().is_ok(),
        OptionKind::Float => value.trim().parse::<f32>().is_ok(),
        OptionKind::Number => {
            let t = value.trim();
            let num = t.strip_suffix('%').unwrap_or(t);
            !num.trim().is_empty() && num.trim().parse::<f32>().is_ok()
        }
        OptionKind::Color => crate::theme::color::parse_color(value).is_some(),
        OptionKind::Text | OptionKind::Enum | OptionKind::List => true,
    };

    if ok {
        None
    } else {
        let reason = match kind {
            OptionKind::Bool => "expected true or false",
            OptionKind::Integer => "expected a whole number",
            OptionKind::Float => "expected a number",
            OptionKind::Number => "expected a pixel count or a percentage",
            OptionKind::Color => "expected a color: #RRGGBB, RRGGBB, #RGB or a name",
            _ => "invalid value",
        };
        Some(reason.to_string())
    }
}

const SCHEMA: &[(&str, OptionKind, Platform)] = &[
    ("language", OptionKind::Text, Platform::All),
    ("font-family", OptionKind::List, Platform::All),
    ("font-family-bold", OptionKind::List, Platform::All),
    ("font-family-italic", OptionKind::List, Platform::All),
    ("font-family-bold-italic", OptionKind::List, Platform::All),
    ("font-style", OptionKind::Text, Platform::All),
    ("font-style-bold", OptionKind::Text, Platform::All),
    ("font-style-italic", OptionKind::Text, Platform::All),
    ("font-style-bold-italic", OptionKind::Text, Platform::All),
    ("font-synthetic-style", OptionKind::List, Platform::All),
    ("font-feature", OptionKind::List, Platform::All),
    ("font-size", OptionKind::Float, Platform::All),
    ("font-variation", OptionKind::List, Platform::All),
    ("font-variation-bold", OptionKind::List, Platform::All),
    ("font-variation-italic", OptionKind::List, Platform::All),
    (
        "font-variation-bold-italic",
        OptionKind::List,
        Platform::All,
    ),
    ("font-codepoint-map", OptionKind::List, Platform::All),
    ("clipboard-codepoint-map", OptionKind::List, Platform::All),
    (
        "clipboard-write-limit-bytes",
        OptionKind::Text,
        Platform::All,
    ),
    ("font-thicken", OptionKind::Bool, Platform::MacOS),
    (
        "font-thicken-strength",
        OptionKind::Integer,
        Platform::MacOS,
    ),
    ("font-shaping-break", OptionKind::Text, Platform::All),
    ("adjust-cell-width", OptionKind::Number, Platform::All),
    ("adjust-cell-height", OptionKind::Number, Platform::All),
    ("adjust-font-baseline", OptionKind::Number, Platform::All),
    (
        "adjust-underline-position",
        OptionKind::Number,
        Platform::All,
    ),
    (
        "adjust-underline-thickness",
        OptionKind::Number,
        Platform::All,
    ),
    (
        "adjust-strikethrough-position",
        OptionKind::Number,
        Platform::All,
    ),
    (
        "adjust-strikethrough-thickness",
        OptionKind::Number,
        Platform::All,
    ),
    (
        "adjust-overline-position",
        OptionKind::Number,
        Platform::All,
    ),
    (
        "adjust-overline-thickness",
        OptionKind::Number,
        Platform::All,
    ),
    ("adjust-cursor-thickness", OptionKind::Number, Platform::All),
    ("adjust-cursor-height", OptionKind::Number, Platform::All),
    ("adjust-box-thickness", OptionKind::Number, Platform::All),
    ("adjust-icon-height", OptionKind::Number, Platform::All),
    ("freetype-load-flags", OptionKind::Text, Platform::Linux),
    ("theme", OptionKind::Text, Platform::All),
    ("background", OptionKind::Color, Platform::All),
    ("foreground", OptionKind::Color, Platform::All),
    ("background-image", OptionKind::Text, Platform::All),
    ("background-image-opacity", OptionKind::Float, Platform::All),
    ("background-image-position", OptionKind::Enum, Platform::All),
    ("background-image-fit", OptionKind::Enum, Platform::All),
    ("background-image-repeat", OptionKind::Bool, Platform::All),
    ("selection-foreground", OptionKind::Color, Platform::All),
    ("selection-background", OptionKind::Color, Platform::All),
    ("selection-clear-on-typing", OptionKind::Bool, Platform::All),
    ("selection-clear-on-copy", OptionKind::Bool, Platform::All),
    ("selection-word-chars", OptionKind::Text, Platform::All),
    ("minimum-contrast", OptionKind::Float, Platform::All),
    ("palette", OptionKind::List, Platform::All),
    ("palette-generate", OptionKind::Bool, Platform::All),
    ("palette-harmonious", OptionKind::Bool, Platform::All),
    ("cursor-color", OptionKind::Color, Platform::All),
    ("cursor-opacity", OptionKind::Float, Platform::All),
    ("cursor-style", OptionKind::Enum, Platform::All),
    ("cursor-style-blink", OptionKind::Bool, Platform::All),
    ("cursor-text", OptionKind::Color, Platform::All),
    ("mouse-hide-while-typing", OptionKind::Bool, Platform::All),
    ("scroll-to-bottom", OptionKind::Text, Platform::All),
    ("mouse-shift-capture", OptionKind::Enum, Platform::All),
    ("mouse-reporting", OptionKind::Bool, Platform::All),
    ("mouse-scroll-multiplier", OptionKind::Text, Platform::All),
    ("background-opacity", OptionKind::Float, Platform::All),
    ("background-opacity-cells", OptionKind::Bool, Platform::All),
    ("unfocused-split-opacity", OptionKind::Float, Platform::All),
    ("unfocused-split-fill", OptionKind::Color, Platform::All),
    ("split-divider-color", OptionKind::Color, Platform::All),
    ("drag-handle", OptionKind::Enum, Platform::All),
    ("search-foreground", OptionKind::Text, Platform::All),
    ("search-background", OptionKind::Text, Platform::All),
    (
        "search-selected-foreground",
        OptionKind::Text,
        Platform::All,
    ),
    (
        "search-selected-background",
        OptionKind::Text,
        Platform::All,
    ),
    ("command", OptionKind::Text, Platform::All),
    ("initial-command", OptionKind::Text, Platform::All),
    ("notify-on-command-finish", OptionKind::Enum, Platform::All),
    (
        "notify-on-command-finish-action",
        OptionKind::Text,
        Platform::All,
    ),
    (
        "notify-on-command-finish-after",
        OptionKind::Text,
        Platform::All,
    ),
    ("env", OptionKind::List, Platform::All),
    ("input", OptionKind::List, Platform::All),
    ("wait-after-command", OptionKind::Bool, Platform::All),
    (
        "abnormal-command-exit-runtime",
        OptionKind::Integer,
        Platform::All,
    ),
    ("scrollback-limit-bytes", OptionKind::Text, Platform::All),
    ("scrollback-limit-lines", OptionKind::Text, Platform::All),
    ("scrollbar", OptionKind::Enum, Platform::All),
    ("link-url", OptionKind::Bool, Platform::All),
    ("link-osc8", OptionKind::Bool, Platform::All),
    ("link-previews", OptionKind::Enum, Platform::All),
    ("maximize", OptionKind::Bool, Platform::All),
    ("fullscreen", OptionKind::Text, Platform::All),
    ("title", OptionKind::Text, Platform::All),
    ("class", OptionKind::Text, Platform::Linux),
    ("x11-instance-name", OptionKind::Text, Platform::Linux),
    ("working-directory", OptionKind::Text, Platform::All),
    ("keybind", OptionKind::List, Platform::All),
    ("key-remap", OptionKind::List, Platform::All),
    ("window-padding-x", OptionKind::Text, Platform::All),
    ("window-padding-y", OptionKind::Text, Platform::All),
    ("window-padding-balance", OptionKind::Bool, Platform::All),
    (
        "window-inherit-working-directory",
        OptionKind::Bool,
        Platform::All,
    ),
    (
        "tab-inherit-working-directory",
        OptionKind::Bool,
        Platform::All,
    ),
    (
        "split-inherit-working-directory",
        OptionKind::Bool,
        Platform::All,
    ),
    ("window-inherit-font-size", OptionKind::Bool, Platform::All),
    ("window-title-font-family", OptionKind::Text, Platform::All),
    ("window-theme", OptionKind::Enum, Platform::All),
    ("window-height", OptionKind::Integer, Platform::All),
    ("window-width", OptionKind::Integer, Platform::All),
    ("window-position-x", OptionKind::Integer, Platform::All),
    ("window-position-y", OptionKind::Integer, Platform::All),
    ("window-save-state", OptionKind::Enum, Platform::All),
    ("window-new-tab-position", OptionKind::Enum, Platform::All),
    ("window-show-tab-bar", OptionKind::Enum, Platform::All),
    (
        "window-titlebar-background",
        OptionKind::Color,
        Platform::Linux,
    ),
    (
        "window-titlebar-foreground",
        OptionKind::Color,
        Platform::Linux,
    ),
    ("focus-follows-mouse", OptionKind::Bool, Platform::All),
    ("clipboard-read", OptionKind::Enum, Platform::All),
    ("clipboard-write", OptionKind::Enum, Platform::All),
    (
        "clipboard-trim-trailing-spaces",
        OptionKind::Bool,
        Platform::All,
    ),
    (
        "clipboard-paste-protection",
        OptionKind::Bool,
        Platform::All,
    ),
    (
        "clipboard-paste-bracketed-safe",
        OptionKind::Bool,
        Platform::All,
    ),
    ("title-report", OptionKind::Bool, Platform::All),
    ("image-storage-limit", OptionKind::Integer, Platform::All),
    ("copy-on-select", OptionKind::Text, Platform::All),
    ("right-click-action", OptionKind::Enum, Platform::All),
    ("middle-click-action", OptionKind::Enum, Platform::All),
    ("click-repeat-interval", OptionKind::Integer, Platform::All),
    ("config-file", OptionKind::List, Platform::All),
    ("confirm-close-surface", OptionKind::Text, Platform::All),
    (
        "quit-after-last-window-closed-delay",
        OptionKind::Text,
        Platform::Linux,
    ),
    ("initial-window", OptionKind::Bool, Platform::Linux),
    ("quick-terminal-position", OptionKind::Enum, Platform::All),
    ("quick-terminal-size", OptionKind::Text, Platform::All),
    (
        "gtk-quick-terminal-layer",
        OptionKind::Enum,
        Platform::Linux,
    ),
    (
        "gtk-quick-terminal-namespace",
        OptionKind::Text,
        Platform::Linux,
    ),
    ("quick-terminal-screen", OptionKind::Enum, Platform::All),
    (
        "quick-terminal-animation-duration",
        OptionKind::Float,
        Platform::All,
    ),
    ("quick-terminal-autohide", OptionKind::Bool, Platform::All),
    (
        "quick-terminal-space-behavior",
        OptionKind::Enum,
        Platform::MacOS,
    ),
    (
        "quick-terminal-keyboard-interactivity",
        OptionKind::Enum,
        Platform::Linux,
    ),
    ("shell-integration", OptionKind::Enum, Platform::All),
    (
        "shell-integration-features",
        OptionKind::Text,
        Platform::All,
    ),
    ("osc-color-report-format", OptionKind::Enum, Platform::All),
    ("vt-kam-allowed", OptionKind::Bool, Platform::All),
    ("custom-shader", OptionKind::List, Platform::All),
    ("custom-shader-animation", OptionKind::Text, Platform::All),
    ("bell-features", OptionKind::Text, Platform::All),
    ("bell-audio-path", OptionKind::Text, Platform::All),
    ("bell-audio-volume", OptionKind::Float, Platform::All),
    (
        "macos-non-native-fullscreen",
        OptionKind::Text,
        Platform::MacOS,
    ),
    ("macos-window-buttons", OptionKind::Enum, Platform::MacOS),
    ("macos-titlebar-style", OptionKind::Enum, Platform::MacOS),
    (
        "macos-titlebar-proxy-icon",
        OptionKind::Enum,
        Platform::MacOS,
    ),
    (
        "macos-dock-drop-behavior",
        OptionKind::Enum,
        Platform::MacOS,
    ),
    ("macos-option-as-alt", OptionKind::Enum, Platform::MacOS),
    ("macos-window-shadow", OptionKind::Bool, Platform::MacOS),
    ("macos-hidden", OptionKind::Bool, Platform::MacOS),
    ("macos-auto-secure-input", OptionKind::Bool, Platform::MacOS),
    (
        "macos-secure-input-indication",
        OptionKind::Bool,
        Platform::MacOS,
    ),
    ("macos-applescript", OptionKind::Bool, Platform::MacOS),
    ("macos-icon", OptionKind::Enum, Platform::MacOS),
    ("macos-custom-icon", OptionKind::Text, Platform::MacOS),
    ("macos-icon-frame", OptionKind::Enum, Platform::MacOS),
    ("macos-icon-ghost-color", OptionKind::Color, Platform::MacOS),
    ("macos-icon-screen-color", OptionKind::List, Platform::MacOS),
    ("macos-shortcuts", OptionKind::Bool, Platform::MacOS),
    ("linux-cgroup", OptionKind::Bool, Platform::Linux),
    (
        "linux-cgroup-memory-limit",
        OptionKind::Integer,
        Platform::Linux,
    ),
    (
        "linux-cgroup-processes-limit",
        OptionKind::Integer,
        Platform::Linux,
    ),
    ("linux-cgroup-hard-fail", OptionKind::Bool, Platform::Linux),
    ("gtk-opengl-debug", OptionKind::Bool, Platform::Linux),
    ("gtk-single-instance", OptionKind::Bool, Platform::Linux),
    ("gtk-titlebar", OptionKind::Bool, Platform::Linux),
    ("gtk-tabs-location", OptionKind::Enum, Platform::Linux),
    (
        "gtk-horizontal-tab-scroll",
        OptionKind::Bool,
        Platform::Linux,
    ),
    ("gtk-tabs-inverted", OptionKind::Bool, Platform::Linux),
    (
        "gtk-titlebar-hide-when-maximized",
        OptionKind::Bool,
        Platform::Linux,
    ),
    ("gtk-toolbar-style", OptionKind::Enum, Platform::Linux),
    ("gtk-titlebar-style", OptionKind::Enum, Platform::Linux),
    ("gtk-wide-tabs", OptionKind::Bool, Platform::Linux),
    ("gtk-custom-css", OptionKind::Text, Platform::Linux),
    ("desktop-notifications", OptionKind::Bool, Platform::All),
    ("progress-style", OptionKind::Bool, Platform::All),
    ("bold-color", OptionKind::Color, Platform::All),
    ("faint-opacity", OptionKind::Float, Platform::All),
    ("term", OptionKind::Text, Platform::All),
    ("enquiry-response", OptionKind::Text, Platform::All),
    ("vt-window-resize-allowed", OptionKind::Bool, Platform::All),
    ("vt-xt-checksum-extension", OptionKind::Text, Platform::All),
    ("vt-xt-checksum-report", OptionKind::Bool, Platform::All),
    ("auto-update", OptionKind::Enum, Platform::All),
    ("auto-update-channel", OptionKind::Enum, Platform::All),
    ("tab-position", OptionKind::Enum, Platform::All),
    ("pane-header", OptionKind::Enum, Platform::All),
    ("compact", OptionKind::Bool, Platform::All),
    ("sidebar-width-left", OptionKind::Float, Platform::All),
    ("sidebar-width-right", OptionKind::Float, Platform::All),
    ("debug-tap", OptionKind::Bool, Platform::All),
    ("crash-dumps", OptionKind::Bool, Platform::All),
    ("notify-on-program-status", OptionKind::Text, Platform::All),
    ("profile", OptionKind::List, Platform::All),
    ("new-tab-profile", OptionKind::Text, Platform::All),
    (
        "window-background-opacity",
        OptionKind::Float,
        Platform::All,
    ),
    ("window-backdrop", OptionKind::Enum, Platform::All),
];
