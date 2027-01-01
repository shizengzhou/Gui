//! OpenType feature tags in DirectWrite's `DWRITE_FONT_FEATURE` packing
//! (`Gui.Core/Text/FontFeatureTag.cs`).

/// The OpenType tag of a "font-feature" entry: a sign and an "=value" are stripped.
pub fn name(text: &str) -> String {
    let mut value = text.trim();
    if value.is_empty() {
        return String::new();
    }
    if value.starts_with('+') || value.starts_with('-') {
        value = value[1..].trim_start();
    }

    let eq = value.find('=');
    let sep = match eq {
        Some(i) => Some(i),
        None => value.find(':'),
    };
    if let Some(i) = sep {
        value = &value[..i];
    }
    value.trim().to_lowercase()
}

/// The OpenType tag and value a "font-feature" entry names, or `None` when invalid.
pub fn try_parse(text: &str) -> Option<(u32, u32)> {
    let mut parameter: u32 = 1;
    let mut value = text.trim();
    if value.is_empty() {
        return None;
    }

    if let Some(rest) = value.strip_prefix('+') {
        value = rest.trim_start();
    } else if let Some(rest) = value.strip_prefix('-') {
        value = rest.trim_start();
        parameter = 0;
    }

    let sep = match value.find('=') {
        Some(i) => Some(i),
        None => value.find(':'),
    };
    if let Some(i) = sep {
        if let Some(parsed) = parse_uint_net(value[i + 1..].trim()) {
            parameter = parsed;
        }
        value = value[..i].trim();
    }

    let name = value.to_lowercase();
    if !is_tag(&name) {
        return None;
    }
    Some((open_type_tag(&name), parameter))
}

/// Four printable ASCII characters (`0x20..=0x7E`).
pub fn is_tag(text: &str) -> bool {
    let bytes = text.as_bytes();
    bytes.len() == 4 && bytes.iter().all(|&b| (0x20..=0x7E).contains(&b))
}

/// The tag as DirectWrite stores it: `"calt"` is `0x746C6163`.
pub fn open_type_tag(tag: &str) -> u32 {
    let b = tag.as_bytes();
    if b.len() < 4 {
        return 0;
    }
    ((b[3] as u32) << 24) | ((b[2] as u32) << 16) | ((b[1] as u32) << 8) | (b[0] as u32)
}

/// .NET `uint.TryParse` with `NumberStyles.Integer` and InvariantCulture:
/// leading/trailing whitespace, optional `+` or `-` sign (`-` only succeeds for zero),
/// ASCII digits `0-9`, and overflow fails.
fn parse_uint_net(text: &str) -> Option<u32> {
    let s = text.trim();
    if s.is_empty() {
        return None;
    }
    let (negative, digits) = if let Some(rest) = s.strip_prefix('+') {
        (false, rest)
    } else if let Some(rest) = s.strip_prefix('-') {
        (true, rest)
    } else {
        (false, s)
    };
    if digits.is_empty() || !digits.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    let mut value: u32 = 0;
    for b in digits.bytes() {
        value = value.checked_mul(10)?.checked_add((b - b'0') as u32)?;
    }
    if negative && value != 0 {
        return None;
    }
    Some(value)
}
