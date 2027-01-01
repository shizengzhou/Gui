//! Config loading with "config-file" includes (`Config.Load` / `LoadFile` /
//! `Expand` / `Glob`).
//!
//! Ghostty loads the included files after the entire including file, so their
//! values win. Paths are relative to the file that names them and a cycle is
//! ignored instead of recursing. Path-shaped values (`background-image`,
//! `bell-audio-path`, `custom-shader`) are made absolute while the file that
//! contains them is current, mirroring the C# parse-time resolution.

use super::config_syntax::{ConfigDiagnostic, DiagnosticSeverity, RawConfig};
use super::persist::ensure_default;
use super::resolved::{lexical_full_path, resolve_path};
use std::collections::HashSet;
use std::path::Path;

/// The outcome of loading one or more config files.
pub struct LoadedConfig {
    pub raw: RawConfig,
    /// The resolved include paths, in load order (`Config.ConfigFiles`).
    pub config_files: Vec<String>,
}

fn warn(diagnostics: &mut Vec<ConfigDiagnostic>, message: String) {
    diagnostics.push(ConfigDiagnostic {
        line: 0,
        severity: DiagnosticSeverity::Warning,
        key: "config-file".to_owned(),
        message,
    });
}

/// `Config.Load`: parses the default file when `default_files` is true (writing
/// an empty one first when missing), then the given files in order.
pub fn load_files(
    files: &[String],
    default_files: bool,
    default_config_file: &str,
    home_dir: &str,
) -> LoadedConfig {
    let mut all: Vec<String> = Vec::new();
    if default_files && !default_config_file.is_empty() {
        ensure_default(default_config_file);
        all.push(default_config_file.to_owned());
    }
    all.extend(files.iter().cloned());

    let mut doc = RawConfig::new();
    let mut config_files: Vec<String> = Vec::new();
    let mut seen: HashSet<String> = HashSet::new();
    for file in &all {
        load_file_into(&mut doc, file, &mut seen, 0, home_dir, &mut config_files);
    }
    LoadedConfig { raw: doc, config_files }
}

/// `LoadFile`: parses one file, then the "config-file" entries it declared.
fn load_file_into(
    doc: &mut RawConfig,
    file: &str,
    seen: &mut HashSet<String>,
    depth: usize,
    home_dir: &str,
    config_files: &mut Vec<String>,
) {
    let full = lexical_full_path(file);
    if full.is_empty() {
        return;
    }
    if !Path::new(&full).exists() {
        if depth > 0 {
            warn(&mut doc.diagnostics, format!("file not found: {full}"));
        }
        return;
    }

    let seen_key = full.to_lowercase();
    if depth > 8 || !seen.insert(seen_key.clone()) {
        warn(&mut doc.diagnostics, format!("config-file cycle ignored: {full}"));
        return;
    }

    let data = match std::fs::read(&full) {
        Ok(bytes) => String::from_utf8_lossy(&bytes).into_owned(),
        Err(_) => {
            seen.remove(&seen_key);
            return;
        }
    };

    let base_directory = Path::new(&full)
        .parent()
        .map(|p| p.to_string_lossy().into_owned())
        .unwrap_or_default();

    let mut parsed = RawConfig::parse(&data);
    resolve_path_values(&mut parsed, &base_directory, home_dir);
    let includes: Vec<String> = parsed.all("config-file").to_vec();
    doc.merge_from(&parsed);

    for raw in includes {
        let mut entry = raw.trim().to_owned();
        let optional = entry.starts_with('?');
        if optional {
            entry = entry[1..].trim().to_owned();
        }
        if entry.is_empty() {
            continue;
        }
        let resolved = resolve_path(&entry, &base_directory, home_dir);
        for path in expand(&resolved, optional, &mut doc.diagnostics) {
            config_files.push(path.clone());
            load_file_into(doc, &path, seen, depth + 1, home_dir, config_files);
        }
    }

    seen.remove(&seen_key);
}

/// Makes the path-shaped values of one parsed file absolute against the
/// file's directory, like the C# `Parse` does while that directory is current.
fn resolve_path_values(doc: &mut RawConfig, directory: &str, home_dir: &str) {
    for key in ["background-image", "bell-audio-path"] {
        let values = doc.all(key).to_vec();
        if values.is_empty() {
            continue;
        }
        let mapped: Vec<String> = values
            .iter()
            .map(|value| resolve_path(value, directory, home_dir))
            .collect();
        doc.replace_values(key, &mapped);
    }
    let shaders = doc.all("custom-shader").to_vec();
    if !shaders.is_empty() {
        let mapped: Vec<String> = shaders
            .iter()
            .map(|value| {
                if value.trim().is_empty() {
                    return value.clone();
                }
                let optional = value.starts_with('?');
                let path = if optional { &value[1..] } else { value };
                let resolved = resolve_path(path, directory, home_dir);
                if optional {
                    format!("?{resolved}")
                } else {
                    resolved
                }
            })
            .collect();
        doc.replace_values("custom-shader", &mapped);
    }
}

/// `Expand`: the files one "config-file" value names, in load order. A value
/// without wildcards names a single file; one with "*" or "?" names every
/// match under its directory, in name order.
fn expand(path: &str, optional: bool, diagnostics: &mut Vec<ConfigDiagnostic>) -> Vec<String> {
    let mut found = Vec::new();
    if path.is_empty() {
        return found;
    }
    if !has_wildcard(path) {
        if Path::new(path).exists() {
            found.push(path.to_owned());
        } else if !optional {
            warn(diagnostics, format!("file not found: {path}"));
        }
        return found;
    }

    glob(path, &mut found);
    if found.is_empty() {
        if !optional {
            warn(diagnostics, format!("no file matches: {path}"));
        }
        return found;
    }
    found.sort_by_key(|a| a.to_lowercase());
    found
}

fn has_wildcard(text: &str) -> bool {
    text.contains('*') || text.contains('?')
}

/// Splits a pattern into its root prefix and path segments.
fn split_pattern(pattern: &str) -> (String, Vec<String>) {
    let unified = pattern.replace('\\', "/");
    let root = if let Some(rest) = unified.strip_prefix("//") {
        let mut parts = rest.split('/');
        let server = parts.next().unwrap_or("");
        let share = parts.next().unwrap_or("");
        format!("//{server}/{share}")
    } else if unified.len() >= 2 && unified.as_bytes()[1] == b':' {
        format!("{}/", &unified[..2])
    } else if unified.starts_with('/') {
        "/".to_owned()
    } else {
        String::new()
    };
    let rest = &unified[root.len()..];
    let segments = rest
        .split('/')
        .filter(|s| !s.is_empty())
        .map(str::to_owned)
        .collect();
    (root, segments)
}

fn join_path(directory: &str, segment: &str) -> String {
    if directory.is_empty() {
        segment.to_owned()
    } else if directory.ends_with('/') || directory.ends_with('\\') {
        format!("{directory}{segment}")
    } else {
        format!("{directory}/{segment}")
    }
}

/// `Glob`: walks a pattern one segment at a time.
fn glob(pattern: &str, found: &mut Vec<String>) {
    let (root, segments) = split_pattern(pattern);
    if segments.is_empty() {
        return;
    }
    walk_glob(&root, &segments, 0, found);
}

fn walk_glob(directory: &str, segments: &[String], index: usize, found: &mut Vec<String>) {
    let segment = &segments[index];
    let last = index == segments.len() - 1;

    if !has_wildcard(segment) {
        let path = join_path(directory, segment);
        if last {
            if Path::new(&path).is_file() {
                found.push(path);
            }
        } else if Path::new(&path).is_dir() {
            walk_glob(&path, segments, index + 1, found);
        }
        return;
    }

    let read_dir = if directory.is_empty() { "." } else { directory };
    let entries = match std::fs::read_dir(read_dir) {
        Ok(entries) => entries,
        Err(_) => return,
    };
    for entry in entries.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if !wildcard(segment, &name) {
            continue;
        }
        let path = entry.path().to_string_lossy().into_owned();
        if last {
            if entry.path().is_file() {
                found.push(path);
            }
        } else if entry.path().is_dir() {
            walk_glob(&path, segments, index + 1, found);
        }
    }
}

/// `Wildcard`: "*" for any run of characters and "?" for exactly one,
/// matched without regard to case.
fn wildcard(pattern: &str, text: &str) -> bool {
    let pattern: Vec<char> = pattern.to_uppercase().chars().collect();
    let text: Vec<char> = text.to_uppercase().chars().collect();
    let mut p = 0usize;
    let mut t = 0usize;
    let mut star: Option<usize> = None;
    while t < text.len() {
        if p < pattern.len() && (pattern[p] == '?' || pattern[p] == text[t]) {
            p += 1;
            t += 1;
        } else if p < pattern.len() && pattern[p] == '*' {
            star = Some(p);
            p += 1;
        } else if let Some(star_pos) = star {
            p = star_pos + 1;
            t += 1;
        } else {
            return false;
        }
    }
    while p < pattern.len() && pattern[p] == '*' {
        p += 1;
    }
    p == pattern.len()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU32, Ordering};

    static COUNTER: AtomicU32 = AtomicU32::new(0);

    fn temp_dir(name: &str) -> std::path::PathBuf {
        let id = COUNTER.fetch_add(1, Ordering::Relaxed);
        let dir = std::env::temp_dir().join(format!("gui-core-load-{}-{}", std::process::id(), id));
        std::fs::create_dir_all(dir.join(name)).unwrap();
        dir
    }

    #[test]
    fn includes_load_after_the_including_file() {
        let dir = temp_dir("include");
        std::fs::write(dir.join("base.conf"), "font-size = 12\nfont-family = Base\n").unwrap();
        std::fs::write(
            dir.join("main.conf"),
            "font-size = 10\nconfig-file = base.conf\n",
        )
        .unwrap();

        let loaded = load_files(
            &[dir.join("main.conf").to_string_lossy().into_owned()],
            false,
            "",
            "",
        );
        // The include's value wins; list options append.
        assert_eq!(loaded.raw.last("font-size"), Some("12"));
        assert_eq!(loaded.raw.last("font-family"), Some("Base"));
        assert_eq!(loaded.config_files.len(), 1);
        assert!(loaded.config_files[0].ends_with("base.conf"));
    }

    #[test]
    fn missing_include_is_reported_and_optional_is_silent() {
        let dir = temp_dir("missing");
        std::fs::write(
            dir.join("main.conf"),
            "config-file = ?missing.conf\nconfig-file = gone.conf\n",
        )
        .unwrap();
        let loaded = load_files(
            &[dir.join("main.conf").to_string_lossy().into_owned()],
            false,
            "",
            "",
        );
        let warnings: Vec<_> = loaded
            .raw
            .diagnostics
            .iter()
            .filter(|d| d.key == "config-file")
            .collect();
        assert_eq!(warnings.len(), 1);
        assert!(warnings[0].message.starts_with("file not found:"));
    }

    #[test]
    fn glob_expands_sorted_matches() {
        let dir = temp_dir("glob");
        std::fs::write(dir.join("10-b.conf"), "font-size = 10\n").unwrap();
        std::fs::write(dir.join("02-a.conf"), "font-size = 11\n").unwrap();
        std::fs::write(dir.join("readme.txt"), "x\n").unwrap();

        let pattern = dir.join("*.conf").to_string_lossy().into_owned();
        let mut diagnostics = Vec::new();
        let found = expand(&pattern, false, &mut diagnostics);
        assert_eq!(found.len(), 2);
        assert!(found[0].ends_with("02-a.conf"));
        assert!(found[1].ends_with("10-b.conf"));
        assert!(diagnostics.is_empty());

        let none = expand(&dir.join("*.nope").to_string_lossy(), false, &mut diagnostics);
        assert!(none.is_empty());
        assert_eq!(diagnostics.len(), 1);
        assert!(diagnostics[0].message.starts_with("no file matches:"));
    }

    #[test]
    fn cycles_are_ignored() {
        let dir = temp_dir("cycle");
        std::fs::write(dir.join("a.conf"), "config-file = b.conf\n").unwrap();
        std::fs::write(dir.join("b.conf"), "config-file = a.conf\n").unwrap();
        let loaded = load_files(
            &[dir.join("a.conf").to_string_lossy().into_owned()],
            false,
            "",
            "",
        );
        assert!(loaded
            .raw
            .diagnostics
            .iter()
            .any(|d| d.message.contains("cycle ignored")));
    }

    #[test]
    fn path_values_resolve_against_the_including_file_directory() {
        let dir = temp_dir("paths");
        let sub = dir.join("conf.d");
        std::fs::create_dir_all(&sub).unwrap();
        std::fs::write(sub.join("theme.conf"), "background-image = bg.png\n").unwrap();
        std::fs::write(dir.join("main.conf"), "config-file = conf.d/theme.conf\n").unwrap();

        let loaded = load_files(
            &[dir.join("main.conf").to_string_lossy().into_owned()],
            false,
            "",
            "",
        );
        let background = loaded.raw.last("background-image").unwrap();
        assert!(background.ends_with("/conf.d/bg.png"), "got {background}");
    }

    #[test]
    fn wildcard_matching() {
        assert!(wildcard("*.conf", "theme.conf"));
        assert!(wildcard("th?me.conf", "theme.conf"));
        assert!(!wildcard("*.conf", "theme.txt"));
        assert!(wildcard("*", "anything"));
    }
}
