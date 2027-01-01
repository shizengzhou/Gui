//! Copy/paste text and path transforms (`ClipboardText.cs`, `ClipboardPaths.cs`).

/// Shell / platform quoting style for file paths pasted onto a command line.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum QuoteStyle {
    /// POSIX shell single-quoting: `'...'` with internal `'` escaped as `'\''`.
    PosixShell,
    /// C# `ClipboardPaths.Quote` behavior: wrap in `"..."` with no inner escaping.
    WindowsDoubleQuote,
}

/// Wraps terminal text into a preformatted HTML document, escaping like .NET
/// `WebUtility.HtmlEncode` (verified against .NET 10 on all Unicode scalar values).
pub fn html_from_plain(plain: &str) -> String {
    let mut body = String::with_capacity(plain.len());
    for ch in plain.chars() {
        match ch {
            '"' => body.push_str("&quot;"),
            '&' => body.push_str("&amp;"),
            '\'' => body.push_str("&#39;"),
            '<' => body.push_str("&lt;"),
            '>' => body.push_str("&gt;"),
            c if ('\u{A0}'..='\u{FF}').contains(&c) || (c as u32) >= 0x10000 => {
                body.push_str(&format!("&#{};", c as u32));
            }
            c => body.push(c),
        }
    }
    format!(
        "<!DOCTYPE html><html><head><meta charset=\"utf-8\"></head><body><pre style=\"font-family:Consolas,monospace;white-space:pre-wrap\">{body}</pre></body></html>"
    )
}

/// Trims `' '`, `'\t'`, `'\r'` at the end of every `\n`-separated line, keeping indentation
/// and the exact `\n` line breaks.
pub fn trim_trailing_spaces(value: &str) -> String {
    value
        .split('\n')
        .map(|line| line.trim_end_matches([' ', '\t', '\r']))
        .collect::<Vec<_>>()
        .join("\n")
}

/// True when pasting needs confirmation: a newline (`\n`, `\r`) or a Unicode control
/// character (`Cc`, matching .NET `char.IsControl`) other than tab `'\t'`.
pub fn is_unsafe_paste(text: &str) -> bool {
    text.chars().any(|c| {
        if c == '\n' || c == '\r' {
            return true;
        }
        c.is_control() && c != '\t'
    })
}

/// Quotes a path using the selected `QuoteStyle`.
pub fn quote_path(path: &str, style: QuoteStyle) -> String {
    match style {
        QuoteStyle::WindowsDoubleQuote => format!("\"{path}\""),
        QuoteStyle::PosixShell => {
            let mut out = String::with_capacity(path.len() + 2);
            out.push('\'');
            let mut chars = path.chars().peekable();
            while let Some(c) = chars.next() {
                if c == '\'' {
                    out.push_str("'\\''");
                } else {
                    out.push(c);
                }
            }
            out.push('\'');
            out
        }
    }
}

/// C# `ClipboardPaths.Quote` (double quotes).
pub fn quote_windows_path(path: &str) -> String {
    quote_path(path, QuoteStyle::WindowsDoubleQuote)
}

/// POSIX single-quote escaping (`'a'\''b'` for `a'b`).
pub fn quote_posix_path(path: &str) -> String {
    quote_path(path, QuoteStyle::PosixShell)
}

/// Joins paths into one pasteable line, one quoted token per file, separated by spaces.
pub fn join_paths<S: AsRef<str>>(paths: &[S], style: QuoteStyle) -> String {
    paths
        .iter()
        .map(|p| quote_path(p.as_ref(), style))
        .collect::<Vec<_>>()
        .join(" ")
}

/// C# `ClipboardPaths.Join` (double-quoted paths).
pub fn join_windows_paths<S: AsRef<str>>(paths: &[S]) -> String {
    join_paths(paths, QuoteStyle::WindowsDoubleQuote)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn html_escapes_markup_like_dotnet() {
        let html = html_from_plain("<tag> & \"text\" it's");
        assert!(html.contains("&lt;tag&gt; &amp; &quot;text&quot; it&#39;s"));
        assert!(html.contains("white-space:pre-wrap"));
        assert!(html.starts_with("<!DOCTYPE html><html><head><meta charset=\"utf-8\">"));
        // .NET WebUtility.HtmlEncode leaves non-Latin BMP chars alone, escapes U+00A0..U+00FF.
        let h2 = html_from_plain("é中\u{00a0}\u{1F600}");
        assert!(h2.contains("&#233;中&#160;&#128512;"));
    }

    #[test]
    fn trim_and_unsafe_match_csharp() {
        assert_eq!(trim_trailing_spaces("  a  \nb\t\r\n\tc\t "), "  a\nb\n\tc");
        assert!(!is_unsafe_paste("ls\t-la"));
        assert!(!is_unsafe_paste("héllo 中 \u{2028}")); // line separator Zl is not Cc
        assert!(is_unsafe_paste("ls\nrm -rf"));
        assert!(is_unsafe_paste("ls\r\nwhoami"));
        assert!(is_unsafe_paste("x\u{7}y"));
        assert!(is_unsafe_paste("x\u{85}y"));
        assert!(is_unsafe_paste("x\u{200b}y") == false); // zero-width space is Cf, not Cc
    }

    #[test]
    fn quotes_posix_and_windows() {
        assert_eq!(
            quote_windows_path("C:\\Users\\szz\\file.txt"),
            "\"C:\\Users\\szz\\file.txt\""
        );
        assert_eq!(
            join_windows_paths(&["C:\\a.txt", "D:\\my file.txt"]),
            "\"C:\\a.txt\" \"D:\\my file.txt\""
        );
        assert_eq!(join_windows_paths::<&str>(&[]), "");
        assert_eq!(quote_posix_path("a'b"), "'a'\\''b'");
        assert_eq!(quote_posix_path("/tmp/my file"), "'/tmp/my file'");
    }
}
