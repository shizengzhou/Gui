//! "key-remap" modifier remapping (`Gui.Core/Keys/KeyRemap.cs`).
//!
//! Remaps are one-way and never transitive: with `ctrl=super` and `alt=ctrl`, Alt acts as
//! Ctrl (not Super). Sided entries (`left_ctrl=...`) win over generic ones (`ctrl=...`),
//! and the last matching entry wins among entries of equal specificity.

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum KeyModifier {
    Ctrl,
    Alt,
    Shift,
    Super,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct KeyRemap {
    pub from: KeyModifier,
    pub to: KeyModifier,
    pub left: bool,
    pub right: bool,
}

impl KeyRemap {
    pub const fn new(from: KeyModifier, to: KeyModifier, left: bool, right: bool) -> Self {
        Self {
            from,
            to,
            left,
            right,
        }
    }

    /// True when the line names the source modifier without a side.
    pub fn is_generic(&self) -> bool {
        self.left && self.right
    }

    pub fn generic(&self) -> bool {
        self.is_generic()
    }

    pub fn parse(entry: &str) -> Result<Self, String> {
        parse_remap(entry)
    }
}

/// Parses `"from=to"`, where each side is a generic or `left_`/`right_` modifier name.
pub fn parse_remap(entry: &str) -> Result<KeyRemap, String> {
    let separator = entry
        .find('=')
        .ok_or_else(|| "expected from=to".to_string())?;
    if separator == 0 || separator == entry.len() - 1 {
        return Err("expected from=to".to_string());
    }

    let (from, sided, right) = parse_name(&entry[..separator])?;
    let (to, _, _) = parse_name(&entry[separator + 1..])?;

    Ok(KeyRemap {
        from,
        to,
        left: !(sided && right),
        right: !(sided && !right),
    })
}

fn parse_name(text: &str) -> Result<(KeyModifier, bool, bool), String> {
    let mut name = text.trim().to_lowercase();
    let mut sided = false;
    let mut right = false;

    if let Some(rest) = name.strip_prefix("left_") {
        sided = true;
        name = rest.to_string();
    } else if let Some(rest) = name.strip_prefix("right_") {
        sided = true;
        right = true;
        name = rest.to_string();
    }

    let modifier = match name.as_str() {
        "ctrl" | "control" => KeyModifier::Ctrl,
        "alt" | "option" | "opt" => KeyModifier::Alt,
        "shift" => KeyModifier::Shift,
        "super" | "cmd" | "command" | "win" | "windows" | "meta" | "logo" => KeyModifier::Super,
        _ => return Err(format!("unknown modifier '{}'", text.trim())),
    };
    Ok((modifier, sided, right))
}

/// Matches a physical modifier against a remap slice (C# `KeyRemapTable.Match`).
pub fn match_key(remaps: &[KeyRemap], from: KeyModifier, right: bool) -> KeyModifier {
    let mut mapped = from;
    let mut sided = false;

    for remap in remaps {
        if remap.from != from {
            continue;
        }
        if remap.is_generic() {
            if !sided {
                mapped = remap.to;
            }
        } else if if right { remap.right } else { remap.left } {
            mapped = remap.to;
            sided = true;
        }
    }
    mapped
}

/// Owned list of remaps with convenience constructors and matching.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct KeyRemapTable {
    remaps: Vec<KeyRemap>,
}

impl KeyRemapTable {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn from_remaps(remaps: Vec<KeyRemap>) -> Self {
        Self { remaps }
    }

    /// Builds a table from lines, keeping the valid ones and returning any parse errors.
    pub fn from_lines<I, S>(lines: I) -> (Self, Vec<String>)
    where
        I: IntoIterator<Item = S>,
        S: AsRef<str>,
    {
        let mut remaps = Vec::new();
        let mut errors = Vec::new();
        for line in lines {
            let text = line.as_ref().trim();
            if text.is_empty() || text.starts_with('#') {
                continue;
            }
            match parse_remap(text) {
                Ok(r) => remaps.push(r),
                Err(e) => errors.push(e),
            }
        }
        (Self { remaps }, errors)
    }

    pub fn insert(&mut self, remap: KeyRemap) {
        self.remaps.push(remap);
    }

    pub fn push_line(&mut self, line: &str) -> Result<(), String> {
        let remap = parse_remap(line)?;
        self.remaps.push(remap);
        Ok(())
    }

    pub fn apply(&self, from: KeyModifier, right: bool) -> KeyModifier {
        match_key(&self.remaps, from, right)
    }

    pub fn match_key(&self, from: KeyModifier, right: bool) -> KeyModifier {
        self.apply(from, right)
    }

    pub fn remaps(&self) -> &[KeyRemap] {
        &self.remaps
    }

    pub fn is_empty(&self) -> bool {
        self.remaps.is_empty()
    }

    pub fn len(&self) -> usize {
        self.remaps.len()
    }
}

impl From<Vec<KeyRemap>> for KeyRemapTable {
    fn from(remaps: Vec<KeyRemap>) -> Self {
        Self { remaps }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_and_precedence() {
        let r = parse_remap("left_control=right_alt").unwrap();
        assert_eq!(
            (r.from, r.to, r.is_generic()),
            (KeyModifier::Ctrl, KeyModifier::Alt, false)
        );
        assert_eq!(r.left, true);
        assert_eq!(r.right, false);
        assert_eq!(match_key(&[r], KeyModifier::Ctrl, false), KeyModifier::Alt);
        assert_eq!(match_key(&[r], KeyModifier::Ctrl, true), KeyModifier::Ctrl);

        for (s, f, t) in [
            ("control=super", KeyModifier::Ctrl, KeyModifier::Super),
            ("option=shift", KeyModifier::Alt, KeyModifier::Shift),
            ("cmd=ctrl", KeyModifier::Super, KeyModifier::Ctrl),
            ("command=ctrl", KeyModifier::Super, KeyModifier::Ctrl),
            ("win=ctrl", KeyModifier::Super, KeyModifier::Ctrl),
            ("meta=alt", KeyModifier::Super, KeyModifier::Alt),
            ("logo=ctrl", KeyModifier::Super, KeyModifier::Ctrl),
            (" Shift = Alt ", KeyModifier::Shift, KeyModifier::Alt),
        ] {
            let r = parse_remap(s).unwrap();
            assert_eq!((r.from, r.to), (f, t), "{s}");
        }

        for bad in [
            "ctrl",
            "ctrl=",
            "=super",
            "ctrl=hyper",
            "bottom_ctrl=alt",
            "left_ctrl=",
        ] {
            assert!(parse_remap(bad).is_err(), "{bad} must fail");
        }
    }

    #[test]
    fn non_transitive_and_sided_and_last_wins() {
        let table = vec![
            parse_remap("ctrl=super").unwrap(),
            parse_remap("alt=ctrl").unwrap(),
        ];
        assert_eq!(
            match_key(&table, KeyModifier::Alt, false),
            KeyModifier::Ctrl
        );
        assert_eq!(
            match_key(&table, KeyModifier::Ctrl, false),
            KeyModifier::Super
        );

        let table = vec![
            parse_remap("ctrl=alt").unwrap(),
            parse_remap("left_ctrl=shift").unwrap(),
        ];
        assert_eq!(
            match_key(&table, KeyModifier::Ctrl, false),
            KeyModifier::Shift
        );
        assert_eq!(match_key(&table, KeyModifier::Ctrl, true), KeyModifier::Alt);
        // Generic after sided still cannot override a sided match for that side.
        let mut both = table.clone();
        both.push(parse_remap("ctrl=super").unwrap());
        assert_eq!(
            match_key(&both, KeyModifier::Ctrl, false),
            KeyModifier::Shift
        );
        assert_eq!(
            match_key(&both, KeyModifier::Ctrl, true),
            KeyModifier::Super
        );

        let table = vec![
            parse_remap("ctrl=alt").unwrap(),
            parse_remap("ctrl=shift").unwrap(),
        ];
        assert_eq!(
            match_key(&table, KeyModifier::Ctrl, false),
            KeyModifier::Shift
        );
    }
}
