//! macOS keybind key names (`Gui.Core/Keys/MacKeybindKeys.cs`).

pub const MOD_SHIFT: i32 = 1;
pub const MOD_CTRL: i32 = 2;
pub const MOD_ALT: i32 = 4;
pub const MOD_SUPER: i32 = 8;

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum TriggerKey {
    Physical(i32),
    Unicode(u32),
    CatchAll,
}

pub static TABLE: &[(&str, i32)] = &[
    ("backquote", 1),
    ("backslash", 2),
    ("bracket_left", 3),
    ("bracket_right", 4),
    ("comma", 5),
    ("digit_0", 6),
    ("digit_1", 7),
    ("digit_2", 8),
    ("digit_3", 9),
    ("digit_4", 10),
    ("digit_5", 11),
    ("digit_6", 12),
    ("digit_7", 13),
    ("digit_8", 14),
    ("digit_9", 15),
    ("equal", 16),
    ("intl_backslash", 17),
    ("intl_ro", 18),
    ("intl_yen", 19),
    ("key_a", 20),
    ("key_b", 21),
    ("key_c", 22),
    ("key_d", 23),
    ("key_e", 24),
    ("key_f", 25),
    ("key_g", 26),
    ("key_h", 27),
    ("key_i", 28),
    ("key_j", 29),
    ("key_k", 30),
    ("key_l", 31),
    ("key_m", 32),
    ("key_n", 33),
    ("key_o", 34),
    ("key_p", 35),
    ("key_q", 36),
    ("key_r", 37),
    ("key_s", 38),
    ("key_t", 39),
    ("key_u", 40),
    ("key_v", 41),
    ("key_w", 42),
    ("key_x", 43),
    ("key_y", 44),
    ("key_z", 45),
    ("minus", 46),
    ("period", 47),
    ("quote", 48),
    ("semicolon", 49),
    ("slash", 50),
    ("alt_left", 51),
    ("alt_right", 52),
    ("backspace", 53),
    ("caps_lock", 54),
    ("context_menu", 55),
    ("control_left", 56),
    ("control_right", 57),
    ("enter", 58),
    ("meta_left", 59),
    ("meta_right", 60),
    ("shift_left", 61),
    ("shift_right", 62),
    ("space", 63),
    ("tab", 64),
    ("convert", 65),
    ("kana_mode", 66),
    ("non_convert", 67),
    ("delete", 68),
    ("end", 69),
    ("help", 70),
    ("home", 71),
    ("insert", 72),
    ("page_down", 73),
    ("page_up", 74),
    ("arrow_down", 75),
    ("arrow_left", 76),
    ("arrow_right", 77),
    ("arrow_up", 78),
    ("num_lock", 79),
    ("numpad_0", 80),
    ("numpad_1", 81),
    ("numpad_2", 82),
    ("numpad_3", 83),
    ("numpad_4", 84),
    ("numpad_5", 85),
    ("numpad_6", 86),
    ("numpad_7", 87),
    ("numpad_8", 88),
    ("numpad_9", 89),
    ("numpad_add", 90),
    ("numpad_backspace", 91),
    ("numpad_clear", 92),
    ("numpad_clear_entry", 93),
    ("numpad_comma", 94),
    ("numpad_decimal", 95),
    ("numpad_divide", 96),
    ("numpad_enter", 97),
    ("numpad_equal", 98),
    ("numpad_memory_add", 99),
    ("numpad_memory_clear", 100),
    ("numpad_memory_recall", 101),
    ("numpad_memory_store", 102),
    ("numpad_memory_subtract", 103),
    ("numpad_multiply", 104),
    ("numpad_paren_left", 105),
    ("numpad_paren_right", 106),
    ("numpad_subtract", 107),
    ("numpad_separator", 108),
    ("numpad_up", 109),
    ("numpad_down", 110),
    ("numpad_right", 111),
    ("numpad_left", 112),
    ("numpad_begin", 113),
    ("numpad_home", 114),
    ("numpad_end", 115),
    ("numpad_insert", 116),
    ("numpad_delete", 117),
    ("numpad_page_up", 118),
    ("numpad_page_down", 119),
    ("escape", 120),
    ("f1", 121),
    ("f2", 122),
    ("f3", 123),
    ("f4", 124),
    ("f5", 125),
    ("f6", 126),
    ("f7", 127),
    ("f8", 128),
    ("f9", 129),
    ("f10", 130),
    ("f11", 131),
    ("f12", 132),
    ("f13", 133),
    ("f14", 134),
    ("f15", 135),
    ("f16", 136),
    ("f17", 137),
    ("f18", 138),
    ("f19", 139),
    ("f20", 140),
    ("f21", 141),
    ("f22", 142),
    ("f23", 143),
    ("f24", 144),
    ("f25", 145),
    ("fn", 146),
    ("fn_lock", 147),
    ("print_screen", 148),
    ("scroll_lock", 149),
    ("pause", 150),
    ("browser_back", 151),
    ("browser_favorites", 152),
    ("browser_forward", 153),
    ("browser_home", 154),
    ("browser_refresh", 155),
    ("browser_search", 156),
    ("browser_stop", 157),
    ("eject", 158),
    ("launch_app_1", 159),
    ("launch_app_2", 160),
    ("launch_mail", 161),
    ("media_play_pause", 162),
    ("media_select", 163),
    ("media_stop", 164),
    ("media_track_next", 165),
    ("media_track_previous", 166),
    ("power", 167),
    ("sleep", 168),
    ("audio_volume_down", 169),
    ("audio_volume_mute", 170),
    ("audio_volume_up", 171),
    ("wake_up", 172),
    ("copy", 173),
    ("cut", 174),
    ("paste", 175),
];

pub static ALIASES: &[(&str, i32)] = &[("return", 58), ("esc", 120)];

pub static LEGACY: &[(&str, TriggerKey)] = &[
    ("zero", TriggerKey::Unicode(48)),
    ("one", TriggerKey::Unicode(49)),
    ("two", TriggerKey::Unicode(50)),
    ("three", TriggerKey::Unicode(51)),
    ("four", TriggerKey::Unicode(52)),
    ("five", TriggerKey::Unicode(53)),
    ("six", TriggerKey::Unicode(54)),
    ("seven", TriggerKey::Unicode(55)),
    ("eight", TriggerKey::Unicode(56)),
    ("nine", TriggerKey::Unicode(57)),
    ("plus", TriggerKey::Unicode(43)),
    ("apostrophe", TriggerKey::Unicode(39)),
    ("grave_accent", TriggerKey::Physical(1)),
    ("left_bracket", TriggerKey::Physical(3)),
    ("right_bracket", TriggerKey::Physical(4)),
    ("up", TriggerKey::Physical(78)),
    ("down", TriggerKey::Physical(75)),
    ("left", TriggerKey::Physical(76)),
    ("right", TriggerKey::Physical(77)),
    ("kp_0", TriggerKey::Physical(80)),
    ("kp_1", TriggerKey::Physical(81)),
    ("kp_2", TriggerKey::Physical(82)),
    ("kp_3", TriggerKey::Physical(83)),
    ("kp_4", TriggerKey::Physical(84)),
    ("kp_5", TriggerKey::Physical(85)),
    ("kp_6", TriggerKey::Physical(86)),
    ("kp_7", TriggerKey::Physical(87)),
    ("kp_8", TriggerKey::Physical(88)),
    ("kp_9", TriggerKey::Physical(89)),
    ("kp_add", TriggerKey::Physical(90)),
    ("kp_subtract", TriggerKey::Physical(107)),
    ("kp_multiply", TriggerKey::Physical(104)),
    ("kp_divide", TriggerKey::Physical(96)),
    ("kp_decimal", TriggerKey::Physical(95)),
    ("kp_enter", TriggerKey::Physical(97)),
    ("kp_equal", TriggerKey::Physical(98)),
    ("kp_separator", TriggerKey::Physical(108)),
    ("kp_left", TriggerKey::Physical(112)),
    ("kp_right", TriggerKey::Physical(111)),
    ("kp_up", TriggerKey::Physical(109)),
    ("kp_down", TriggerKey::Physical(110)),
    ("kp_page_up", TriggerKey::Physical(118)),
    ("kp_page_down", TriggerKey::Physical(119)),
    ("kp_home", TriggerKey::Physical(114)),
    ("kp_end", TriggerKey::Physical(115)),
    ("kp_insert", TriggerKey::Physical(116)),
    ("kp_delete", TriggerKey::Physical(117)),
    ("kp_begin", TriggerKey::Physical(113)),
    ("left_shift", TriggerKey::Physical(61)),
    ("right_shift", TriggerKey::Physical(62)),
    ("left_control", TriggerKey::Physical(56)),
    ("right_control", TriggerKey::Physical(57)),
    ("left_alt", TriggerKey::Physical(51)),
    ("right_alt", TriggerKey::Physical(52)),
    ("left_super", TriggerKey::Physical(59)),
    ("right_super", TriggerKey::Physical(60)),
];

pub static PHYSICAL_LEGACY: &[(&str, i32)] = &[
    ("zero", 6),
    ("one", 7),
    ("two", 8),
    ("three", 9),
    ("four", 10),
    ("five", 11),
    ("six", 12),
    ("seven", 13),
    ("eight", 14),
    ("nine", 15),
    ("apostrophe", 48),
    ("grave_accent", 1),
    ("left_bracket", 3),
    ("right_bracket", 4),
    ("up", 78),
    ("down", 75),
    ("left", 76),
    ("right", 77),
    ("kp_0", 80),
    ("kp_1", 81),
    ("kp_2", 82),
    ("kp_3", 83),
    ("kp_4", 84),
    ("kp_5", 85),
    ("kp_6", 86),
    ("kp_7", 87),
    ("kp_8", 88),
    ("kp_9", 89),
    ("kp_add", 90),
    ("kp_subtract", 107),
    ("kp_multiply", 104),
    ("kp_divide", 96),
    ("kp_decimal", 95),
    ("kp_enter", 97),
    ("kp_equal", 98),
    ("kp_separator", 108),
    ("kp_left", 112),
    ("kp_right", 111),
    ("kp_up", 109),
    ("kp_down", 110),
    ("kp_page_up", 118),
    ("kp_page_down", 119),
    ("kp_home", 114),
    ("kp_end", 115),
    ("kp_insert", 116),
    ("kp_delete", 117),
    ("kp_begin", 113),
    ("left_shift", 61),
    ("right_shift", 62),
    ("left_control", 56),
    ("right_control", 57),
    ("left_alt", 51),
    ("right_alt", 52),
    ("left_super", 59),
    ("right_super", 60),
];

pub static US_LAYOUT_CHARACTERS: &[(i32, &str)] = &[
    (1, "`"),
    (2, "\\"),
    (3, "["),
    (4, "]"),
    (5, ","),
    (6, "0"),
    (7, "1"),
    (8, "2"),
    (9, "3"),
    (10, "4"),
    (11, "5"),
    (12, "6"),
    (13, "7"),
    (14, "8"),
    (15, "9"),
    (16, "="),
    (20, "a"),
    (21, "b"),
    (22, "c"),
    (23, "d"),
    (24, "e"),
    (25, "f"),
    (26, "g"),
    (27, "h"),
    (28, "i"),
    (29, "j"),
    (30, "k"),
    (31, "l"),
    (32, "m"),
    (33, "n"),
    (34, "o"),
    (35, "p"),
    (36, "q"),
    (37, "r"),
    (38, "s"),
    (39, "t"),
    (40, "u"),
    (41, "v"),
    (42, "w"),
    (43, "x"),
    (44, "y"),
    (45, "z"),
    (46, "-"),
    (47, "."),
    (48, "'"),
    (49, ";"),
    (50, "/"),
];

fn lookup_int(table: &[(&str, i32)], key: &str) -> Option<i32> {
    table
        .iter()
        .find(|(name, _)| *name == key)
        .map(|(_, value)| *value)
}

fn lookup_legacy(key: &str) -> Option<TriggerKey> {
    LEGACY
        .iter()
        .find(|(name, _)| *name == key)
        .map(|(_, value)| value.clone())
}

pub fn ghostty_name(key: i32) -> Option<&'static str> {
    TABLE
        .iter()
        .find(|(_, value)| *value == key)
        .map(|(name, _)| *name)
}

pub fn w3c_name(key: i32) -> Option<String> {
    let snake = ghostty_name(key)?;
    let mut out = String::with_capacity(snake.len());
    let mut upper_next = true;
    for ch in snake.chars() {
        if ch == '_' {
            upper_next = true;
            continue;
        }
        if upper_next {
            out.extend(ch.to_uppercase());
            upper_next = false;
        } else {
            out.push(ch);
        }
    }
    Some(out)
}

pub fn us_layout_character(key: i32) -> Option<&'static str> {
    US_LAYOUT_CHARACTERS
        .iter()
        .find(|(k, _)| *k == key)
        .map(|(_, ch)| *ch)
}

pub fn us_layout_codepoint(key: i32) -> u32 {
    us_layout_character(key)
        .and_then(|ch| ch.chars().next())
        .map(|ch| ch as u32)
        .unwrap_or(0)
}

pub fn is_writing_system_key(key: i32) -> bool {
    US_LAYOUT_CHARACTERS.iter().any(|(k, _)| *k == key)
}

fn single_scalar(text: &str) -> Option<u32> {
    let mut chars = text.chars();
    let first = chars.next()?;
    if chars.next().is_some() {
        return None;
    }
    Some(first as u32)
}

pub fn fold(codepoint: u32) -> u32 {
    if (65..=90).contains(&codepoint) {
        return codepoint + 32;
    }
    let Some(ch) = char::from_u32(codepoint) else {
        return codepoint;
    };
    let lower = ch.to_lowercase().collect::<String>();
    single_scalar(&lower).unwrap_or(codepoint)
}

fn from_w3c(code: &str) -> Option<i32> {
    if let Some(direct) = lookup_int(TABLE, &code.to_lowercase()) {
        return Some(direct);
    }
    let mut out = String::new();
    for (index, ch) in code.chars().enumerate() {
        let v = ch as u32;
        if (97..=122).contains(&v) {
            out.push(ch);
        } else if (65..=90).contains(&v) || (48..=57).contains(&v) {
            if index > 0 {
                out.push('_');
            }
            let lower = if (65..=90).contains(&v) { v + 32 } else { v };
            out.push(char::from_u32(lower)?);
        } else {
            return None;
        }
    }
    lookup_int(TABLE, &out)
}

fn character_to_physical_key(ch: &str) -> Option<i32> {
    let lower = ch.to_lowercase();
    US_LAYOUT_CHARACTERS
        .iter()
        .find(|(_, value)| value.to_lowercase() == lower)
        .map(|(key, _)| *key)
}

pub fn parse_key(part: &str) -> Option<TriggerKey> {
    if part.is_empty() {
        return Some(TriggerKey::Unicode(43));
    }
    if let Some(rest) = part.strip_prefix("physical:") {
        if let Some(key) = lookup_int(PHYSICAL_LEGACY, rest) {
            return Some(TriggerKey::Physical(key));
        }
        if let Some(key) = lookup_int(TABLE, rest).or_else(|| lookup_int(ALIASES, rest)) {
            return Some(TriggerKey::Physical(key));
        }
        if let Some(key) = from_w3c(rest) {
            return Some(TriggerKey::Physical(key));
        }
        if let Some(key) = character_to_physical_key(rest) {
            return Some(TriggerKey::Physical(key));
        }
        return None;
    }
    if let Some(key) = lookup_int(TABLE, part).or_else(|| lookup_int(ALIASES, part)) {
        return Some(TriggerKey::Physical(key));
    }
    if let Some(key) = from_w3c(part) {
        return Some(TriggerKey::Physical(key));
    }
    if let Some(key) = lookup_legacy(part) {
        return Some(key);
    }
    if part == "catch_all" {
        return Some(TriggerKey::CatchAll);
    }
    if let Some(scalar) = single_scalar(part) {
        return Some(TriggerKey::Unicode(fold(scalar)));
    }
    if let Some(key) = lookup_int(TABLE, &part.to_lowercase()) {
        return Some(TriggerKey::Physical(key));
    }
    None
}
