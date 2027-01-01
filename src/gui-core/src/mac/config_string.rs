//! Ghostty Zig string-literal escapes (`Gui.Core/Config/ConfigString.cs`).
//! Shared by keybind "text:" actions, "input", link rules and "selection-word-chars".

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ConfigStringError {
    InvalidEscape = 1,
    InvalidUnicode = 2,
    InvalidUtf8 = 3,
}

fn try_hex(value: u8) -> Option<u8> {
    match value {
        b'0'..=b'9' => Some(value - b'0'),
        b'A'..=b'F' => Some(value - b'A' + 10),
        b'a'..=b'f' => Some(value - b'a' + 10),
        _ => None,
    }
}

fn is_scalar(codepoint: u32) -> bool {
    codepoint <= 0x10FFFF && !(0xD800..=0xDFFF).contains(&codepoint)
}

fn parse_unicode_escape(input: &[u8], index: &mut usize) -> Result<u32, ConfigStringError> {
    if *index >= input.len() || input[*index] != b'{' {
        return Err(ConfigStringError::InvalidEscape);
    }
    *index += 1;
    let start = *index;
    while *index < input.len() && input[*index] != b'}' {
        *index += 1;
    }
    if *index >= input.len() || *index == start {
        return Err(ConfigStringError::InvalidEscape);
    }
    let digits = *index - start;
    if digits > 6 {
        return Err(ConfigStringError::InvalidUnicode);
    }
    let mut codepoint: u32 = 0;
    for &byte in &input[start..*index] {
        let Some(digit) = try_hex(byte) else {
            return Err(ConfigStringError::InvalidEscape);
        };
        codepoint = (codepoint << 4) | u32::from(digit);
    }
    *index += 1; // consume '}'
    if !is_scalar(codepoint) {
        return Err(ConfigStringError::InvalidUnicode);
    }
    Ok(codepoint)
}

pub fn try_parse_bytes(raw: &str) -> Result<Vec<u8>, ConfigStringError> {
    let input = raw.as_bytes();
    let mut output = Vec::with_capacity(input.len());
    let mut index = 0usize;
    while index < input.len() {
        let value = input[index];
        if value != b'\\' {
            output.push(value);
            index += 1;
            continue;
        }
        index += 1;
        if index >= input.len() {
            return Err(ConfigStringError::InvalidEscape);
        }
        let escape = input[index];
        index += 1;
        match escape {
            b'n' => output.push(0x0A),
            b'r' => output.push(0x0D),
            b't' => output.push(0x09),
            b'\\' => output.push(0x5C),
            b'\'' => output.push(0x27),
            b'"' => output.push(0x22),
            b'x' => {
                if index + 1 >= input.len() {
                    return Err(ConfigStringError::InvalidEscape);
                }
                let high = try_hex(input[index]).ok_or(ConfigStringError::InvalidEscape)?;
                let low = try_hex(input[index + 1]).ok_or(ConfigStringError::InvalidEscape)?;
                output.push((high << 4) | low);
                index += 2;
            }
            b'u' => {
                let codepoint = parse_unicode_escape(input, &mut index)?;
                let ch = char::from_u32(codepoint).ok_or(ConfigStringError::InvalidUnicode)?;
                let mut buf = [0u8; 4];
                output.extend_from_slice(ch.encode_utf8(&mut buf).as_bytes());
            }
            _ => return Err(ConfigStringError::InvalidEscape),
        }
    }
    Ok(output)
}

pub fn try_parse_string(raw: &str) -> Result<String, ConfigStringError> {
    let bytes = try_parse_bytes(raw)?;
    String::from_utf8(bytes).map_err(|_| ConfigStringError::InvalidUtf8)
}

pub fn try_parse_codepoints(raw: &str) -> Result<Vec<u32>, ConfigStringError> {
    let input = raw.as_bytes();
    let mut result = Vec::new();
    let mut index = 0usize;
    while index < input.len() {
        let value = input[index];
        if value == b'\\' {
            index += 1;
            if index >= input.len() {
                return Err(ConfigStringError::InvalidEscape);
            }
            let escape = input[index];
            index += 1;
            match escape {
                b'n' => result.push(0x0A),
                b'r' => result.push(0x0D),
                b't' => result.push(0x09),
                b'\\' => result.push(0x5C),
                b'\'' => result.push(0x27),
                b'"' => result.push(0x22),
                b'x' => {
                    if index + 1 >= input.len() {
                        return Err(ConfigStringError::InvalidEscape);
                    }
                    let high = try_hex(input[index]).ok_or(ConfigStringError::InvalidEscape)?;
                    let low = try_hex(input[index + 1]).ok_or(ConfigStringError::InvalidEscape)?;
                    result.push(u32::from((high << 4) | low));
                    index += 2;
                }
                b'u' => {
                    let codepoint = parse_unicode_escape(input, &mut index)?;
                    result.push(codepoint);
                }
                _ => return Err(ConfigStringError::InvalidEscape),
            }
            continue;
        }

        let length = if value < 0x80 {
            1
        } else if (value & 0xE0) == 0xC0 {
            2
        } else if (value & 0xF0) == 0xE0 {
            3
        } else if (value & 0xF8) == 0xF0 {
            4
        } else {
            return Err(ConfigStringError::InvalidUnicode);
        };
        if index + length > input.len() {
            return Err(ConfigStringError::InvalidUnicode);
        }
        let slice = &input[index..index + length];
        let text = std::str::from_utf8(slice).map_err(|_| ConfigStringError::InvalidUnicode)?;
        let mut chars = text.chars();
        let Some(ch) = chars.next() else {
            return Err(ConfigStringError::InvalidUnicode);
        };
        if chars.next().is_some() {
            return Err(ConfigStringError::InvalidUnicode);
        }
        result.push(ch as u32);
        index += length;
    }
    Ok(result)
}
