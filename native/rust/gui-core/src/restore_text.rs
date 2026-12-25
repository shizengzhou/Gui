//! Restored-session divider banner handling
//! (`Gui.Core/Terminal/TerminalSession.cs` `WithoutDividers`).

pub const DIVIDER_MARKER: &str = "── restored · session ended";

/// Removes divider lines left by a previous restore, matching C# line-by-line:
/// split on `'\n'`, skip lines containing the marker, append `line + '\n'` for each survivor.
pub fn without_dividers(text: &str) -> String {
    if !text.contains(DIVIDER_MARKER) {
        return text.to_owned();
    }

    let mut kept = String::with_capacity(text.len());
    for line in text.split('\n') {
        if line.contains(DIVIDER_MARKER) {
            continue;
        }
        kept.push_str(line);
        kept.push('\n');
    }
    kept
}

/// Holds pending restored text until consumed (`Set` / `Take` / `Length`).
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct RestoreText {
    text: String,
}

impl RestoreText {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn set(&mut self, text: &str) {
        self.text.clear();
        self.text.push_str(text);
    }

    pub fn take(&mut self) -> String {
        std::mem::take(&mut self.text)
    }

    /// Length in UTF-16 code units, matching C# `string.Length`.
    pub fn len(&self) -> usize {
        self.text.encode_utf16().count()
    }

    pub fn is_empty(&self) -> bool {
        self.text.is_empty()
    }

    pub fn as_str(&self) -> &str {
        &self.text
    }
}
