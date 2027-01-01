//! Keybind action parameter parsing (`ActionText.cs` +
//! `ActionParameterParser.cs`).
//!
//! The rules for parameterized keybind actions ("set_font_size:14",
//! "write_scrollback_file:copy,vt", "adjust_selection:page_up", "text:..."),
//! kept in the core so they are unit-testable without a window and match
//! macOS and Ghostty's `Binding.zig`.

// ---------------------------------------------------------------------------
// ActionText: the value of a "text:" keybind action
// ---------------------------------------------------------------------------

/// `ActionText.TryDecode`: decodes `text` into the bytes that go to the shell.
/// Ghostty reuses its config string parser there, so the value takes Zig
/// string-literal escapes (\n, \r, \t, \\, \', \", \xNN, \u{...}). Like
/// Ghostty, the decoding happens when the binding runs: a bad escape costs
/// one log line and the action is dropped, the config line itself stays valid.
pub fn try_decode(text: &str) -> Option<Vec<u8>> {
    let chars: Vec<char> = text.chars().collect();
    let mut buffer: Vec<u8> = Vec::with_capacity(text.len());
    let mut index = 0usize;

    while index < chars.len() {
        let escape = chars[index..].iter().position(|&c| c == '\\');
        let escape = match escape {
            Some(offset) => index + offset,
            None => {
                append(&mut buffer, &chars[index..]);
                break;
            }
        };

        if escape > index {
            append(&mut buffer, &chars[index..escape]);
        }
        if escape + 1 >= chars.len() {
            return None;
        }

        let kind = chars[escape + 1];
        index = escape + 2;
        match kind {
            'n' => buffer.push(0x0A),
            'r' => buffer.push(0x0D),
            't' => buffer.push(0x09),
            '\\' => buffer.push(0x5C),
            '\'' => buffer.push(0x27),
            '"' => buffer.push(0x22),
            'x' => {
                if index + 1 >= chars.len() {
                    return None;
                }
                let high = try_hex(chars[index])?;
                let low = try_hex(chars[index + 1])?;
                buffer.push(((high << 4) | low) as u8);
                index += 2;
            }
            'u' => {
                if index >= chars.len() || chars[index] != '{' {
                    return None;
                }
                let close = chars[index..].iter().position(|&c| c == '}')? + index;
                if close == index + 1 || close - index - 1 > 6 {
                    return None;
                }
                let mut codepoint: u32 = 0;
                for &digit in &chars[index + 1..close] {
                    codepoint = codepoint * 16 + try_hex(digit)? as u32;
                }
                // Surrogates are not codepoints, and Zig's parser rejects them too.
                if codepoint > 0x10FFFF || (0xD800..=0xDFFF).contains(&codepoint) {
                    return None;
                }
                let decoded = char::from_u32(codepoint)?;
                append(&mut buffer, &[decoded]);
                index = close + 1;
            }
            _ => return None,
        }
    }

    Some(buffer)
}

/// `ActionText.TryDecodePair`: splits "cursor_key" values — two
/// escape-decoded halves separated by the first comma, in CursorKey's field
/// order (normal, application).
pub fn try_decode_pair(value: &str) -> Option<(Vec<u8>, Vec<u8>)> {
    let comma = value.find(',')?;
    let first = try_decode(&value[..comma])?;
    let second = try_decode(&value[comma + 1..])?;
    Some((first, second))
}

fn append(buffer: &mut Vec<u8>, chars: &[char]) {
    if !chars.is_empty() {
        let run: String = chars.iter().collect();
        buffer.extend_from_slice(run.as_bytes());
    }
}

fn try_hex(c: char) -> Option<u32> {
    match c {
        '0'..='9' => Some(c as u32 - '0' as u32),
        'a'..='f' => Some(c as u32 - 'a' as u32 + 10),
        'A'..='F' => Some(c as u32 - 'A' as u32 + 10),
        _ => None,
    }
}

// ---------------------------------------------------------------------------
// ActionParameterParser
// ---------------------------------------------------------------------------

/// `TryParseSelectionAdjust`: maps Ghostty's ten adjust_selection directions
/// to GHOSTTY_SELECTION_ADJUST_* (libghostty selection.h: left=0 …
/// end_of_line=9). Ordinal and case-sensitive.
pub fn try_parse_selection_adjust(direction: &str) -> Option<i32> {
    match direction {
        "left" => Some(0),
        "right" => Some(1),
        "up" => Some(2),
        "down" => Some(3),
        "home" => Some(4),
        "end" => Some(5),
        "page_up" => Some(6),
        "page_down" => Some(7),
        "beginning_of_line" => Some(8),
        "end_of_line" => Some(9),
        _ => None,
    }
}

/// `TryParseWriteAction`: parses write_*_file parameters — "<mode>" or
/// "<mode>,<format>" where mode is copy/paste/open and format is plain/vt/html
/// (default plain).
pub fn try_parse_write_action(param: &str) -> Option<(String, String)> {
    if param.is_empty() {
        return None;
    }
    let parts: Vec<&str> = param.split(',').collect();
    if parts.is_empty() || parts.len() > 2 {
        return None;
    }
    let mode = parts[0];
    if mode != "copy" && mode != "paste" && mode != "open" {
        return None;
    }
    let format = if parts.len() == 2 { parts[1] } else { "plain" };
    if format != "plain" && format != "vt" && format != "html" {
        return None;
    }
    Some((mode.to_owned(), format.to_owned()))
}

/// `TryParseFiniteDouble`: an invariant finite double; rejects NaN and
/// ±Infinity. (NumberStyles.Float allows surrounding whitespace.)
pub fn try_parse_finite_double(value: &str) -> Option<f64> {
    let parsed: f64 = value.trim().parse().ok()?;
    if parsed.is_finite() {
        Some(parsed)
    } else {
        None
    }
}

/// `TryParseInt`: an invariant Int32 line count (positive down, negative up).
pub fn try_parse_int(value: &str) -> Option<i32> {
    value.trim().parse::<i32>().ok()
}

/// `TryParseRow`: a non-negative scrollback row number.
pub fn try_parse_row(value: &str) -> Option<u64> {
    value.trim().parse::<u64>().ok()
}

/// `FractionalScrollRows`: Ghostty scroll_page_fractional delta in rows —
/// truncates fraction * rows toward zero and clamps to ±1e9 so extreme
/// keybind values cannot overflow.
pub fn fractional_scroll_rows(fraction: f64, rows: i32) -> i64 {
    if !fraction.is_finite() || rows <= 0 {
        return 0;
    }
    let product = (fraction * rows as f64).trunc();
    if product.is_nan() {
        return 0;
    }
    const LIMIT: f64 = 1_000_000_000.0;
    product.clamp(-LIMIT, LIMIT) as i64
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn plain_escapes() {
        assert_eq!(try_decode("hello").unwrap(), b"hello".to_vec());
        assert_eq!(try_decode(r"a\nb").unwrap(), b"a\nb".to_vec());
        assert_eq!(try_decode(r"a\tb").unwrap(), b"a\tb".to_vec());
        assert_eq!(try_decode(r"a\\b").unwrap(), b"a\\b".to_vec());
        assert_eq!(try_decode(r"a\'b").unwrap(), b"a'b".to_vec());
        assert_eq!(try_decode(r#"a\"b"#).unwrap(), b"a\"b".to_vec());
        assert_eq!(try_decode("\u{00e9}").unwrap(), "é".as_bytes().to_vec());
        assert_eq!(try_decode("").unwrap(), Vec::<u8>::new());
    }

    #[test]
    fn hex_and_unicode_escapes() {
        assert_eq!(try_decode(r"\x41").unwrap(), b"A".to_vec());
        assert_eq!(try_decode(r"\x41\x42").unwrap(), b"AB".to_vec());
        assert_eq!(try_decode(r"\u{1F600}").unwrap(), "😀".as_bytes().to_vec());
        assert_eq!(try_decode(r"\u{7F}").unwrap(), vec![0x7F]);
        // Surrogates are rejected, like Zig's parser.
        assert!(try_decode(r"\u{D800}").is_none());
        assert!(try_decode(r"\u{DFFF}").is_none());
        assert!(try_decode(r"\u{110000}").is_none());
        // Malformed escapes fail the whole decode.
        assert!(try_decode(r"\x4").is_none());
        assert!(try_decode(r"\xGG").is_none());
        assert!(try_decode(r"\u{}").is_none());
        assert!(try_decode(r"\u{1234567}").is_none());
        assert!(try_decode(r"\u1234").is_none());
        assert!(try_decode("trailing\\").is_none());
        assert!(try_decode(r"\q").is_none());
    }

    #[test]
    fn pairs_split_at_the_first_comma() {
        let (first, second) = try_decode_pair(r"\x1B[A,\x1BOA").unwrap();
        assert_eq!(first, vec![0x1B, b'[', b'A']);
        assert_eq!(second, vec![0x1B, b'O', b'A']);
        // Only the first comma splits; later commas belong to the second half.
        let (first, second) = try_decode_pair(r"a,b,c").unwrap();
        assert_eq!(first, b"a".to_vec());
        assert_eq!(second, b"b,c".to_vec());
        assert!(try_decode_pair("no-comma").is_none());
        assert!(try_decode_pair("bad\\q,x").is_none());
    }

    #[test]
    fn selection_adjust_directions() {
        assert_eq!(try_parse_selection_adjust("left"), Some(0));
        assert_eq!(try_parse_selection_adjust("page_up"), Some(6));
        assert_eq!(try_parse_selection_adjust("end_of_line"), Some(9));
        // Ordinal and case-sensitive.
        assert_eq!(try_parse_selection_adjust("LEFT"), None);
        assert_eq!(try_parse_selection_adjust(""), None);
    }

    #[test]
    fn write_action_modes_and_formats() {
        assert_eq!(
            try_parse_write_action("copy"),
            Some(("copy".to_owned(), "plain".to_owned()))
        );
        assert_eq!(
            try_parse_write_action("paste,html"),
            Some(("paste".to_owned(), "html".to_owned()))
        );
        assert_eq!(try_parse_write_action("copy,rtf"), None);
        assert_eq!(try_parse_write_action("save"), None);
        assert_eq!(try_parse_write_action("copy,plain,vt"), None);
        assert_eq!(try_parse_write_action(""), None);
    }

    #[test]
    fn numeric_parsers_reject_non_finite() {
        assert_eq!(try_parse_finite_double("1.5"), Some(1.5));
        assert_eq!(try_parse_finite_double(" 2e3 "), Some(2000.0));
        assert_eq!(try_parse_finite_double("-0.25"), Some(-0.25));
        assert_eq!(try_parse_finite_double("inf"), None);
        assert_eq!(try_parse_finite_double("NaN"), None);
        assert_eq!(try_parse_finite_double("abc"), None);

        assert_eq!(try_parse_int("-42"), Some(-42));
        assert_eq!(try_parse_int(" 7 "), Some(7));
        assert_eq!(try_parse_int("x"), None);
        assert_eq!(try_parse_row("123"), Some(123));
        assert_eq!(try_parse_row("-1"), None);
    }

    #[test]
    fn fractional_scroll_rows_clamps() {
        assert_eq!(fractional_scroll_rows(0.5, 40), 20);
        assert_eq!(fractional_scroll_rows(-0.25, 40), -10);
        // Truncates toward zero.
        assert_eq!(fractional_scroll_rows(0.9, 7), 6);
        assert_eq!(fractional_scroll_rows(-0.9, 7), -6);
        assert_eq!(fractional_scroll_rows(1e18, 40), 1_000_000_000);
        assert_eq!(fractional_scroll_rows(-1e18, 40), -1_000_000_000);
        assert_eq!(fractional_scroll_rows(f64::NAN, 40), 0);
        assert_eq!(fractional_scroll_rows(f64::INFINITY, 40), 0);
        assert_eq!(fractional_scroll_rows(0.5, 0), 0);
    }
}
