//! Row filtering and ordering for the command palette
//! (`Gui.Core/Interaction/PaletteSearch.cs`).

/// Case-insensitive containment in either the display label or the English label.
pub fn matches(display_label: &str, english_label: &str, query: &str) -> bool {
    query.is_empty()
        || contains_ignore_case(display_label, query)
        || contains_ignore_case(english_label, query)
}

fn contains_ignore_case(haystack: &str, needle: &str) -> bool {
    if haystack.is_ascii() && needle.is_ascii() {
        let h = haystack.as_bytes();
        let n = needle.as_bytes();
        return h.len() >= n.len() && h.windows(n.len()).any(|w| w.eq_ignore_ascii_case(n));
    }
    haystack.to_lowercase().contains(&needle.to_lowercase())
}

fn palette_unit(u: u16) -> u16 {
    if u == b':' as u16 {
        b'\t' as u16
    } else if (b'A' as u16..=b'Z' as u16).contains(&u) {
        u + (b'a' as u16 - b'A' as u16)
    } else {
        u
    }
}

/// Orders palette rows by label, case-insensitively, with ":" sorting before letters.
/// Compares UTF-16 code units (and then UTF-16 length) exactly like C#.
pub fn compare_labels(left: &str, right: &str) -> i32 {
    let l: Vec<u16> = left.encode_utf16().map(palette_unit).collect();
    let r: Vec<u16> = right.encode_utf16().map(palette_unit).collect();
    match l.cmp(&r) {
        std::cmp::Ordering::Less => -1,
        std::cmp::Ordering::Equal => 0,
        std::cmp::Ordering::Greater => 1,
    }
}

/// Every non-overlapping occurrence of `query` in `text` left to right, case-insensitive,
/// as `(start, length)` ranges in UTF-16 code units (C# string indices).
pub fn match_ranges(text: &str, query: &str) -> Vec<(u32, u32)> {
    if query.is_empty() || text.is_empty() {
        return Vec::new();
    }

    let q_bytes = query.as_bytes();
    if q_bytes.is_ascii() {
        // Scan UTF-16 code units so returned indices are C# string indices directly.
        // ASCII query bytes cannot match a UTF-16 surrogate code unit.
        let hay: Vec<u16> = text.encode_utf16().collect();
        let mut q_units = Vec::with_capacity(q_bytes.len());
        for &b in q_bytes {
            q_units.push(b as u16);
        }
        let q_len = q_units.len();
        let mut ranges = Vec::new();
        let mut pos = 0usize;
        while pos + q_len <= hay.len() {
            if hay[pos..pos + q_len]
                .iter()
                .zip(&q_units)
                .all(|(&a, &b)| ascii_lower_u16(a) == ascii_lower_u16(b))
            {
                ranges.push((pos as u32, q_len as u32));
                pos += q_len;
            } else {
                pos += 1;
            }
        }
        return ranges;
    }

    // Non-ASCII query: case-insensitive char-boundary search, mapped to UTF-16 offsets.
    let q_chars: Vec<char> = query.to_lowercase().chars().collect();
    if q_chars.is_empty() {
        return Vec::new();
    }
    let mut orig_u16_prefix: Vec<u32> = Vec::new();
    let mut units: Vec<(char, usize)> = Vec::new(); // (lowercased char, original char index)
    let mut u16_offset = 0u32;
    let mut char_idx = 0usize;
    let q_u16_len = query.encode_utf16().count() as u32;
    for ch in text.chars() {
        orig_u16_prefix.push(u16_offset);
        for lc in ch.to_lowercase() {
            units.push((lc, char_idx));
        }
        u16_offset += ch.len_utf16() as u32;
        char_idx += 1;
    }

    let mut ranges = Vec::new();
    let mut u_pos = 0usize;
    let q_len = q_chars.len();
    while u_pos + q_len <= units.len() {
        if units[u_pos..u_pos + q_len]
            .iter()
            .zip(&q_chars)
            .all(|(&(c, _), &q)| c == q)
        {
            let start_char = units[u_pos].1;
            let start = orig_u16_prefix[start_char];
            ranges.push((start, q_u16_len));
            u_pos += q_len;
        } else {
            u_pos += 1;
        }
    }
    ranges
}

fn ascii_lower_u16(u: u16) -> u16 {
    if (b'A' as u16..=b'Z' as u16).contains(&u) {
        u + 32
    } else {
        u
    }
}
