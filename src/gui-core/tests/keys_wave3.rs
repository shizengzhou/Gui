//! Wave-3 Keys pure Rust tests (run under both default `vt` and `--no-default-features`).

use gui_core::actions::action_catalog as cat;
use gui_core::input::keys::key_table as kt;
use gui_core::input::keys::keybind_edit as edit;
use gui_core::input::keys::keybinds::{KeybindMatch as KM, KeybindStep as KS, Keybinds, PrefixFlags};

fn kb(lines: &[&str]) -> Keybinds {
    Keybinds::from_lines(&lines.iter().map(|s| s.to_string()).collect::<Vec<_>>())
}

// Oracle: Unicode 15.1 UnicodeData.txt field 14 (simple lowercase mapping). The 75
// codepoints below gained lowercase mappings only in Unicode 16.0 and stay identity in 15.1.
#[test]
fn codepoint_fold_pins_unicode_151_simple_lowercase() {
    use gui_core::input::keys::keybinds::{fold_codepoint, to_lower_invariant};

    let post_unicode15: [u32; 75] = [
        0x1C89, 0xA7CB, 0xA7CC, 0xA7CE, 0xA7D2, 0xA7D4, 0xA7DA, 0xA7DC, 0xA7DD, 0xA7E2, 0xAB6C,
        0xAB6D, 0x10D50, 0x10D51, 0x10D52, 0x10D53, 0x10D54, 0x10D55, 0x10D56, 0x10D57, 0x10D58,
        0x10D59, 0x10D5A, 0x10D5B, 0x10D5C, 0x10D5D, 0x10D5E, 0x10D5F, 0x10D60, 0x10D61, 0x10D62,
        0x10D63, 0x10D64, 0x10D65, 0x16EA0, 0x16EA1, 0x16EA2, 0x16EA3, 0x16EA4, 0x16EA5, 0x16EA6,
        0x16EA7, 0x16EA8, 0x16EA9, 0x16EAA, 0x16EAB, 0x16EAC, 0x16EAD, 0x16EAE, 0x16EAF, 0x16EB0,
        0x16EB1, 0x16EB2, 0x16EB3, 0x16EB4, 0x16EB5, 0x16EB6, 0x16EB7, 0x16EB8, 0x1DF40, 0x1DF48,
        0x1DF4A, 0x1DF4D, 0x1DF51, 0x1DF68, 0x1DF6A, 0x1DF6C, 0x1DF6E, 0x1DF72, 0x1DF74, 0x1DF76,
        0x1DF78, 0x1DF7A, 0x1DF7C, 0x1DF7E,
    ];
    for cp in post_unicode15 {
        assert_eq!(fold_codepoint(cp), cp, "fold_codepoint U+{cp:04X}");
        assert_eq!(
            Keybinds::format(0, kt::UNIDENTIFIED, cp).as_deref(),
            Some(format!("u+{cp:04x}").as_str()),
            "format U+{cp:04X}"
        );
    }

    assert_eq!(fold_codepoint(0xC4), 0xE4);
    assert_eq!(fold_codepoint(0x1E9E), 0xDF);
    assert_eq!(fold_codepoint(0x03A0), 0x3C0);
    assert_eq!(fold_codepoint(0x130), 0x130);
    assert_eq!(to_lower_invariant("Ä\u{1c89}"), "ä\u{1c89}");
    assert_eq!(fold_codepoint(0), 0);
    assert_eq!(fold_codepoint(0xD800), 0);
    assert_eq!(fold_codepoint(0x110000), 0);
}

#[test]
fn keymap_text_and_modifier_classification() {
    assert!(kt::is_text_key(kt::A) && kt::is_text_key(kt::Z));
    assert!(kt::is_text_key(kt::DIGIT_0) && kt::is_text_key(kt::DIGIT_0 + 9));
    assert!(kt::is_text_key(kt::NUMPAD_0) && kt::is_text_key(kt::NUMPAD_9));
    assert!(kt::is_text_key(kt::SPACE) && kt::is_text_key(kt::BRACKET_RIGHT));
    assert!(!kt::is_text_key(kt::ENTER) && !kt::is_text_key(kt::ESCAPE));
    assert!(!kt::is_text_key(kt::NUMPAD_ADD));
}

#[test]
fn catalog_table_integrity_and_surface_rules() {
    assert_eq!(cat::ALL.len(), 113);
    assert_eq!(cat::GROUPS.len(), 7);
    let mut ids = std::collections::HashSet::new();
    for row in cat::ALL {
        assert!(ids.insert(row.id));
        assert!(!row.label(false).is_empty() && !row.label(true).is_empty());
        assert!(!row.label_localized(true, false).is_empty());
        if row.group >= 0 {
            assert!(cat::GROUPS.iter().any(|g| g.0 == row.group));
        }
    }
    for id in Keybinds::default_action_ids() {
        assert!(
            cat::find(id).is_some(),
            "default action missing from catalog: {id}"
        );
    }
    assert_eq!(cat::find("New_Tab"), None);
    assert!(cat::find("new_tab").is_some());

    assert!(cat::is_surface("close_surface"));
    assert!(cat::is_surface("copy_to_clipboard:plain"));
    assert!(cat::is_surface("adjust_selection:left"));
    assert!(cat::is_surface("text:ls\n"));
    assert!(cat::is_surface("csi:123"));
    assert!(cat::is_surface("esc:c"));
    assert!(cat::is_surface("cursor_key:up"));
    assert!(!cat::is_surface("new_tab"));
    assert!(!cat::is_surface("quit"));
    assert!(!cat::is_surface("no_such_action"));

    assert_eq!(
        cat::ALL[cat::find_index("move_tab:-1").unwrap()].label(false),
        "Move Tab Left"
    );
    assert_eq!(
        cat::ALL[cat::find_index("move_tab:-1").unwrap()].label(true),
        "Move Tab Up"
    );
    assert_eq!(
        cat::ALL[cat::find_index("write_screen_file:copy").unwrap()].label(false),
        "Copy Screen to Temporary File and Copy Path"
    );
}

#[test]
fn keybinds_defaults_and_basic_overrides() {
    let d = Keybinds::new();
    // Built-in defaults stay in the hardcoded handler; Keybinds::Resolve only reports user lines.
    assert_eq!(
        d.resolve(kt::MODS_CTRL | kt::MODS_SHIFT, kt::T, 0, None, None)
            .kind,
        KM::None
    );
    assert_eq!(d.label("new_tab", ""), "Ctrl+Shift+T");
    assert_eq!(d.label("end_search", "Esc"), "Esc");
    assert_eq!(d.label("close_surface", "Ctrl+Shift+W"), "Ctrl+Shift+W");
    assert_eq!(
        d.action_for_chord("ctrl+shift+t").as_deref(),
        Some("new_tab")
    );
    assert_eq!(d.action_for_chord("ctrl+alt+n"), None);
    assert!(Keybinds::is_default_chord("ctrl+shift+t"));
    assert!(!Keybinds::is_default_chord("Ctrl+Shift+T"));

    let b = kb(&["ctrl+shift+t=", "ctrl+shift+y=new_tab"]);
    assert_eq!(
        b.resolve(kt::MODS_CTRL | kt::MODS_SHIFT, kt::T, 0, None, None)
            .kind,
        KM::Unbound
    );
    assert_eq!(b.label("new_tab", ""), "Ctrl+Shift+Y");
    assert_eq!(b.label("close_surface", "Ctrl+Shift+W"), "Ctrl+Shift+W");
    assert_eq!(b.canonical_chords("new_tab"), vec!["ctrl+shift+y"]);
    assert_eq!(b.chords("new_tab"), vec!["Ctrl+Shift+Y"]);
    assert_eq!(b.action_for_chord("ctrl+shift+t"), None);

    let c = kb(&["clear", "ctrl+shift+t=new_tab"]);
    assert!(c.cleared());
    assert_eq!(c.label("close_surface", "Ctrl+Shift+W"), "");
    // Empty value resets overrides including cleared flag (Keybinds.cs line 245).
    let r = kb(&["clear", ""]);
    assert!(!r.cleared());
}

#[test]
fn keybinds_sequences_and_tables_and_performable() {
    let b = kb(&["ctrl+a=new_window", "ctrl+a>n=new_tab"]);
    let s1 = b.step(None, kt::MODS_CTRL, kt::A, 0, None, None);
    assert_eq!(s1.kind, KS::Pending);
    assert_eq!(s1.next, "ctrl+a");
    let s2 = b.step(Some(&s1.next), 0, kt::N, 0, None, None);
    assert_eq!(s2.kind, KS::Action);
    assert_eq!(s2.action.as_deref(), Some("new_tab"));
    // Explicit ctrl+a=new_window line is still in Bindings, though Step pends on sequence prefix.
    assert_eq!(
        b.resolve(kt::MODS_CTRL, kt::A, 0, None, None).kind,
        KM::Action
    );
    assert_eq!(
        kb(&["ctrl+a>n=new_tab"])
            .resolve(kt::MODS_CTRL, kt::A, 0, None, None)
            .kind,
        KM::None
    );
    assert!(!b
        .effective()
        .contains(&("ctrl+a".to_owned(), "new_window".to_owned())));

    // Reverse order: direct binding drops sequences under it.
    let rev = kb(&["ctrl+a>n=new_tab", "ctrl+a=new_window"]);
    assert_eq!(
        rev.step(None, kt::MODS_CTRL, kt::A, 0, None, None).kind,
        KS::None
    );
    assert_eq!(
        rev.resolve(kt::MODS_CTRL, kt::A, 0, None, None)
            .action
            .as_deref(),
        Some("new_window")
    );

    let three = kb(&["ctrl+a>ctrl+b>c=close_window"]);
    let n1 = three.step(None, kt::MODS_CTRL, kt::A, 0, None, None);
    let n2 = three.step(Some(&n1.next), kt::MODS_CTRL, kt::B, 0, None, None);
    assert_eq!(n2.next, "ctrl+a>ctrl+b");
    assert_eq!(
        three
            .step(Some(&n2.next), 0, kt::C, 0, None, None)
            .action
            .as_deref(),
        Some("close_window")
    );
    assert_eq!(
        three.step(Some("ctrl+a"), 0, kt::X, 0, None, None).kind,
        KS::Miss
    );

    // Global implies all, and rejects sequences / tables.
    let g = kb(&[
        "global:ctrl+a=new_window",
        "global:ctrl+b>c=new_tab",
        "foo/global:ctrl+d=close_window",
    ]);
    assert_eq!(
        g.global_list(),
        vec![("ctrl+a".to_owned(), "new_window".to_owned())]
    );
    let gr = g.resolve(kt::MODS_CTRL, kt::A, 0, None, None);
    assert!(gr.info.all && !gr.info.unconsumed);
    assert!(!g.has_table("foo"));

    // Tables and innermost ordering.
    let t = kb(&[
        "ctrl+a=open_directory",
        "outer/ctrl+a=close_window",
        "inner/ctrl+a=new_tab",
        "inner/unconsumed:ctrl+b=ignore",
    ]);
    let tabs = vec!["outer".to_owned(), "inner".to_owned()];
    let tr = t.resolve(kt::MODS_CTRL, kt::A, 0, Some(&tabs), None);
    assert_eq!(tr.action.as_deref(), Some("new_tab"));
    assert_eq!(tr.info.table.as_deref(), Some("inner"));
    let unb = kb(&["inner/ctrl+a="]);
    assert_eq!(
        unb.resolve(kt::MODS_CTRL, kt::A, 0, Some(&tabs), None).kind,
        KM::Unbound
    );

    // Performable fall-through and Step miss.
    let p = kb(&[
        "ctrl+a=open_directory",
        "foo/performable:ctrl+a=copy_to_clipboard",
    ]);
    assert!(p.has_performable());
    let allow = |a: &str| a != "copy_to_clipboard";
    let pr = p.resolve(
        kt::MODS_CTRL,
        kt::A,
        0,
        Some(&vec!["foo".to_owned()]),
        Some(&allow),
    );
    assert_eq!(pr.action.as_deref(), Some("open_directory"));
    assert!(pr.info.table.is_none());
    let ps = kb(&["performable:ctrl+a>n=copy_to_clipboard"]);
    let never = |_a: &str| false;
    assert_eq!(
        ps.step(Some("ctrl+a"), 0, kt::N, 0, None, Some(&never))
            .kind,
        KS::Miss
    );
}

#[test]
fn keybinds_codepoints_format_and_display() {
    let b = kb(&["ctrl+π=open_directory", "Ä=close_window"]);
    assert_eq!(
        b.effective()
            .iter()
            .find(|e| e.0 == "ctrl+u+03c0")
            .map(|e| e.1.as_str()),
        Some("open_directory")
    );
    assert_eq!(
        b.resolve(kt::MODS_CTRL, kt::Y, 0x03A0, None, None)
            .action
            .as_deref(),
        Some("open_directory")
    );
    assert_eq!(b.label("open_directory", ""), "Ctrl+π");
    assert_eq!(
        Keybinds::format(kt::MODS_CTRL | kt::MODS_SHIFT, kt::T, 0).as_deref(),
        Some("ctrl+shift+t")
    );
    assert_eq!(
        Keybinds::format(kt::MODS_CTRL, kt::EQUAL, 0).as_deref(),
        Some("ctrl+plus")
    );
    assert_eq!(
        Keybinds::format(kt::MODS_CTRL | kt::MODS_SHIFT, kt::EQUAL, 0).as_deref(),
        Some("ctrl+shift+plus")
    );
    assert_eq!(
        Keybinds::format(0, kt::UNIDENTIFIED, 0x3C0).as_deref(),
        Some("u+03c0")
    );
    assert_eq!(Keybinds::format(0, kt::UNIDENTIFIED, 0xD800), None);
    assert_eq!(Keybinds::format(0, kt::UNIDENTIFIED, 0x110000), None);
    assert_eq!(Keybinds::display("ctrl+a > shift+n"), "Ctrl+A Shift+N");
    assert_eq!(Keybinds::display("ctrl+plus"), "Ctrl+Plus");
    assert_eq!(Keybinds::display("ctrl+u+03c0"), "Ctrl+π");

    // plus/equal candidates order and relaxed shift.
    let plus = kb(&["ctrl+plus=increase_font_size:1"]);
    assert_eq!(
        plus.resolve(kt::MODS_CTRL | kt::MODS_SHIFT, kt::EQUAL, 0, None, None)
            .action
            .as_deref(),
        Some("increase_font_size:1")
    );
    assert_eq!(
        plus.resolve(kt::MODS_CTRL, kt::EQUAL, 0, None, None)
            .action
            .as_deref(),
        Some("increase_font_size:1")
    );

    // Global + prefixes spell order and all-unconsumed exclusion.
    let s = kb(&["global:physical:unconsumed:ctrl+x=new_tab"]);
    assert_eq!(
        s.effective()
            .iter()
            .find(|e| e.0.contains("physical"))
            .map(|e| e.0.as_str()),
        Some("all:physical:ctrl+x")
    );
    let r = s.resolve(kt::MODS_CTRL, kt::X, 0, None, None);
    assert!(r.info.all && !r.info.unconsumed);
}

#[test]
fn keybind_edit_matches_known_cases() {
    let lines = vec![
        "ctrl+insert=copy_to_clipboard".to_string(),
        "ctrl+shift+c=copy_to_clipboard".to_string(),
        "ctrl+shift+p=toggle_command_palette".to_string(),
    ];
    assert_eq!(
        edit::set_binding(
            &lines,
            "copy_to_clipboard",
            Some("ctrl+insert"),
            Some("ctrl+alt+c")
        ),
        vec![
            "ctrl+shift+c=copy_to_clipboard",
            "ctrl+shift+p=toggle_command_palette",
            "ctrl+insert=",
            "ctrl+alt+c=copy_to_clipboard",
        ]
    );
    assert_eq!(
        edit::set_binding(&[], "new_tab", Some("ctrl+shift+t"), Some("ctrl+alt+n")),
        vec!["ctrl+shift+t=", "ctrl+alt+n=new_tab"]
    );
    assert_eq!(
        edit::steal_binding(&[], "new_tab", "close_surface", None, "ctrl+shift+t"),
        vec!["ctrl+shift+t=close_surface"]
    );
    assert_eq!(
        edit::set_binding(
            &["performable:ctrl+insert=copy_to_clipboard".to_string()],
            "copy_to_clipboard",
            Some("ctrl+insert"),
            Some("ctrl+alt+c"),
        ),
        vec!["ctrl+insert=", "performable:ctrl+alt+c=copy_to_clipboard"]
    );
    assert_eq!(
        edit::set_binding(
            &[
                "shift+alt+plus=copy_to_clipboard".to_string(),
                "shift+alt+plus=".to_string()
            ],
            "copy_to_clipboard",
            Some("shift+alt+plus"),
            None,
        ),
        vec!["shift+alt+plus="]
    );
}

#[test]
fn strip_prefixes_flags_and_bits() {
    let (rest, flags) =
        gui_core::input::keys::keybinds::strip_prefixes("global:performable:physical:unconsumed:ctrl+a");
    assert_eq!(rest, "ctrl+a");
    assert_eq!(
        flags,
        PrefixFlags {
            global: true,
            performable: true,
            all: true,
            physical: true,
            unconsumed: true
        }
    );
    assert_eq!(flags.to_bits(), 31);
}

#[cfg(feature = "vt")]
#[test]
fn terminal_key_constants_match_libghostty_bindings() {
    use gui_core::terminal::vt::bindings as b;
    assert_eq!(kt::UNIDENTIFIED, b::KEY_UNIDENTIFIED as i32, "UNIDENTIFIED");
    assert_eq!(kt::BACKQUOTE, b::KEY_BACKQUOTE as i32, "BACKQUOTE");
    assert_eq!(kt::BACKSLASH, b::KEY_BACKSLASH as i32, "BACKSLASH");
    assert_eq!(kt::BRACKET_LEFT, b::KEY_BRACKET_LEFT as i32, "BRACKET_LEFT");
    assert_eq!(
        kt::BRACKET_RIGHT,
        b::KEY_BRACKET_RIGHT as i32,
        "BRACKET_RIGHT"
    );
    assert_eq!(kt::COMMA, b::KEY_COMMA as i32, "COMMA");
    assert_eq!(kt::DIGIT_0, b::KEY_DIGIT_0 as i32, "DIGIT_0");
    assert_eq!(kt::DIGIT_1, b::KEY_DIGIT_1 as i32, "DIGIT_1");
    assert_eq!(kt::DIGIT_2, b::KEY_DIGIT_2 as i32, "DIGIT_2");
    assert_eq!(kt::DIGIT_3, b::KEY_DIGIT_3 as i32, "DIGIT_3");
    assert_eq!(kt::DIGIT_4, b::KEY_DIGIT_4 as i32, "DIGIT_4");
    assert_eq!(kt::DIGIT_5, b::KEY_DIGIT_5 as i32, "DIGIT_5");
    assert_eq!(kt::DIGIT_6, b::KEY_DIGIT_6 as i32, "DIGIT_6");
    assert_eq!(kt::DIGIT_7, b::KEY_DIGIT_7 as i32, "DIGIT_7");
    assert_eq!(kt::DIGIT_8, b::KEY_DIGIT_8 as i32, "DIGIT_8");
    assert_eq!(kt::DIGIT_9, b::KEY_DIGIT_9 as i32, "DIGIT_9");
    assert_eq!(kt::EQUAL, b::KEY_EQUAL as i32, "EQUAL");
    assert_eq!(kt::A, b::KEY_A as i32, "A");
    assert_eq!(kt::B, b::KEY_B as i32, "B");
    assert_eq!(kt::C, b::KEY_C as i32, "C");
    assert_eq!(kt::D, b::KEY_D as i32, "D");
    assert_eq!(kt::E, b::KEY_E as i32, "E");
    assert_eq!(kt::F, b::KEY_F as i32, "F");
    assert_eq!(kt::G, b::KEY_G as i32, "G");
    assert_eq!(kt::H, b::KEY_H as i32, "H");
    assert_eq!(kt::I, b::KEY_I as i32, "I");
    assert_eq!(kt::J, b::KEY_J as i32, "J");
    assert_eq!(kt::K, b::KEY_K as i32, "K");
    assert_eq!(kt::L, b::KEY_L as i32, "L");
    assert_eq!(kt::M, b::KEY_M as i32, "M");
    assert_eq!(kt::N, b::KEY_N as i32, "N");
    assert_eq!(kt::O, b::KEY_O as i32, "O");
    assert_eq!(kt::P, b::KEY_P as i32, "P");
    assert_eq!(kt::Q, b::KEY_Q as i32, "Q");
    assert_eq!(kt::R, b::KEY_R as i32, "R");
    assert_eq!(kt::S, b::KEY_S as i32, "S");
    assert_eq!(kt::T, b::KEY_T as i32, "T");
    assert_eq!(kt::U, b::KEY_U as i32, "U");
    assert_eq!(kt::V, b::KEY_V as i32, "V");
    assert_eq!(kt::W, b::KEY_W as i32, "W");
    assert_eq!(kt::X, b::KEY_X as i32, "X");
    assert_eq!(kt::Y, b::KEY_Y as i32, "Y");
    assert_eq!(kt::Z, b::KEY_Z as i32, "Z");
    assert_eq!(kt::MINUS, b::KEY_MINUS as i32, "MINUS");
    assert_eq!(kt::PERIOD, b::KEY_PERIOD as i32, "PERIOD");
    assert_eq!(kt::QUOTE, b::KEY_QUOTE as i32, "QUOTE");
    assert_eq!(kt::SEMICOLON, b::KEY_SEMICOLON as i32, "SEMICOLON");
    assert_eq!(kt::SLASH, b::KEY_SLASH as i32, "SLASH");
    assert_eq!(kt::ALT_LEFT, b::KEY_ALT_LEFT as i32, "ALT_LEFT");
    assert_eq!(kt::BACKSPACE, b::KEY_BACKSPACE as i32, "BACKSPACE");
    assert_eq!(kt::CAPS_LOCK, b::KEY_CAPS_LOCK as i32, "CAPS_LOCK");
    assert_eq!(kt::CONTROL_LEFT, b::KEY_CONTROL_LEFT as i32, "CONTROL_LEFT");
    assert_eq!(kt::ENTER, b::KEY_ENTER as i32, "ENTER");
    assert_eq!(kt::META_LEFT, b::KEY_META_LEFT as i32, "META_LEFT");
    assert_eq!(kt::META_RIGHT, b::KEY_META_RIGHT as i32, "META_RIGHT");
    assert_eq!(kt::SHIFT_LEFT, b::KEY_SHIFT_LEFT as i32, "SHIFT_LEFT");
    assert_eq!(kt::SPACE, b::KEY_SPACE as i32, "SPACE");
    assert_eq!(kt::TAB, b::KEY_TAB as i32, "TAB");
    assert_eq!(kt::DELETE, b::KEY_DELETE as i32, "DELETE");
    assert_eq!(kt::END, b::KEY_END as i32, "END");
    assert_eq!(kt::HOME, b::KEY_HOME as i32, "HOME");
    assert_eq!(kt::INSERT, b::KEY_INSERT as i32, "INSERT");
    assert_eq!(kt::PAGE_DOWN, b::KEY_PAGE_DOWN as i32, "PAGE_DOWN");
    assert_eq!(kt::PAGE_UP, b::KEY_PAGE_UP as i32, "PAGE_UP");
    assert_eq!(kt::ARROW_DOWN, b::KEY_ARROW_DOWN as i32, "ARROW_DOWN");
    assert_eq!(kt::ARROW_LEFT, b::KEY_ARROW_LEFT as i32, "ARROW_LEFT");
    assert_eq!(kt::ARROW_RIGHT, b::KEY_ARROW_RIGHT as i32, "ARROW_RIGHT");
    assert_eq!(kt::ARROW_UP, b::KEY_ARROW_UP as i32, "ARROW_UP");
    assert_eq!(kt::NUM_LOCK, b::KEY_NUM_LOCK as i32, "NUM_LOCK");
    assert_eq!(kt::NUMPAD_0, b::KEY_NUMPAD_0 as i32, "NUMPAD_0");
    assert_eq!(kt::NUMPAD_1, b::KEY_NUMPAD_1 as i32, "NUMPAD_1");
    assert_eq!(kt::NUMPAD_2, b::KEY_NUMPAD_2 as i32, "NUMPAD_2");
    assert_eq!(kt::NUMPAD_3, b::KEY_NUMPAD_3 as i32, "NUMPAD_3");
    assert_eq!(kt::NUMPAD_4, b::KEY_NUMPAD_4 as i32, "NUMPAD_4");
    assert_eq!(kt::NUMPAD_5, b::KEY_NUMPAD_5 as i32, "NUMPAD_5");
    assert_eq!(kt::NUMPAD_6, b::KEY_NUMPAD_6 as i32, "NUMPAD_6");
    assert_eq!(kt::NUMPAD_7, b::KEY_NUMPAD_7 as i32, "NUMPAD_7");
    assert_eq!(kt::NUMPAD_8, b::KEY_NUMPAD_8 as i32, "NUMPAD_8");
    assert_eq!(kt::NUMPAD_9, b::KEY_NUMPAD_9 as i32, "NUMPAD_9");
    assert_eq!(kt::NUMPAD_ADD, b::KEY_NUMPAD_ADD as i32, "NUMPAD_ADD");
    assert_eq!(
        kt::NUMPAD_DECIMAL,
        b::KEY_NUMPAD_DECIMAL as i32,
        "NUMPAD_DECIMAL"
    );
    assert_eq!(
        kt::NUMPAD_DIVIDE,
        b::KEY_NUMPAD_DIVIDE as i32,
        "NUMPAD_DIVIDE"
    );
    assert_eq!(
        kt::NUMPAD_MULTIPLY,
        b::KEY_NUMPAD_MULTIPLY as i32,
        "NUMPAD_MULTIPLY"
    );
    assert_eq!(
        kt::NUMPAD_SUBTRACT,
        b::KEY_NUMPAD_SUBTRACT as i32,
        "NUMPAD_SUBTRACT"
    );
    assert_eq!(
        kt::NUMPAD_SEPARATOR,
        b::KEY_NUMPAD_SEPARATOR as i32,
        "NUMPAD_SEPARATOR"
    );
    assert_eq!(kt::ESCAPE, b::KEY_ESCAPE as i32, "ESCAPE");
    assert_eq!(kt::F1, b::KEY_F1 as i32, "F1");
    assert_eq!(kt::F2, b::KEY_F2 as i32, "F2");
    assert_eq!(kt::F3, b::KEY_F3 as i32, "F3");
    assert_eq!(kt::F4, b::KEY_F4 as i32, "F4");
    assert_eq!(kt::F5, b::KEY_F5 as i32, "F5");
    assert_eq!(kt::F6, b::KEY_F6 as i32, "F6");
    assert_eq!(kt::F7, b::KEY_F7 as i32, "F7");
    assert_eq!(kt::F8, b::KEY_F8 as i32, "F8");
    assert_eq!(kt::F9, b::KEY_F9 as i32, "F9");
    assert_eq!(kt::F10, b::KEY_F10 as i32, "F10");
    assert_eq!(kt::F11, b::KEY_F11 as i32, "F11");
    assert_eq!(kt::F12, b::KEY_F12 as i32, "F12");
    assert_eq!(kt::F13, b::KEY_F13 as i32, "F13");
    assert_eq!(kt::F14, b::KEY_F14 as i32, "F14");
    assert_eq!(kt::F15, b::KEY_F15 as i32, "F15");
    assert_eq!(kt::F16, b::KEY_F16 as i32, "F16");
    assert_eq!(kt::F17, b::KEY_F17 as i32, "F17");
    assert_eq!(kt::F18, b::KEY_F18 as i32, "F18");
    assert_eq!(kt::F19, b::KEY_F19 as i32, "F19");
    assert_eq!(kt::F20, b::KEY_F20 as i32, "F20");
    assert_eq!(kt::F21, b::KEY_F21 as i32, "F21");
    assert_eq!(kt::F22, b::KEY_F22 as i32, "F22");
    assert_eq!(kt::F23, b::KEY_F23 as i32, "F23");
    assert_eq!(kt::F24, b::KEY_F24 as i32, "F24");
    assert_eq!(kt::PRINT_SCREEN, b::KEY_PRINT_SCREEN as i32, "PRINT_SCREEN");
    assert_eq!(kt::SCROLL_LOCK, b::KEY_SCROLL_LOCK as i32, "SCROLL_LOCK");
    assert_eq!(kt::PAUSE, b::KEY_PAUSE as i32, "PAUSE");
}
