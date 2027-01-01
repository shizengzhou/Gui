//! Config persistence (`Config.cs` "persistence" section).
//!
//! In-place rewrites of the user's config file: comments, blank lines and
//! line order survive; only the lines that set the key change, and the file's
//! own newline style is kept. Errors are swallowed — a failed save must not
//! take the app down.

use super::config_syntax::RawConfig;
use std::path::Path;
use std::sync::atomic::{AtomicU32, Ordering};

static REVISION: AtomicU32 = AtomicU32::new(0);

/// Bumped whenever a persisted value changes (a save, or a reload that copied
/// a fresh file into this config). The settings page builds from the config
/// once and compares this number when it is reopened.
pub fn revision() -> u32 {
    REVISION.load(Ordering::Acquire)
}

/// Marks the in-memory configuration as changed.
pub fn bump_revision() {
    REVISION.fetch_add(1, Ordering::AcqRel);
}

/// `EnsureDefault`: creates an empty config file (and its directory) when one
/// does not exist yet. Every key falls back to its default until the user sets
/// it, so the file needs no commented template.
pub fn ensure_default(file: &str) {
    if file.is_empty() || Path::new(file).exists() {
        return;
    }
    if let Some(parent) = Path::new(file).parent() {
        if !parent.as_os_str().is_empty() && std::fs::create_dir_all(parent).is_err() {
            return;
        }
    }
    let _ = std::fs::write(file, b"");
}

/// Reads the file into lines, keeping the file's own newline style. An
/// unreadable or missing file is treated as empty.
fn read_lines(file: &str) -> (Vec<String>, &'static str) {
    let mut newline = "\n";
    let mut lines = Vec::new();
    if let Ok(text) = std::fs::read_to_string(file) {
        if text.contains("\r\n") {
            newline = "\r\n";
        }
        for raw in text.split('\n') {
            lines.push(raw.trim_end_matches('\r').to_owned());
        }
    }
    (lines, newline)
}

/// Returns the key of a setting line, lowercased, or `None` for comments,
/// blank lines and lines without a separator.
fn setting_key(line: &str) -> Option<String> {
    let trimmed = line.trim_matches([' ', '\t']);
    if trimmed.is_empty() || trimmed.starts_with('#') {
        return None;
    }
    let separator = trimmed.find('=')?;
    Some(trimmed[..separator].trim_matches([' ', '\t']).to_lowercase())
}

/// `SaveValue`: rewrites one "key = value" line in place (appending it when
/// missing) so a runtime setting change survives the next start.
pub fn save_value(file: &str, key: &str, value: &str) {
    if file.is_empty() {
        return;
    }
    ensure_default(file);
    let (mut lines, newline) = read_lines(file);

    let wanted = key.to_lowercase();
    let replacement = format!("{key} = {value}");
    let mut replaced = false;
    for line in lines.iter_mut() {
        if setting_key(line).as_deref() != Some(wanted.as_str()) {
            continue;
        }
        *line = replacement.clone();
        replaced = true;
    }
    if !replaced {
        // Append after the last setting, so a trailing blank line stays trailing.
        let mut insert = lines.len();
        while insert > 0 && lines[insert - 1].trim().is_empty() {
            insert -= 1;
        }
        lines.insert(insert, replacement);
    }

    let _ = std::fs::write(file, lines.join(newline));
    bump_revision();
}

/// `SaveList`: rewrites every line of a repeatable option ("keybind") at once.
/// The values replace the first line the key had, keeping its position; later
/// lines of the same key are folded into that spot.
pub fn save_list(file: &str, key: &str, values: &[String]) {
    if file.is_empty() {
        return;
    }
    ensure_default(file);
    let (lines, newline) = read_lines(file);

    let replacements: Vec<String> = values.iter().map(|value| format!("{key} = {value}")).collect();
    let wanted = key.to_lowercase();
    let mut result: Vec<String> = Vec::with_capacity(lines.len() + replacements.len());
    let mut replaced = false;
    for line in lines {
        let matches = setting_key(&line).as_deref() == Some(wanted.as_str());
        if !matches {
            result.push(line);
            continue;
        }
        if !replaced {
            result.extend(replacements.iter().cloned());
            replaced = true;
        }
    }
    if !replaced {
        // Append after the last setting, so a trailing blank line stays trailing.
        let mut insert = result.len();
        while insert > 0 && result[insert - 1].trim().is_empty() {
            insert -= 1;
        }
        for (offset, replacement) in replacements.into_iter().enumerate() {
            result.insert(insert + offset, replacement);
        }
    }

    let _ = std::fs::write(file, result.join(newline));
    bump_revision();
}

/// `ReplaceValues` on a parsed document plus the revision bump: lets a live
/// rebuild see values the settings page rewrote without re-reading the file.
pub fn replace_values(doc: &mut RawConfig, key: &str, values: &[String]) {
    doc.replace_values(key, values);
    bump_revision();
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::AtomicU32;

    static COUNTER: AtomicU32 = AtomicU32::new(0);

    fn temp_file(name: &str) -> String {
        let id = COUNTER.fetch_add(1, Ordering::Relaxed);
        let dir = std::env::temp_dir().join(format!("gui-core-persist-{}-{}", std::process::id(), id));
        std::fs::create_dir_all(&dir).unwrap();
        dir.join(name).to_string_lossy().into_owned()
    }

    #[test]
    fn ensure_default_creates_empty_file_and_directory() {
        let file = temp_file("nested/config");
        ensure_default(&file);
        assert!(Path::new(&file).exists());
        assert_eq!(std::fs::read_to_string(&file).unwrap(), "");
    }

    #[test]
    fn save_value_rewrites_in_place_and_appends() {
        let file = temp_file("config");
        std::fs::write(&file, "# comment\nfont-size = 12\n\nfont-family = Consolas\n").unwrap();
        save_value(&file, "font-size", "14");
        let text = std::fs::read_to_string(&file).unwrap();
        assert_eq!(text, "# comment\nfont-size = 14\n\nfont-family = Consolas\n");

        // A new key lands after the last setting, keeping the trailing blank line.
        save_value(&file, "background-opacity", "0.9");
        let text = std::fs::read_to_string(&file).unwrap();
        assert_eq!(
            text,
            "# comment\nfont-size = 14\n\nfont-family = Consolas\nbackground-opacity = 0.9\n"
        );
    }

    #[test]
    fn save_value_keeps_crlf_files_crlf() {
        let file = temp_file("config-crlf");
        std::fs::write(&file, "font-size = 12\r\nfont-family = Consolas\r\n").unwrap();
        save_value(&file, "font-size", "16");
        let text = std::fs::read_to_string(&file).unwrap();
        assert_eq!(text, "font-size = 16\r\nfont-family = Consolas\r\n");
    }

    #[test]
    fn save_list_folds_all_matching_lines_into_the_first() {
        let file = temp_file("config-list");
        std::fs::write(&file, "keybind = a=b\nfont-size = 12\nkeybind = c=d\n").unwrap();
        save_list(&file, "keybind", &["x=y".to_owned(), "z=w".to_owned()]);
        let text = std::fs::read_to_string(&file).unwrap();
        assert_eq!(text, "keybind = x=y\nkeybind = z=w\nfont-size = 12\n");
    }

    #[test]
    fn revision_bumps_on_save() {
        let file = temp_file("config-rev");
        let before = revision();
        save_value(&file, "font-size", "13");
        assert!(revision() > before);
    }
}
