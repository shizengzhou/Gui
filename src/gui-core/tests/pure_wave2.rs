//! External-oracle tests for the wave-2 pure `gui-core` modules.
//! Runs under both `--no-default-features` and default `vt` features.

use std::fs;
#[cfg(feature = "vt")]
use std::path::PathBuf;

use gui_core::theme::color_report;
use gui_core::text::font_feature_tag::{is_tag, name, open_type_tag, try_parse};
use gui_core::input::key_remap::parse_remap;
use gui_core::config::launch_arguments::{self, LaunchArguments};
use gui_core::terminal::link_path::resolve_for_opening;
use gui_core::input::modifier_keys::{
    chord, physical_bits_from_u32, ModifierKeyStates, MODS_ALT, MODS_CTRL, MODS_SHIFT, MODS_SUPER,
};
use gui_core::theme::palette_search::{compare_labels, match_ranges, matches};
use gui_core::terminal::restore_text::{without_dividers, RestoreText, DIVIDER_MARKER};

#[test]
fn font_feature_oracle_tags_and_bounds() {
    // DWRITE_MAKE_OPENTYPE_TAG('c','a','l','t') = 'c' | 'a'<<8 | 'l'<<16 | 't'<<24
    // = 0x63 | 0x6100 | 0x6C0000 | 0x74000000 = 0x746C6163.
    assert_eq!(open_type_tag("calt"), 0x746C_6163);
    // DWRITE_MAKE_OPENTYPE_TAG('s','m','c','p') = 0x73 | 0x6D00 | 0x630000 | 0x70000000
    // = 0x70636D73 (smcp, Arial small caps per dwrite.h).
    let expected_smcp: u32 =
        (b's' as u32) | ((b'm' as u32) << 8) | ((b'c' as u32) << 16) | ((b'p' as u32) << 24);
    assert_eq!(expected_smcp, 0x70636D73);
    assert_eq!(open_type_tag("smcp"), expected_smcp);

    assert!(is_tag("calt"));
    assert!(is_tag("    "));
    assert!(is_tag("~~~~"));
    assert!(!is_tag("abc"));
    assert!(!is_tag("abcde"));
    assert!(!is_tag("ab\u{7F}c")); // DEL is not printable ASCII (0x20..=0x7E)
    assert!(!is_tag("ab\nc"));
    assert!(!is_tag("🦀abc")); // non-ASCII fails both byte and char range checks
    assert!(!is_tag("éabc"));

    assert_eq!(name("  +SS01=3 "), "ss01");
    assert_eq!(name("-calt"), "calt");
    assert_eq!(name("liga:0"), "liga");
    assert_eq!(name(""), "");
    assert_eq!(name("  "), "");

    assert_eq!(try_parse("-calt"), Some((open_type_tag("calt"), 0)));
    assert_eq!(try_parse("+ss01=3"), Some((open_type_tag("ss01"), 3)));
    assert_eq!(try_parse("liga:0"), Some((open_type_tag("liga"), 0)));
    assert_eq!(try_parse("bad=2"), None); // 3-char tag fails IsTag
    assert_eq!(try_parse("ss01="), Some((open_type_tag("ss01"), 1))); // uint.TryParse("") fails -> parameter stays 1
    assert_eq!(try_parse("ss01=abc"), Some((open_type_tag("ss01"), 1)));
    assert_eq!(
        try_parse("ss01=4294967295"),
        Some((open_type_tag("ss01"), u32::MAX))
    );
    assert_eq!(
        try_parse("ss01=4294967296"),
        Some((open_type_tag("ss01"), 1))
    ); // u32 overflow
    assert_eq!(try_parse("ss01=+42"), Some((open_type_tag("ss01"), 42)));
    assert_eq!(try_parse("ss01=-0"), Some((open_type_tag("ss01"), 0))); // .NET uint.TryParse("-0") succeeds
    assert_eq!(try_parse("ss01=-1"), Some((open_type_tag("ss01"), 1))); // negative uint fails
    assert_eq!(try_parse("-calt=5"), Some((open_type_tag("calt"), 5))); // '=' value overrides sign default
    assert_eq!(try_parse("   "), None);
    assert_eq!(try_parse(""), None);
    assert_eq!(try_parse("-"), None);
}

#[test]
fn modifier_chord_remaps_and_physical_bits() {
    // External header/layout constants: ghostty/vt/key/event.h GHOSTTY_MODS_*.
    assert_eq!((MODS_SHIFT, MODS_CTRL, MODS_ALT, MODS_SUPER), (1, 2, 4, 8));

    let generic = ModifierKeyStates {
        shift: true,
        control: true,
        alt: false,
        super_: true,
        left_control: true,
        right_control: true,
        ..Default::default()
    };
    assert_eq!(chord(&[], &generic), MODS_SHIFT | MODS_CTRL | MODS_SUPER);

    let remap = vec![parse_remap("ctrl=super").unwrap()];
    let keys = ModifierKeyStates {
        left_control: true,
        right_control: true,
        ..Default::default()
    };
    assert_eq!(chord(&remap, &keys), MODS_SUPER);
    // Generic booleans are NOT consulted when remaps are present and no physical keys are down.
    assert_eq!(
        chord(
            &remap,
            &ModifierKeyStates {
                control: true,
                ..Default::default()
            }
        ),
        0
    );

    let left_only = vec![parse_remap("left_ctrl=alt").unwrap()];
    let l_down = ModifierKeyStates {
        left_control: true,
        ..Default::default()
    };
    let r_down = ModifierKeyStates {
        right_control: true,
        ..Default::default()
    };
    assert_eq!(chord(&left_only, &l_down), MODS_ALT);
    assert_eq!(chord(&left_only, &r_down), MODS_CTRL); // unmapped physical Ctrl stays Ctrl

    // physical_bits bit layout (bit 0..11)
    let bits = (1 << 0) | (1 << 1) | (1 << 4) | (1 << 7) | (1 << 10);
    let st = physical_bits_from_u32(bits);
    assert!(st.shift && st.control && st.left_shift && st.right_control && st.left_super);
    assert!(!st.alt && !st.super_ && !st.right_shift && !st.left_control && !st.right_super);

    let roundtrip = physical_bits_from_u32(0x0FFF);
    assert_eq!(
        chord(&[parse_remap("shift=alt").unwrap()], &roundtrip),
        MODS_ALT | MODS_CTRL | MODS_SUPER
    );
}

#[cfg(feature = "vt")]
#[test]
fn modifier_bits_match_ghostty_oracle() {
    use std::ffi::{c_char, CStr};
    extern "C" {
        fn ghostty_type_json() -> *const c_char;
    }
    unsafe {
        let ptr = ghostty_type_json();
        assert!(!ptr.is_null(), "ghostty_type_json() returned NULL");
        let text = CStr::from_ptr(ptr).to_str().expect("manifest UTF-8");
        let manifest: serde_json::Value =
            serde_json::from_str(text).expect("manifest must parse as JSON");
        // GhosttyMods is the 16-bit modifier bitmask alias in the manifest.
        assert_eq!(manifest["types"]["GhosttyMods"]["type"], "u16");

        // GHOSTTY_MODS_* are C preprocessor #define macros (not enum values in types).
        // Check whether the manifest exports them anywhere; otherwise verify them from
        // the vendor header `ghostty/vt/key/event.h` that defines them.
        fn find_key(v: &serde_json::Value, name: &str) -> Option<i64> {
            match v {
                serde_json::Value::Object(map) => {
                    if let Some(val) = map.get(name).and_then(|x| x.as_i64()) {
                        return Some(val);
                    }
                    map.values().find_map(|sub| find_key(sub, name))
                }
                serde_json::Value::Array(arr) => arr.iter().find_map(|sub| find_key(sub, name)),
                _ => None,
            }
        }

        let vendor_header = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join(
            "../../macos/Vendor/ghostty-vt.xcframework/macos-arm64_x86_64/Headers/ghostty/vt/key/event.h",
        );
        let header_text = fs::read_to_string(&vendor_header)
            .unwrap_or_else(|e| panic!("cannot read {}: {e}", vendor_header.display()));

        let macro_value = |key: &str| -> i64 {
            if let Some(v) = find_key(&manifest, key) {
                return v;
            }
            // Expected form in event.h: #define GHOSTTY_MODS_SHIFT (1 << 0)
            for line in header_text.lines() {
                let line = line.trim();
                if let Some(rest) = line.strip_prefix("#define ") {
                    let rest = rest.trim_start();
                    if !rest.starts_with(key) {
                        continue;
                    }
                    let after = rest[key.len()..].trim();
                    if let Some((lhs, rhs)) = after.split_once("<<") {
                        assert_eq!(lhs.trim().trim_start_matches('(').trim(), "1");
                        let shift: u32 = rhs
                            .trim()
                            .trim_end_matches(')')
                            .trim()
                            .parse()
                            .expect("shift count in GHOSTTY_MODS macro");
                        return 1i64 << shift;
                    }
                    return after
                        .trim_matches(|c: char| !c.is_ascii_digit())
                        .parse()
                        .expect("value in GHOSTTY_MODS macro");
                }
            }
            panic!(
                "GHOSTTY_MODS macro {key} not found in manifest or {}",
                vendor_header.display()
            );
        };

        assert_eq!(MODS_SHIFT as i64, macro_value("GHOSTTY_MODS_SHIFT"));
        assert_eq!(MODS_CTRL as i64, macro_value("GHOSTTY_MODS_CTRL"));
        assert_eq!(MODS_ALT as i64, macro_value("GHOSTTY_MODS_ALT"));
        assert_eq!(MODS_SUPER as i64, macro_value("GHOSTTY_MODS_SUPER"));
    }
}

#[test]
fn link_path_real_files_and_lexical_normalization() {
    let unique = format!(
        "gui-link-path-test-{}-{:?}",
        std::process::id(),
        std::thread::current().id()
    );
    let base = std::env::temp_dir().join(&unique);
    let sub = base.join("sub");
    fs::create_dir_all(&sub).unwrap();
    let file = sub.join("file.txt");
    fs::write(&file, b"hello").unwrap();

    let cwd_str = sub.to_string_lossy().into_owned();

    // Relative existing file resolves to its absolute path.
    assert_eq!(
        resolve_for_opening("file.txt", &cwd_str),
        file.to_string_lossy()
    );

    // Nonexistent relative file stays unchanged.
    assert_eq!(
        resolve_for_opening("missing-nope.txt", &cwd_str),
        "missing-nope.txt"
    );

    // Rooted path is always unchanged.
    assert_eq!(resolve_for_opening("/etc/hosts", &cwd_str), "/etc/hosts");
    assert_eq!(resolve_for_opening("file.txt", ""), "file.txt");

    // Lexical `..` resolution against parent cwd finds `file.txt` inside `sub`.
    let parent_str = base.to_string_lossy().into_owned();
    assert_eq!(
        resolve_for_opening("sub/../sub/./file.txt", &parent_str),
        file.to_string_lossy()
    );

    // NUL never panics and returns the original text.
    assert_eq!(resolve_for_opening("a\0b", &cwd_str), "a\0b");

    fs::remove_dir_all(&base).unwrap();
}

#[test]
fn palette_search_colon_case_and_utf16_ranges() {
    assert_eq!(compare_labels(":", "a"), -1); // ':' maps to '\t' (0x09) < 'a'
    assert_eq!(compare_labels(":a", "B"), -1);
    assert_eq!(compare_labels("New Tab", "new tab"), 0);
    assert_eq!(compare_labels("abc", "abd"), -1);
    assert_eq!(compare_labels("abc", "ab"), 1);
    assert_eq!(compare_labels("b", "B"), 0); // both fold to 'b'
    assert_eq!(compare_labels("A", "a"), 0);

    assert!(matches("New Tab", "New Tab", ""));
    assert!(matches("新建标签页", "New Tab", "TAB"));
    assert!(!matches("新建标签页", "New Tab", "close"));

    // 🦀 is U+1F980 -> UTF-16 surrogate pair (2 code units).
    assert_eq!(match_ranges("🦀abc", "ABC"), vec![(2, 3)]);
    assert_eq!(match_ranges("aAaA", "aa"), vec![(0, 2), (2, 2)]); // non-overlapping
    assert_eq!(match_ranges("abcabc", "abc"), vec![(0, 3), (3, 3)]);
    assert_eq!(match_ranges("abc", ""), Vec::<(u32, u32)>::new());
    assert_eq!(match_ranges("", "abc"), Vec::<(u32, u32)>::new());
    assert_eq!(match_ranges("中文中文", "文"), vec![(1, 1), (3, 1)]);
}

#[test]
fn launch_arguments_rules_and_json() {
    let owned = |items: &[&str]| -> Vec<String> { items.iter().map(|s| s.to_string()).collect() };

    // -e consumes the next arg even when it looks like a flag.
    let p = LaunchArguments::parse(&owned(&[
        "-e",
        "--not-a-flag",
        "--command=next",
        "--working-directory=/tmp/dir",
    ]));
    assert_eq!(p.command.as_deref(), Some("next"));
    assert_eq!(p.directory.as_deref(), Some("/tmp/dir"));

    let p2 = LaunchArguments::parse(&owned(&["--command", "--config-default-files=False"]));
    assert_eq!(p2.command.as_deref(), Some("--config-default-files=False"));
    assert!(p2.default_files); // consumed by --command, not parsed as flag

    let p3 = LaunchArguments::parse(&owned(&[
        "--font-size=14",
        "--shell=fish",                // alias is known in ConfigSchema.Index
        "--window-titlebar-color=red", // not a ConfigSchema key -> ignored
        "--=x",                        // '=' at index 2 -> ignored
        "-e", // consumes the next arg below even though it looks like a flag
        "--config-file=/tmp/consumed.conf",
        "--config-file=/tmp/a.conf",
        "--config-default-files=  FALSE  ",
        "--no-session-save",
        "--winrt-flag", // UI toolkit flag ignored
        "-e",           // trailing -e with no next arg keeps the previous command
    ]));
    assert_eq!(
        p3.command.as_deref(),
        Some("--config-file=/tmp/consumed.conf")
    );
    assert_eq!(p3.overrides, vec!["font-size=14", "shell=fish"]);
    assert_eq!(p3.config_files, vec!["/tmp/a.conf"]);
    assert!(!p3.default_files);
    assert!(p3.no_session_save);

    // bool.TryParse rejects "1"/"yes", and a failed --config-default-files falls through
    // to the generic override branch (where "config-default-files" is not a schema key).
    let p4 = LaunchArguments::parse(&owned(&[
        "--config-default-files=1",
        "--config-default-files=yes",
    ]));
    assert!(p4.default_files);
    assert!(p4.overrides.is_empty());

    // JSON validity via serde_json + escaping checks.
    let special = LaunchArguments {
        command: Some("echo \"hi\"\\path\n\u{1B}".to_string()),
        directory: None,
        overrides: vec!["font-feature=calt".to_string()],
        config_files: vec![],
        default_files: true,
        no_session_save: false,
    };
    let json = launch_arguments::to_json(&special);
    let value: serde_json::Value = serde_json::from_str(&json).expect("valid JSON");
    assert_eq!(value["command"], "echo \"hi\"\\path\n\u{1B}");
    assert!(value["directory"].is_null());
    assert_eq!(value["default_files"], true);
    assert_eq!(value["no_session_save"], false);
    assert!(json.contains("\\u001B"));

    // Free function also available.
    assert_eq!(launch_arguments::parse(&[]), LaunchArguments::default());
}

#[test]
fn color_report_downscale_suppress_and_non_matches() {
    let osc10_st = b"\x1b]10;rgb:ffff/8000/00ab\x1b\\";
    let down = color_report::apply(osc10_st, "8-bit").unwrap();
    assert_eq!(down, b"\x1b]10;rgb:ff/80/00\x1b\\");

    let osc10_bel = b"\x1b]11;rgb:1234/5678/9abc\x07";
    assert_eq!(
        color_report::apply(osc10_bel, "8-bit").unwrap(),
        b"\x1b]11;rgb:12/56/9a\x07"
    );

    // "none" removes the reply while leaving surrounding bytes intact.
    let mut wrapped = b"before".to_vec();
    wrapped.extend_from_slice(osc10_st);
    wrapped.extend_from_slice(b"after");
    assert_eq!(
        color_report::apply(&wrapped, "none").unwrap(),
        b"beforeafter"
    );

    // Only a single suppressed reply -> None (C# returns null when output is empty).
    assert_eq!(color_report::apply(osc10_st, "none"), None);

    // Non-color OSC 4 setter or non-OSC bytes pass through unchanged.
    let setter = b"\x1b]4;0;#ff0000\x07";
    assert_eq!(color_report::apply(setter, "none").unwrap(), setter);
    assert_eq!(color_report::apply(setter, "8-bit").unwrap(), setter);

    // Unknown / 16-bit format passes input unchanged.
    assert_eq!(color_report::apply(osc10_st, "16-bit").unwrap(), osc10_st);
    assert_eq!(color_report::apply(osc10_st, "unknown").unwrap(), osc10_st);
    assert_eq!(color_report::normalize(" 8-BIT "), "8-bit");
    assert_eq!(color_report::normalize("None"), "none");
    assert_eq!(color_report::normalize("bogus"), "16-bit");

    // Non-4-digit or non-hex groups are copied untouched, prefix lowercased to "rgb:".
    let short_group = b"\x1b]10;RGB:ffff/80/00000007\x1b\\";
    assert_eq!(
        color_report::apply(short_group, "8-bit").unwrap(),
        b"\x1b]10;rgb:ff/80/00000007\x1b\\"
    );
    let non_hex = b"\x1b]12;rgb:gggg/1234/abcd\x07";
    assert_eq!(
        color_report::apply(non_hex, "8-bit").unwrap(),
        b"\x1b]12;rgb:gggg/12/ab\x07"
    );

    // Multiple replies: suppressed all -> None even with surrounding payload between them.
    let two = format!(
        "{}\x1b]4;1;rgb:1111/2222/3333\x07",
        String::from_utf8_lossy(osc10_st)
    );
    assert_eq!(color_report::apply(two.as_bytes(), "none"), None);

    // Unterminated sequence is left untouched (breaks loop, flushes remainder).
    let partial = b"\x1b]10;rgb:ffff/8000/00ab";
    assert_eq!(color_report::apply(partial, "8-bit").unwrap(), partial);
}

#[test]
fn restore_text_exact_newlines_and_buffer() {
    let text = format!("$ echo hi\n{0} 2026-01-01 ──\n$ ls\n", DIVIDER_MARKER);
    assert_eq!(without_dividers(&text), "$ echo hi\n$ ls\n\n");
    // Without trailing newline on input, C# still appends '\n' after each kept line.
    let no_trail = format!("{DIVIDER_MARKER} x\nhello");
    assert_eq!(without_dividers(&no_trail), "hello\n");
    // Only divider lines -> empty string.
    assert_eq!(without_dividers(DIVIDER_MARKER), "");
    // No marker at all -> byte-for-byte identical (no newline appended).
    assert_eq!(without_dividers("plain text\n"), "plain text\n");
    assert_eq!(without_dividers(""), "");

    let mut rt = RestoreText::new();
    assert_eq!(rt.len(), 0);
    rt.set("ab🦀");
    assert_eq!(rt.len(), 4); // UTF-16 length
    assert_eq!(rt.take(), "ab🦀");
    assert!(rt.is_empty());
}
