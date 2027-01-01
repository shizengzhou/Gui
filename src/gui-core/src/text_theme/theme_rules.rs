//! Pure theme rules from `Gui.Core/Theme`: `ThemeNames` and `BackdropChoice`.

pub const LIGHT_THEME_NAME: &str = "Gui Light";
pub const DARK_THEME_NAME: &str = "Gui Dark";

/// Simple uppercase used by .NET OrdinalCasing (`OrdinalIgnoreCase`):
/// 1-to-1 mapping only (multi-char full folds such as `'ß' -> "SS"` never apply),
/// plus the exact special cases where .NET's invariant ordinal table differs from
/// Rust's full `to_uppercase`.
fn ordinal_canonical(c: char) -> char {
    match c {
        // Dotless i and long s do not fold into ASCII I/S under OrdinalIgnoreCase.
        '\u{0131}' | '\u{017F}' => c,
        // Beria Erfe letters are cased in newer Unicode tables than .NET OrdinalCasing uses.
        '\u{16EA0}'..='\u{16EB8}' | '\u{16EBB}'..='\u{16ED3}' => c,
        // Greek letters with ypogegrammeni uppercase to their titlecase form (not full expansion).
        '\u{1F80}'..='\u{1F87}' | '\u{1F90}'..='\u{1F97}' | '\u{1FA0}'..='\u{1FA7}' => {
            char::from_u32(c as u32 + 8).unwrap_or(c)
        }
        '\u{1FB3}' => '\u{1FBC}',
        '\u{1FC3}' => '\u{1FCC}',
        '\u{1FF3}' => '\u{1FFC}',
        _ => simple_upper(c),
    }
}

fn simple_upper(c: char) -> char {
    let mut upper = c.to_uppercase();
    let first = upper.next().unwrap_or(c);
    if upper.next().is_some() {
        c
    } else {
        first
    }
}

/// .NET `StringComparison.OrdinalIgnoreCase` on strings.
pub fn ordinal_ignore_case_eq(a: &str, b: &str) -> bool {
    if a == b {
        return true;
    }
    let mut left = a.chars();
    let mut right = b.chars();
    loop {
        match (left.next(), right.next()) {
            (None, None) => return true,
            (Some(x), Some(y)) => {
                if x != y && ordinal_canonical(x) != ordinal_canonical(y) {
                    return false;
                }
            }
            _ => return false,
        }
    }
}

fn canonical_theme_name(value: &str) -> &str {
    let key = value.trim();
    if ordinal_ignore_case_eq(key, "light") {
        LIGHT_THEME_NAME
    } else if ordinal_ignore_case_eq(key, "dark") {
        DARK_THEME_NAME
    } else {
        key
    }
}

/// Compares the legacy `"light"`/`"dark"` spellings with their full names
/// (`ThemeNames.Equal`).
pub fn theme_names_equal(configured: &str, name: &str) -> bool {
    ordinal_ignore_case_eq(canonical_theme_name(configured), canonical_theme_name(name))
}

/// Which DWM material a translucent window puts behind its content (`BackdropKind`).
/// Numeric values match the C# enum exactly.
#[repr(i32)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BackdropKind {
    Acrylic = 0,
    Mica = 1,
    MicaAlt = 2,
}

/// Resolves `"window-backdrop"` against the materials the running Windows build offers
/// (`BackdropChoice.Resolve`). `wanted` matching is ordinal case-sensitive.
pub fn resolve_backdrop(
    wanted: &str,
    windows11: bool,
    mica_supported: bool,
    acrylic_supported: bool,
) -> (Option<BackdropKind>, Option<String>) {
    if windows11 {
        if wanted == "acrylic" {
            return (
                if acrylic_supported {
                    Some(BackdropKind::Acrylic)
                } else {
                    None
                },
                None,
            );
        }
        if mica_supported {
            return (
                Some(if wanted == "micaalt" {
                    BackdropKind::MicaAlt
                } else {
                    BackdropKind::Mica
                }),
                None,
            );
        }
        if !acrylic_supported {
            return (None, None);
        }
        return (
            Some(BackdropKind::Acrylic),
            Some(format!(
                "window-backdrop = {wanted} is not available on this build of Windows; \
                 the window layer uses acrylic"
            )),
        );
    }

    if !acrylic_supported {
        return (None, None);
    }
    if wanted != "acrylic" {
        return (
            Some(BackdropKind::Acrylic),
            Some(format!(
                "window-backdrop = {wanted} has no effect on Windows 10; \
                 the window layer uses acrylic"
            )),
        );
    }
    (Some(BackdropKind::Acrylic), None)
}
