//! Rewrites OSC 4/10/11/12 color query replies emitted by libghostty-vt
//! (`Gui.Core/Terminal/ColorReport.cs`).

pub const SIXTEEN_BIT: &str = "16-bit";
pub const EIGHT_BIT: &str = "8-bit";
pub const NONE: &str = "none";

/// The value this app and Ghostty share; anything unknown falls back to 16-bit.
pub fn normalize(value: &str) -> String {
    match value.trim().to_lowercase().as_str() {
        NONE => NONE.to_string(),
        EIGHT_BIT => EIGHT_BIT.to_string(),
        _ => SIXTEEN_BIT.to_string(),
    }
}

/// Returns the bytes to hand to the pty, or `None` when the whole payload is suppressed.
/// The input bytes come back unchanged when no reply needed rewriting.
pub fn apply(data: &[u8], format: &str) -> Option<Vec<u8>> {
    let suppress = format == NONE;
    let downscale = format == EIGHT_BIT;
    if !suppress && !downscale {
        return Some(data.to_vec());
    }

    let mut output: Option<Vec<u8>> = None;
    let mut copied: usize = 0;
    let mut index: usize = 0;

    while index + 1 < data.len() {
        if data[index] != 0x1B || data[index + 1] != 0x5D {
            index += 1;
            continue;
        }

        // OSC <command> ; <payload> (BEL | ESC \)
        let command_start = index + 2;
        let semicolon = data
            .get(command_start..)
            .and_then(|slice| slice.iter().position(|&b| b == b';'))
            .map(|rel| command_start + rel);
        let Some(semicolon) = semicolon else {
            break;
        };

        if !is_color_command(data, command_start, semicolon) || !is_color_reply(data, semicolon) {
            index = semicolon + 1;
            continue;
        }

        let Some((end, end_length)) = find_terminator(data, semicolon + 1) else {
            break;
        };

        let out = output.get_or_insert_with(|| Vec::with_capacity(data.len()));
        out.extend_from_slice(&data[copied..index]);
        if !suppress {
            out.extend_from_slice(&data[index..index + 2]);
            out.extend_from_slice(&data[command_start..semicolon + 1]);
            append_downscaled(out, &data[semicolon + 1..end]);
            out.extend_from_slice(&data[end..end + end_length]);
        }

        copied = end + end_length;
        index = copied;
    }

    let Some(mut out) = output else {
        return Some(data.to_vec());
    };
    out.extend_from_slice(&data[copied..]);
    if out.is_empty() {
        None
    } else {
        Some(out)
    }
}

fn is_color_command(data: &[u8], start: usize, end: usize) -> bool {
    let len = end - start;
    if len != 1 && len != 2 {
        return false;
    }
    let mut value: u32 = 0;
    for &b in &data[start..end] {
        if !b.is_ascii_digit() {
            return false;
        }
        value = value * 10 + (b - b'0') as u32;
    }
    matches!(value, 4 | 10 | 11 | 12)
}

/// A reply carries "rgb:"; the setters and other OSC 4 traffic do not.
fn is_color_reply(data: &[u8], semicolon: usize) -> bool {
    let mut i = semicolon + 1;
    while i + 3 < data.len() {
        if data[i] == 0x07 || (data[i] == 0x1B && data[i + 1] == 0x5C) {
            return false;
        }
        if matches!(data[i], b'r' | b'R')
            && matches!(data[i + 1], b'g' | b'G')
            && matches!(data[i + 2], b'b' | b'B')
            && data[i + 3] == b':'
        {
            return true;
        }
        i += 1;
    }
    false
}

/// Position and byte length of BEL or ST, or `None` when the sequence runs past the buffer.
fn find_terminator(data: &[u8], start: usize) -> Option<(usize, usize)> {
    let mut i = start;
    while i < data.len() {
        if data[i] == 0x07 {
            return Some((i, 1));
        }
        if data[i] == 0x1B && i + 1 < data.len() && data[i + 1] == 0x5C {
            return Some((i, 2));
        }
        i += 1;
    }
    None
}

/// Copies a payload, shrinking each `rgb:hhhh/hhhh/hhhh` group to `rgb:hh/hh/hh`. Groups
/// that are not four hex digits each are copied untouched.
fn append_downscaled(output: &mut Vec<u8>, payload: &[u8]) {
    let mut index = 0usize;
    while index < payload.len() {
        if !starts_with_rgb(payload, index) {
            output.push(payload[index]);
            index += 1;
            continue;
        }

        output.extend_from_slice(b"rgb:");
        index += 4;

        let mut component = 0;
        while component < 3 && index < payload.len() {
            let start = index;
            while index < payload.len() && payload[index] != b'/' {
                index += 1;
            }
            let digits = &payload[start..index];
            if digits.len() == 4 && digits.iter().all(|&b| is_hex(b)) {
                output.extend_from_slice(&digits[..2]);
            } else {
                output.extend_from_slice(digits);
            }
            if index < payload.len() && payload[index] == b'/' {
                output.push(payload[index]);
                index += 1;
            }
            component += 1;
        }
    }
}

fn starts_with_rgb(payload: &[u8], index: usize) -> bool {
    index + 3 < payload.len()
        && matches!(payload[index], b'r' | b'R')
        && matches!(payload[index + 1], b'g' | b'G')
        && matches!(payload[index + 2], b'b' | b'B')
        && payload[index + 3] == b':'
}

fn is_hex(value: u8) -> bool {
    value.is_ascii_hexdigit()
}
