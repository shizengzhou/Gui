//! Resolving a matched relative link path against a working directory
//! (`Gui.Core/Interaction/LinkPath.cs`).

use std::path::{Component, Path, PathBuf};

/// Ghostty resolves a relative path match against the terminal's working directory and
/// only uses the result when it exists; everything else goes to the opener unchanged.
pub fn resolve_for_opening(text: &str, working_directory: &str) -> String {
    if is_path_rooted(text)
        || working_directory.is_empty()
        || text.contains('\0')
        || working_directory.contains('\0')
    {
        return text.to_owned();
    }

    let joined = Path::new(working_directory).join(text);
    let absolute = if joined.is_absolute() {
        joined
    } else {
        match std::env::current_dir() {
            Ok(cwd) => cwd.join(joined),
            Err(_) => return text.to_owned(),
        }
    };

    // Lexical normalization only (`Path.GetFullPath` does not resolve symlinks).
    let resolved = normalize_lexically(&absolute);
    if resolved.is_file() || resolved.is_dir() {
        return resolved.to_string_lossy().into_owned();
    }
    text.to_owned()
}

fn is_path_rooted(text: &str) -> bool {
    if cfg!(windows) {
        text.starts_with('/') || text.starts_with('\\') || text.as_bytes().get(1) == Some(&b':')
    } else {
        text.starts_with('/')
    }
}

fn normalize_lexically(path: &Path) -> PathBuf {
    let mut out = PathBuf::new();
    for comp in path.components() {
        match comp {
            Component::Prefix(prefix) => out.push(prefix.as_os_str()),
            Component::RootDir => out.push(Path::new(std::path::MAIN_SEPARATOR_STR)),
            Component::CurDir => {}
            Component::ParentDir => {
                // Do not pop past a root or prefix; pop a normal segment when present.
                let last_is_normal =
                    matches!(out.components().next_back(), Some(Component::Normal(_)));
                if last_is_normal {
                    out.pop();
                } else if !out.has_root() {
                    out.push("..");
                }
            }
            Component::Normal(seg) => out.push(seg),
        }
    }
    out
}
