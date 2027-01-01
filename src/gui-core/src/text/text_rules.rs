//! Pure text rules from `Gui.Core/Text`: `Surrogates`, `EmojiPresentation`,
//! `WideText`, `FontFamilyChoice`, `FontStyleNames` and `FontLocale`.

/// Mirrors `GhosttyNative.WIDE_NARROW`.
pub const WIDE_NARROW: i32 = 0;
/// Mirrors `GhosttyNative.WIDE_WIDE`.
pub const WIDE_WIDE: i32 = 1;
/// Mirrors `GhosttyNative.WIDE_SPACER_TAIL`.
pub const WIDE_SPACER_TAIL: i32 = 2;
/// Mirrors `GhosttyNative.WIDE_SPACER_HEAD`.
pub const WIDE_SPACER_HEAD: i32 = 3;

const EMOJI_SELECTOR: u16 = 0xFE0F;

#[inline]
fn is_high_surrogate(u: u16) -> bool {
    (0xD800..=0xDBFF).contains(&u)
}

#[inline]
fn is_low_surrogate(u: u16) -> bool {
    (0xDC00..=0xDFFF).contains(&u)
}

/// Completes a surrogate pair split across two calls and holds a trailing high
/// half back in `pending` (`0` means no pending half). Works on raw UTF-16 code
/// units so lone surrogates behave exactly as in C# `Surrogates.Join`.
pub fn join_surrogates_utf16(text: &[u16], pending: &mut u16) -> Vec<u16> {
    let mut out: Vec<u16> = Vec::with_capacity(text.len() + 1);
    if *pending != 0 {
        if !text.is_empty() && is_low_surrogate(text[0]) {
            out.push(*pending);
            out.extend_from_slice(text);
        } else {
            out.extend_from_slice(text);
        }
        *pending = 0;
    } else if !text.is_empty() && is_low_surrogate(text[0]) {
        out.extend_from_slice(&text[1..]);
    } else {
        out.extend_from_slice(text);
    }

    if let Some(&last) = out.last() {
        if is_high_surrogate(last) {
            *pending = last;
            out.pop();
        }
    }
    out
}

/// UTF-8 convenience wrapper around [`join_surrogates_utf16`] for scalar-value strings.
/// `pending` is a UTF-16 code unit (`0` for none), since a held high surrogate is not a
/// Rust `char`.
pub fn join_surrogates(text: &str, pending: &mut u16) -> String {
    let units: Vec<u16> = text.encode_utf16().collect();
    let joined = join_surrogates_utf16(&units, pending);
    String::from_utf16(&joined).unwrap_or_else(|_| String::from_utf16_lossy(&joined))
}

/// Whether the grapheme contains U+FE0F (the emoji variation selector).
pub fn asks_emoji_presentation(grapheme: &str) -> bool {
    grapheme.contains('\u{FE0F}')
}

/// UTF-16 form of [`asks_emoji_presentation`].
pub fn asks_emoji_presentation_utf16(grapheme: &[u16]) -> bool {
    grapheme.contains(&EMOJI_SELECTOR)
}

/// Decodes the first Unicode scalar value from UTF-16 code units the way .NET
/// `Rune.TryGetRuneAt(text, 0, out rune)` does.
fn first_rune(text: &[u16]) -> Option<u32> {
    let first = *text.first()?;
    if is_high_surrogate(first) {
        let second = *text.get(1)?;
        if !is_low_surrogate(second) {
            return None;
        }
        Some(0x10000 + (((first as u32 - 0xD800) << 10) | (second as u32 - 0xDC00)))
    } else if is_low_surrogate(first) {
        None
    } else {
        Some(first as u32)
    }
}

/// Whether the grapheme is rendered in two cells (`WideText.IsWide`).
pub fn is_wide_utf16(text: &[u16]) -> bool {
    if text.is_empty() || text[0] < 0x1100 {
        return false;
    }
    let Some(cp) = first_rune(text) else {
        return false;
    };
    matches!(
        cp,
        0x1100..=0x115F
            | 0x2E80..=0x303E
            | 0x3041..=0x33FF
            | 0x3400..=0x4DBF
            | 0x4E00..=0x9FFF
            | 0xA000..=0xA4CF
            | 0xA960..=0xA97F
            | 0xAC00..=0xD7A3
            | 0xF900..=0xFAFF
            | 0xFE10..=0xFE19
            | 0xFE30..=0xFE6F
            | 0xFF00..=0xFF60
            | 0xFFE0..=0xFFE6
            | 0x1F300..=0x1F64F
            | 0x1F900..=0x1F9FF
            | 0x20000..=0x3FFFD
    )
}

/// UTF-8 convenience wrapper around [`is_wide_utf16`].
pub fn is_wide(text: &str) -> bool {
    let units: Vec<u16> = text.encode_utf16().take(2).collect();
    is_wide_utf16(&units)
}

/// Inclusive cell span `(Start, End)` of one cell (`WideText.SpanOf`).
pub fn span_of(kind: i32, x: i32) -> (i32, i32) {
    if kind == WIDE_WIDE || kind == WIDE_SPACER_HEAD {
        (x, x.wrapping_add(1))
    } else if kind == WIDE_SPACER_TAIL && x > 0 {
        (x.wrapping_sub(1), x)
    } else {
        (x, x)
    }
}

/// One horizontal keyboard-selection step (`WideText.Step`).
pub fn step(kind: i32, x: i32, direction: i32) -> i32 {
    if direction == 0 {
        return x;
    }
    let (start, end) = span_of(kind, x);
    if direction > 0 {
        end.wrapping_add(1)
    } else {
        start.wrapping_sub(1)
    }
}

/// A picker entry (`FontFamilyChoice`): stored/resolved family name and localized display name.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FontFamilyChoice {
    pub name: String,
    pub display_name: String,
}

/// DirectWrite face resolved from a font style name (`FaceStyle`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct FaceStyle {
    pub disabled: bool,
    pub weight: u16,
    pub italic: bool,
}

/// .NET `ushort.TryParse` with `NumberStyles.Integer` and invariant culture.
/// Leading zeros do not overflow; value must land in `0..=65535` (`-0` is 0).
fn try_parse_ushort(text: &str) -> Option<u16> {
    if text.is_empty() {
        return None;
    }
    let (negative, digits) = if let Some(rest) = text.strip_prefix('+') {
        (false, rest)
    } else if let Some(rest) = text.strip_prefix('-') {
        (true, rest)
    } else {
        (false, text)
    };
    if digits.is_empty() || !digits.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    let mut value: u64 = 0;
    for b in digits.bytes() {
        value = value
            .saturating_mul(10)
            .saturating_add((b - b'0') as u64)
            .min(1_000_000);
    }
    if value > 65535 {
        return None;
    }
    if negative && value != 0 {
        return None;
    }
    Some(value as u16)
}

/// Maps a Ghostty `"font-style"` name onto weight and italic (`FontStyleNames.Parse`).
pub fn parse_font_style(value: Option<&str>, bold: bool, italic: bool) -> FaceStyle {
    let default_weight: u16 = if bold { 700 } else { 400 };
    let Some(value) = value else {
        return FaceStyle {
            disabled: false,
            weight: default_weight,
            italic,
        };
    };
    if value.trim().is_empty() {
        return FaceStyle {
            disabled: false,
            weight: default_weight,
            italic,
        };
    }

    let text = value.trim().to_lowercase();
    if text == "false" {
        return FaceStyle {
            disabled: true,
            weight: 400,
            italic: false,
        };
    }

    if let Some(numeric) = try_parse_ushort(&text) {
        if (1..=999).contains(&numeric) {
            return FaceStyle {
                disabled: false,
                weight: numeric,
                italic,
            };
        }
    }

    let mut weight: Option<u16> = None;
    let mut slant: Option<bool> = None;
    for token in text
        .split([' ', '-', '_'])
        .filter(|token| !token.is_empty())
    {
        match token {
            "thin" | "hairline" => weight = Some(100),
            "extralight" | "ultralight" => weight = Some(200),
            "light" => weight = Some(300),
            "semilight" | "demilight" => weight = Some(350),
            "regular" | "normal" | "book" => weight = Some(400),
            "medium" => weight = Some(500),
            "semibold" | "demibold" => weight = Some(600),
            "bold" => weight = Some(700),
            "extrabold" | "ultrabold" => weight = Some(800),
            "black" | "heavy" => weight = Some(900),
            "extrablack" | "ultrablack" => weight = Some(950),
            "italic" | "oblique" => slant = Some(true),
            _ => {}
        }
    }

    FaceStyle {
        disabled: false,
        weight: weight.unwrap_or(default_weight),
        italic: slant.unwrap_or(italic),
    }
}

/// Whether the language's primary subtag (before the first `'-'`) is zh, ja or ko.
fn is_cjk_language(language: &str) -> bool {
    if language.is_empty() {
        return false;
    }
    let primary = match language.find('-') {
        Some(dash) => &language[..dash],
        None => language,
    };
    primary.eq_ignore_ascii_case("zh")
        || primary.eq_ignore_ascii_case("ja")
        || primary.eq_ignore_ascii_case("ko")
}

/// The first CJK language in `languages`, else `otherwise`
/// (`FontLocale.ForGlyphFallback`).
pub fn font_locale_for_fallback<'a, I>(
    languages: I,
    otherwise: &'a str,
) -> std::borrow::Cow<'a, str>
where
    I: IntoIterator<Item = &'a str>,
{
    for language in languages {
        if is_cjk_language(language) {
            return std::borrow::Cow::Borrowed(language);
        }
    }
    std::borrow::Cow::Borrowed(otherwise)
}
