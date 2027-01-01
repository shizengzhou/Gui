//! Terminal profiles (`Gui.Core/Config/TerminalProfiles.cs`).
//!
//! The "profile" entries carry only ids in the config; each id names a
//! `key = value` file in the "profiles" folder beside the config. A built-in
//! id can be referenced before anything was ever saved. The warning strings
//! the C# version sends to the app log come back as the second element of the
//! [`load`](fn.load) result so the host can decide where they go.

use super::resolved::TerminalProfile;
use super::config_syntax::RawConfig;
use std::path::Path;

pub const KEY: &str = "profile";

/// The value that stands for "the user removed every profile".
pub const NONE_MARKER: &str = "none";

/// The built-ins' ids are fixed so "new-tab-profile" can name one before the
/// list has ever been saved to the profiles folder.
pub const WINDOWS_POWERSHELL_ID: &str = "627fff6d-cf1b-4145-a5c3-031b22dd34cf";

/// The built-in profiles.
pub fn defaults() -> Vec<TerminalProfile> {
    vec![
        profile("Command Prompt", "cmd.exe", "", false, "32c080c0-4e4a-445b-8505-18fc3a6231d1"),
        profile("Windows PowerShell", "powershell.exe", "", false, WINDOWS_POWERSHELL_ID),
        profile("PowerShell", "pwsh.exe", "", false, "3598fa6a-6ebd-4f3e-9eb8-81fa31e03aac"),
        profile("WSL", "wsl.exe", "", false, "da300899-5b3e-4808-993c-7488ff79aab0"),
        profile(
            "Command Prompt (Administrator)",
            "cmd.exe",
            "",
            true,
            "212f171c-5bd1-45a7-9ece-fb34f66a8707",
        ),
        profile(
            "Windows PowerShell (Administrator)",
            "powershell.exe",
            "",
            true,
            "e0f11131-6913-4417-8055-cf31817fe615",
        ),
        profile(
            "PowerShell (Administrator)",
            "pwsh.exe",
            "",
            true,
            "51eca836-03b5-48bc-8f4f-fdf7600a857d",
        ),
    ]
}

fn profile(name: &str, command: &str, working_directory: &str, administrator: bool, id: &str) -> TerminalProfile {
    TerminalProfile {
        name: name.to_owned(),
        command: command.to_owned(),
        working_directory: working_directory.to_owned(),
        administrator,
        id: id.to_owned(),
    }
}

/// The "profiles" folder beside a config file. `default_config_file` is the
/// host's `Config.ConfigFile()` fallback used when `config_file` is empty.
pub fn directory_for(config_file: &str, default_config_file: &str) -> String {
    let effective = if !config_file.is_empty() {
        config_file
    } else {
        default_config_file
    };
    if effective.is_empty() {
        return String::new();
    }
    let full = lexical_parent(effective);
    if full.is_empty() {
        return String::new();
    }
    format!("{full}/profiles")
}

/// The parent directory of a path, lexically (approximates
/// `Path.GetDirectoryName(Path.GetFullPath(...))`).
fn lexical_parent(path: &str) -> String {
    let unified = path.replace('\\', "/");
    let trimmed = unified.trim_end_matches('/');
    match trimmed.rfind('/') {
        Some(0) => "/".to_owned(),
        Some(index) => trimmed[..index].to_owned(),
        None => String::new(),
    }
}

/// The configured profiles, or the built-in set when the key is absent.
/// Returns `(profiles, warnings)`; the warnings mirror the C# `Diag.Warn`
/// calls ("not a profile id", "profile file missing or unreadable").
pub fn load(raw: &RawConfig, directory: &str) -> (Vec<TerminalProfile>, Vec<String>) {
    let lines = raw.all(KEY);
    if lines.is_empty() {
        return (defaults(), Vec::new());
    }

    let mut profiles = Vec::with_capacity(lines.len());
    let mut warnings = Vec::new();
    let mut seen: Vec<String> = Vec::new();
    let mut cleared = false;

    for raw_line in lines {
        let line = raw_line.trim();
        if line.eq_ignore_ascii_case(NONE_MARKER) {
            cleared = true;
            continue;
        }
        if !is_id(line) {
            warnings.push(format!("not a profile id: {line}"));
            continue;
        }
        if seen.iter().any(|id| id.eq_ignore_ascii_case(line)) {
            continue;
        }
        seen.push(line.to_owned());
        match read_profile(&format!("{directory}/{line}")) {
            Some(mut stored) => {
                stored.id = line.to_owned();
                profiles.push(stored);
            }
            None => warnings.push(format!("profile file missing or unreadable: {line}")),
        }
    }

    // A key that only holds malformed ids is treated like an unset one, so a
    // hand-edited typo still leaves a usable shell.
    if !profiles.is_empty() {
        return (profiles, warnings);
    }
    let result = if cleared { Vec::new() } else { defaults() };
    (result, warnings)
}

/// `Save`: writes one file per profile under `directory`, drops files the list
/// no longer references, and returns the profiles with their ids filled in.
/// The config lines are the caller's job: see [`lines`].
pub fn save(
    profiles: &[TerminalProfile],
    directory: &str,
) -> (Vec<TerminalProfile>, Vec<String>) {
    let mut saved = Vec::with_capacity(profiles.len());
    let mut warnings = Vec::new();
    if directory.is_empty() {
        return (saved, warnings);
    }
    if std::fs::create_dir_all(directory).is_err() {
        warnings.push("cannot create the profiles directory".to_owned());
        return (saved, warnings);
    }

    let mut ids: Vec<String> = Vec::new();
    for stored in profiles {
        let id = if is_id(&stored.id) && !ids.iter().any(|id| id.eq_ignore_ascii_case(&stored.id)) {
            stored.id.clone()
        } else {
            new_id(&mut ids)
        };
        ids.push(id.clone());
        match write_profile(&format!("{directory}/{id}"), stored) {
            Ok(()) => {
                let mut with_id = stored.clone();
                with_id.id = id;
                saved.push(with_id);
            }
            Err(error) => warnings.push(format!("cannot write profile {id}: {error}")),
        }
    }

    // Only files this list manages are removed: a name that is not a profile
    // id (a note, a user's own file) is left alone.
    if let Ok(entries) = std::fs::read_dir(directory) {
        for entry in entries.flatten() {
            let name = entry.file_name().to_string_lossy().into_owned();
            if is_id(&name) && !ids.iter().any(|id| id.eq_ignore_ascii_case(&name)) {
                if std::fs::remove_file(entry.path()).is_err() {
                    warnings.push("cannot prune the profiles directory".to_owned());
                }
            }
        }
    }

    (saved, warnings)
}

/// The config lines for a saved list: one id per profile, or the cleared marker.
pub fn lines(profiles: &[TerminalProfile]) -> Vec<String> {
    if profiles.is_empty() {
        return vec![NONE_MARKER.to_owned()];
    }
    profiles.iter().map(|p| p.id.clone()).collect()
}

/// `IsId`: a GUID in the "D" format (8-4-4-4-12 hexadecimal, hyphenated).
pub fn is_id(value: &str) -> bool {
    let bytes = value.as_bytes();
    if bytes.len() != 36 {
        return false;
    }
    for (index, byte) in bytes.iter().enumerate() {
        match index {
            8 | 13 | 18 | 23 => {
                if *byte != b'-' {
                    return false;
                }
            }
            _ => {
                if !bytes[index].is_ascii_hexdigit() {
                    return false;
                }
            }
        }
    }
    true
}

/// `NewId`: a fresh unique id. The core has no GUID generator, so this builds
/// one from the clock, the process id and a counter — uniqueness is what
/// profile ids need, not cryptographic randomness.
fn new_id(used: &mut Vec<String>) -> String {
    loop {
        let id = generate_id();
        if !used.iter().any(|existing| existing.eq_ignore_ascii_case(&id)) {
            used.push(id.clone());
            return id;
        }
    }
}

fn generate_id() -> String {
    use std::sync::atomic::{AtomicU32, Ordering};
    static COUNTER: AtomicU32 = AtomicU32::new(0);
    let nanos = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_nanos() as u64)
        .unwrap_or(0);
    let pid = std::process::id() as u64;
    let counter = COUNTER.fetch_add(1, Ordering::Relaxed) as u64;
    // xorshift-style mix so successive calls in the same nanosecond differ.
    let mut a = nanos ^ (pid << 17) ^ (counter.wrapping_mul(0x9E37_79B9_7F4A_7C15));
    let mut next = move || {
        a ^= a << 13;
        a ^= a >> 7;
        a ^= a << 17;
        a
    };
    // GUID "D" layout: 8-4-4-4-12 hexadecimal digits.
    let mut hex = String::with_capacity(36);
    for (index, width) in [8usize, 4, 4, 4, 12].iter().enumerate() {
        if index > 0 {
            hex.push('-');
        }
        let word = next() & ((1u64 << (width * 4)) - 1);
        hex.push_str(&format!("{:0width$x}", word, width = width));
    }
    hex
}

fn read_profile(path: &str) -> Option<TerminalProfile> {
    let text = std::fs::read_to_string(path).ok()?;
    let mut name = String::new();
    let mut command = String::new();
    let mut working_directory = String::new();
    let mut administrator = false;

    for raw in text.split('\n') {
        let line = raw.trim().trim_start_matches('\u{FEFF}');
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let Some(separator) = line.find('=') else { continue };
        let key = line[..separator].trim().to_lowercase();
        let value = line[separator + 1..].trim();
        match key.as_str() {
            "name" => name = value.to_owned(),
            "command" => command = value.to_owned(),
            "working-directory" | "cwd" => working_directory = value.to_owned(),
            "administrator" => administrator = is_true(value),
            _ => {}
        }
    }

    if name.is_empty() || command.is_empty() {
        return None;
    }
    Some(TerminalProfile {
        name,
        command,
        working_directory,
        administrator,
        id: String::new(),
    })
}

fn write_profile(path: &str, profile: &TerminalProfile) -> std::io::Result<()> {
    let text = format!(
        "name = {}\ncommand = {}\nworking-directory = {}\nadministrator = {}\n",
        one_line(&profile.name),
        one_line(&profile.command),
        one_line(&profile.working_directory),
        if profile.administrator { "true" } else { "false" },
    );
    std::fs::write(path, text)
}

/// A value has to stay on its one line; a line break becomes a space.
fn one_line(value: &str) -> String {
    value.replace(['\r', '\n'], " ").trim().to_owned()
}

fn is_true(value: &str) -> bool {
    value == "1" || value.eq_ignore_ascii_case("true") || value.eq_ignore_ascii_case("yes")
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU32, Ordering};

    static COUNTER: AtomicU32 = AtomicU32::new(0);

    fn temp_dir(name: &str) -> std::path::PathBuf {
        let id = COUNTER.fetch_add(1, Ordering::Relaxed);
        let dir = std::env::temp_dir().join(format!("gui-core-profiles-{}-{}", std::process::id(), id));
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn defaults_are_the_seven_builtins() {
        let builtins = defaults();
        assert_eq!(builtins.len(), 7);
        assert_eq!(builtins[1].name, "Windows PowerShell");
        assert_eq!(builtins[1].id, WINDOWS_POWERSHELL_ID);
        assert!(builtins[4].administrator);
    }

    #[test]
    fn absent_key_returns_defaults_none_clears() {
        let raw = RawConfig::parse("");
        let (profiles, warnings) = load(&raw, "");
        assert_eq!(profiles.len(), 7);
        assert!(warnings.is_empty());

        let raw = RawConfig::parse("profile = none\n");
        let (profiles, warnings) = load(&raw, "");
        assert!(profiles.is_empty());
        assert!(warnings.is_empty());
    }

    #[test]
    fn ids_load_from_profile_files() {
        let dir = temp_dir("ids");
        std::fs::write(
            dir.join("6f1c2d9a-4b7e-4f0d-8a3c-5e1b2d4f6a8c"),
            "name = My Shell\ncommand = /bin/zsh\nworking-directory = ~\nadministrator = yes\n",
        )
        .unwrap();
        let raw = RawConfig::parse("profile = 6f1c2d9a-4b7e-4f0d-8a3c-5e1b2d4f6a8c\nprofile = none\n");
        let (profiles, warnings) = load(&raw, dir.to_string_lossy().as_ref());
        assert_eq!(profiles.len(), 1);
        assert_eq!(profiles[0].name, "My Shell");
        assert_eq!(profiles[0].command, "/bin/zsh");
        assert!(profiles[0].administrator);
        assert_eq!(profiles[0].id, "6f1c2d9a-4b7e-4f0d-8a3c-5e1b2d4f6a8c");
        assert!(warnings.is_empty());
    }

    #[test]
    fn malformed_ids_are_reported_and_fall_back() {
        let raw = RawConfig::parse("profile = not-a-guid\nprofile = also-bad\n");
        let (profiles, warnings) = load(&raw, "");
        // Only malformed ids behaves like an unset key.
        assert_eq!(profiles.len(), 7);
        assert_eq!(warnings.len(), 2);
        assert!(warnings[0].starts_with("not a profile id:"));
    }

    #[test]
    fn missing_profile_file_falls_back_to_defaults() {
        let raw = RawConfig::parse("profile = 32c080c0-4e4a-445b-8505-18fc3a6231d1\n");
        let (profiles, warnings) = load(&raw, "/nonexistent");
        // A key whose only id has no file behaves like an unset key.
        assert_eq!(profiles.len(), 7);
        assert_eq!(warnings.len(), 1);
        assert!(warnings[0].starts_with("profile file missing or unreadable:"));
    }

    #[test]
    fn save_write_prune_roundtrip() {
        let dir = temp_dir("save");
        let profiles = vec![
            profile("One", "cmd", "", false, ""),
            profile("Two", "pwsh", "", true, "3598fa6a-6ebd-4f3e-9eb8-81fa31e03aac"),
        ];
        let (saved, warnings) = save(&profiles, dir.to_string_lossy().as_ref());
        assert!(warnings.is_empty());
        assert_eq!(saved.len(), 2);
        assert!(is_id(&saved[0].id), "empty id gets a fresh one");
        assert_eq!(saved[1].id, "3598fa6a-6ebd-4f3e-9eb8-81fa31e03aac");

        // The config lines for the saved list.
        let config_lines = lines(&saved);
        assert_eq!(config_lines, vec![saved[0].id.clone(), saved[1].id.clone()]);

        // A file no longer referenced is pruned; a non-id file is left alone.
        std::fs::write(dir.join("32c080c0-4e4a-445b-8505-18fc3a6231d1"), "orphan").unwrap();
        std::fs::write(dir.join("notes.txt"), "keep me").unwrap();
        let smaller = vec![saved[0].clone()];
        let (_, warnings) = save(&smaller, dir.to_string_lossy().as_ref());
        assert!(warnings.is_empty());
        assert!(!dir.join("32c080c0-4e4a-445b-8505-18fc3a6231d1").exists());
        assert!(dir.join("notes.txt").exists());
    }

    #[test]
    fn ids_are_validated_strictly() {
        assert!(is_id("6f1c2d9a-4b7e-4f0d-8a3c-5e1b2d4f6a8c"));
        assert!(is_id("6F1C2D9A-4B7E-4F0D-8A3C-5E1B2D4F6A8C"));
        assert!(!is_id("not-a-guid"));
        assert!(!is_id("6f1c2d9a4b7e4f0d8a3c5e1b2d4f6a8c"));
        assert!(!is_id(""));
    }

    #[test]
    fn directory_for_sits_beside_the_config() {
        assert_eq!(directory_for("/etc/gui/config", ""), "/etc/gui/profiles");
        assert_eq!(directory_for("", "/etc/gui/config"), "/etc/gui/profiles");
        assert_eq!(directory_for("", ""), "");
    }
}
