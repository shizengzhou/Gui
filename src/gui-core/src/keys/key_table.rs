//! `TerminalKey` physical key codes and `KeyMap.cs` helpers.
//!
//! `TerminalKey` values are libghostty-vt's layout-independent physical key codes
//! (`GHOSTTY_KEY_*`, W3C UI Events `code` order). Stored as plain `i32` constants so
//! this module compiles with `--no-default-features`; tests verify every value
//! against `vt::bindings` when the `vt` feature is enabled.

pub const MODS_SHIFT: i32 = 1 << 0;
pub const MODS_CTRL: i32 = 1 << 1;
pub const MODS_ALT: i32 = 1 << 2;
pub const MODS_SUPER: i32 = 1 << 3;

pub const UNIDENTIFIED: i32 = 0;
pub const BACKQUOTE: i32 = 1;
pub const BACKSLASH: i32 = 2;
pub const BRACKET_LEFT: i32 = 3;
pub const BRACKET_RIGHT: i32 = 4;
pub const COMMA: i32 = 5;
pub const DIGIT_0: i32 = 6;
pub const DIGIT_1: i32 = 7;
pub const DIGIT_2: i32 = 8;
pub const DIGIT_3: i32 = 9;
pub const DIGIT_4: i32 = 10;
pub const DIGIT_5: i32 = 11;
pub const DIGIT_6: i32 = 12;
pub const DIGIT_7: i32 = 13;
pub const DIGIT_8: i32 = 14;
pub const DIGIT_9: i32 = 15;
pub const EQUAL: i32 = 16;
pub const A: i32 = 20;
pub const B: i32 = 21;
pub const C: i32 = 22;
pub const D: i32 = 23;
pub const E: i32 = 24;
pub const F: i32 = 25;
pub const G: i32 = 26;
pub const H: i32 = 27;
pub const I: i32 = 28;
pub const J: i32 = 29;
pub const K: i32 = 30;
pub const L: i32 = 31;
pub const M: i32 = 32;
pub const N: i32 = 33;
pub const O: i32 = 34;
pub const P: i32 = 35;
pub const Q: i32 = 36;
pub const R: i32 = 37;
pub const S: i32 = 38;
pub const T: i32 = 39;
pub const U: i32 = 40;
pub const V: i32 = 41;
pub const W: i32 = 42;
pub const X: i32 = 43;
pub const Y: i32 = 44;
pub const Z: i32 = 45;
pub const MINUS: i32 = 46;
pub const PERIOD: i32 = 47;
pub const QUOTE: i32 = 48;
pub const SEMICOLON: i32 = 49;
pub const SLASH: i32 = 50;
pub const ALT_LEFT: i32 = 51;
pub const BACKSPACE: i32 = 53;
pub const CAPS_LOCK: i32 = 54;
pub const CONTROL_LEFT: i32 = 56;
pub const ENTER: i32 = 58;
pub const META_LEFT: i32 = 59;
pub const META_RIGHT: i32 = 60;
pub const SHIFT_LEFT: i32 = 61;
pub const SPACE: i32 = 63;
pub const TAB: i32 = 64;
pub const DELETE: i32 = 68;
pub const END: i32 = 69;
pub const HOME: i32 = 71;
pub const INSERT: i32 = 72;
pub const PAGE_DOWN: i32 = 73;
pub const PAGE_UP: i32 = 74;
pub const ARROW_DOWN: i32 = 75;
pub const ARROW_LEFT: i32 = 76;
pub const ARROW_RIGHT: i32 = 77;
pub const ARROW_UP: i32 = 78;
pub const NUM_LOCK: i32 = 79;
pub const NUMPAD_0: i32 = 80;
pub const NUMPAD_1: i32 = 81;
pub const NUMPAD_2: i32 = 82;
pub const NUMPAD_3: i32 = 83;
pub const NUMPAD_4: i32 = 84;
pub const NUMPAD_5: i32 = 85;
pub const NUMPAD_6: i32 = 86;
pub const NUMPAD_7: i32 = 87;
pub const NUMPAD_8: i32 = 88;
pub const NUMPAD_9: i32 = 89;
pub const NUMPAD_ADD: i32 = 90;
pub const NUMPAD_DECIMAL: i32 = 95;
pub const NUMPAD_DIVIDE: i32 = 96;
pub const NUMPAD_MULTIPLY: i32 = 104;
pub const NUMPAD_SUBTRACT: i32 = 107;
pub const NUMPAD_SEPARATOR: i32 = 108;
pub const ESCAPE: i32 = 120;
pub const F1: i32 = 121;
pub const F2: i32 = 122;
pub const F3: i32 = 123;
pub const F4: i32 = 124;
pub const F5: i32 = 125;
pub const F6: i32 = 126;
pub const F7: i32 = 127;
pub const F8: i32 = 128;
pub const F9: i32 = 129;
pub const F10: i32 = 130;
pub const F11: i32 = 131;
pub const F12: i32 = 132;
pub const F13: i32 = 133;
pub const F14: i32 = 134;
pub const F15: i32 = 135;
pub const F16: i32 = 136;
pub const F17: i32 = 137;
pub const F18: i32 = 138;
pub const F19: i32 = 139;
pub const F20: i32 = 140;
pub const F21: i32 = 141;
pub const F22: i32 = 142;
pub const F23: i32 = 143;
pub const F24: i32 = 144;
pub const PRINT_SCREEN: i32 = 148;
pub const SCROLL_LOCK: i32 = 149;
pub const PAUSE: i32 = 150;

/// All `TerminalKey` values declared in `TerminalKey.cs`, paired with their suffix.
pub const ALL_DECLARED_KEYS: &[(&str, i32)] = &[
    ("UNIDENTIFIED", UNIDENTIFIED),
    ("BACKQUOTE", BACKQUOTE),
    ("BACKSLASH", BACKSLASH),
    ("BRACKET_LEFT", BRACKET_LEFT),
    ("BRACKET_RIGHT", BRACKET_RIGHT),
    ("COMMA", COMMA),
    ("DIGIT_0", DIGIT_0),
    ("DIGIT_1", DIGIT_1),
    ("DIGIT_2", DIGIT_2),
    ("DIGIT_3", DIGIT_3),
    ("DIGIT_4", DIGIT_4),
    ("DIGIT_5", DIGIT_5),
    ("DIGIT_6", DIGIT_6),
    ("DIGIT_7", DIGIT_7),
    ("DIGIT_8", DIGIT_8),
    ("DIGIT_9", DIGIT_9),
    ("EQUAL", EQUAL),
    ("A", A),
    ("B", B),
    ("C", C),
    ("D", D),
    ("E", E),
    ("F", F),
    ("G", G),
    ("H", H),
    ("I", I),
    ("J", J),
    ("K", K),
    ("L", L),
    ("M", M),
    ("N", N),
    ("O", O),
    ("P", P),
    ("Q", Q),
    ("R", R),
    ("S", S),
    ("T", T),
    ("U", U),
    ("V", V),
    ("W", W),
    ("X", X),
    ("Y", Y),
    ("Z", Z),
    ("MINUS", MINUS),
    ("PERIOD", PERIOD),
    ("QUOTE", QUOTE),
    ("SEMICOLON", SEMICOLON),
    ("SLASH", SLASH),
    ("ALT_LEFT", ALT_LEFT),
    ("BACKSPACE", BACKSPACE),
    ("CAPS_LOCK", CAPS_LOCK),
    ("CONTROL_LEFT", CONTROL_LEFT),
    ("ENTER", ENTER),
    ("META_LEFT", META_LEFT),
    ("META_RIGHT", META_RIGHT),
    ("SHIFT_LEFT", SHIFT_LEFT),
    ("SPACE", SPACE),
    ("TAB", TAB),
    ("DELETE", DELETE),
    ("END", END),
    ("HOME", HOME),
    ("INSERT", INSERT),
    ("PAGE_DOWN", PAGE_DOWN),
    ("PAGE_UP", PAGE_UP),
    ("ARROW_DOWN", ARROW_DOWN),
    ("ARROW_LEFT", ARROW_LEFT),
    ("ARROW_RIGHT", ARROW_RIGHT),
    ("ARROW_UP", ARROW_UP),
    ("NUM_LOCK", NUM_LOCK),
    ("NUMPAD_0", NUMPAD_0),
    ("NUMPAD_1", NUMPAD_1),
    ("NUMPAD_2", NUMPAD_2),
    ("NUMPAD_3", NUMPAD_3),
    ("NUMPAD_4", NUMPAD_4),
    ("NUMPAD_5", NUMPAD_5),
    ("NUMPAD_6", NUMPAD_6),
    ("NUMPAD_7", NUMPAD_7),
    ("NUMPAD_8", NUMPAD_8),
    ("NUMPAD_9", NUMPAD_9),
    ("NUMPAD_ADD", NUMPAD_ADD),
    ("NUMPAD_DECIMAL", NUMPAD_DECIMAL),
    ("NUMPAD_DIVIDE", NUMPAD_DIVIDE),
    ("NUMPAD_MULTIPLY", NUMPAD_MULTIPLY),
    ("NUMPAD_SUBTRACT", NUMPAD_SUBTRACT),
    ("NUMPAD_SEPARATOR", NUMPAD_SEPARATOR),
    ("ESCAPE", ESCAPE),
    ("F1", F1),
    ("F2", F2),
    ("F3", F3),
    ("F4", F4),
    ("F5", F5),
    ("F6", F6),
    ("F7", F7),
    ("F8", F8),
    ("F9", F9),
    ("F10", F10),
    ("F11", F11),
    ("F12", F12),
    ("F13", F13),
    ("F14", F14),
    ("F15", F15),
    ("F16", F16),
    ("F17", F17),
    ("F18", F18),
    ("F19", F19),
    ("F20", F20),
    ("F21", F21),
    ("F22", F22),
    ("F23", F23),
    ("F24", F24),
    ("PRINT_SCREEN", PRINT_SCREEN),
    ("SCROLL_LOCK", SCROLL_LOCK),
    ("PAUSE", PAUSE),
];

/// `KeyMap.FromTerminalKey`: the enum value is the ghostty physical key code.
pub fn from_terminal_key(key: i32) -> i32 {
    key
}

/// `KeyMap.IsTextKey`: printable keys typed by the IME sink rather than the encoder.
pub fn is_text_key(key: i32) -> bool {
    if (A..=Z).contains(&key) || (DIGIT_0..=(DIGIT_0 + 9)).contains(&key) {
        return true;
    }
    if (NUMPAD_0..=(NUMPAD_0 + 9)).contains(&key) {
        return true;
    }
    matches!(
        key,
        SPACE
            | MINUS
            | PERIOD
            | QUOTE
            | SEMICOLON
            | SLASH
            | EQUAL
            | COMMA
            | BACKQUOTE
            | BACKSLASH
            | BRACKET_LEFT
            | BRACKET_RIGHT
    )
}

/// `KeyMap.IsModifierKey`: physical keys that are modifiers themselves.
pub fn is_modifier_key(key: i32) -> bool {
    matches!(
        key,
        SHIFT_LEFT | CONTROL_LEFT | ALT_LEFT | META_LEFT | META_RIGHT
    )
}

/// `Keybinds.KeyName`: the config spelling of a `TerminalKey`, if understood.
pub fn key_name(key: i32) -> Option<String> {
    if (A..=Z).contains(&key) {
        return Some(((b'a' + (key - A) as u8) as char).to_string());
    }
    if (DIGIT_0..=DIGIT_9).contains(&key) {
        return Some(((b'0' + (key - DIGIT_0) as u8) as char).to_string());
    }
    if (NUMPAD_0..=NUMPAD_9).contains(&key) {
        return Some(format!("kp_{}", key - NUMPAD_0));
    }
    if (F1..=F24).contains(&key) {
        return Some(format!("f{}", key - F1 + 1));
    }
    let name = match key {
        ARROW_LEFT => "left",
        ARROW_RIGHT => "right",
        ARROW_UP => "up",
        ARROW_DOWN => "down",
        HOME => "home",
        END => "end",
        PAGE_UP => "page_up",
        PAGE_DOWN => "page_down",
        INSERT => "insert",
        DELETE => "delete",
        BACKSPACE => "backspace",
        ENTER => "enter",
        TAB => "tab",
        ESCAPE => "escape",
        SPACE => "space",
        NUMPAD_ADD | EQUAL => "plus",
        NUMPAD_SUBTRACT | MINUS => "minus",
        NUMPAD_DECIMAL | PERIOD => "period",
        NUMPAD_DIVIDE | SLASH => "slash",
        COMMA => "comma",
        QUOTE => "apostrophe",
        BACKQUOTE => "backquote",
        BRACKET_LEFT => "bracket_left",
        BRACKET_RIGHT => "bracket_right",
        BACKSLASH => "backslash",
        SEMICOLON => "semicolon",
        _ => return None,
    };
    Some(name.to_owned())
}
