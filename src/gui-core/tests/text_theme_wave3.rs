//! Unit and oracle tests for wave-3 Text & Theme pure rules.
//! Expected values come from the C# implementations in `Gui.Core/Text` and
//! `Gui.Core/Theme` and `tests/Gui.LogicTests`.

use gui_core::text_theme::{
    asks_emoji_presentation, asks_emoji_presentation_utf16, font_locale_for_fallback, is_wide,
    is_wide_utf16, join_surrogates, join_surrogates_utf16, parse_font_style, resolve_backdrop,
    span_of, step, theme_names_equal, BackdropKind, FaceStyle, WIDE_NARROW, WIDE_SPACER_HEAD,
    WIDE_SPACER_TAIL, WIDE_WIDE,
};

#[test]
fn surrogates_match_csharp_rules() {
    // LogicTests: SurrogatesTests (UTF-16 code units so lone surrogates are exact)
    let mut pending = 0;
    assert_eq!(
        join_surrogates_utf16(&[0xD83D], &mut pending),
        Vec::<u16>::new()
    );
    assert_eq!(pending, 0xD83D);
    assert_eq!(
        join_surrogates_utf16(&[0xDE80], &mut pending),
        vec![0xD83D, 0xDE80]
    );
    assert_eq!(pending, 0);

    let mut pending = 0;
    assert_eq!(
        join_surrogates_utf16(&[0xD83D, 0xDE80], &mut pending),
        vec![0xD83D, 0xDE80]
    );
    assert_eq!(pending, 0);

    let mut pending = 0;
    assert_eq!(
        join_surrogates_utf16(&[b'a' as u16, b'b' as u16, 0xD83D], &mut pending),
        vec![b'a' as u16, b'b' as u16]
    );
    assert_eq!(pending, 0xD83D);
    assert_eq!(join_surrogates("x", &mut pending), "x");
    assert_eq!(pending, 0);

    let mut pending = 0;
    assert_eq!(
        join_surrogates_utf16(&[0xDE80, b'y' as u16], &mut pending),
        vec![b'y' as u16]
    );
    assert_eq!(pending, 0);

    let mut pending = 0xD83D;
    assert_eq!(join_surrogates("", &mut pending), "");
    assert_eq!(pending, 0);

    // Pending high surrogate followed by another high surrogate: first dropped, second held.
    let mut pending = 0xD83D;
    assert_eq!(
        join_surrogates_utf16(&[0xD83D, 0xDE80], &mut pending),
        vec![0xD83D, 0xDE80]
    );
    assert_eq!(pending, 0);

    let mut pending = 0xD83D;
    assert_eq!(
        join_surrogates_utf16(&[0xD83D], &mut pending),
        Vec::<u16>::new()
    );
    assert_eq!(pending, 0xD83D);

    // Multiple leading low surrogates: only the first is dropped when pending is 0.
    let mut pending = 0;
    assert_eq!(
        join_surrogates_utf16(&[0xDC00, 0xDC01], &mut pending),
        vec![0xDC01]
    );

    // Interior lone surrogate is preserved verbatim (no UTF-8 replacement).
    let mut pending = 0;
    assert_eq!(
        join_surrogates_utf16(&[0x0061, 0xDC00, 0x0062], &mut pending),
        vec![0x0061, 0xDC00, 0x0062]
    );
}

#[test]
fn emoji_presentation_only_checks_vs16() {
    assert!(asks_emoji_presentation("\u{2764}\u{FE0F}"));
    assert!(asks_emoji_presentation("\u{2708}\u{FE0F}"));
    assert!(!asks_emoji_presentation("\u{2764}\u{FE0E}"));
    assert!(!asks_emoji_presentation("\u{2764}"));
    assert!(!asks_emoji_presentation("\u{1F680}"));
    assert!(!asks_emoji_presentation("a"));
    assert!(!asks_emoji_presentation(""));
    assert!(asks_emoji_presentation("x\u{FE0F}y"));
    assert!(asks_emoji_presentation_utf16(&[0xD83D, 0xDE80, 0xFE0F]));
    assert!(!asks_emoji_presentation_utf16(&[0xFE0E, 0xFE00]));
}

#[test]
fn wide_text_ranges_and_boundaries() {
    assert!(!is_wide("a"));
    assert!(!is_wide("\u{00E9}"));
    assert!(is_wide("\u{4F60}"));
    assert!(is_wide("\u{FF21}"));
    assert!(is_wide("\u{3000}"));
    assert!(is_wide("\u{1F600}"));
    assert!(!is_wide(""));
    assert!(!is_wide("e\u{0301}"));

    let ranges: [(u32, u32); 16] = [
        (0x1100, 0x115F),
        (0x2E80, 0x303E),
        (0x3041, 0x33FF),
        (0x3400, 0x4DBF),
        (0x4E00, 0x9FFF),
        (0xA000, 0xA4CF),
        (0xA960, 0xA97F),
        (0xAC00, 0xD7A3),
        (0xF900, 0xFAFF),
        (0xFE10, 0xFE19),
        (0xFE30, 0xFE6F),
        (0xFF00, 0xFF60),
        (0xFFE0, 0xFFE6),
        (0x1F300, 0x1F64F),
        (0x1F900, 0x1F9FF),
        (0x20000, 0x3FFFD),
    ];
    for (start, end) in ranges {
        assert!(
            is_wide(&char::from_u32(start).unwrap().to_string()),
            "{start:X}"
        );
        assert!(
            is_wide(&char::from_u32(end).unwrap().to_string()),
            "{end:X}"
        );
        let in_other = |cp: u32| ranges.iter().any(|&(a, b)| (a..=b).contains(&cp));
        if start >= 0x1100 && !in_other(start - 1) {
            assert!(
                !is_wide(&char::from_u32(start - 1).unwrap().to_string()),
                "{:X}",
                start - 1
            );
        }
        if !in_other(end + 1) {
            if let Some(after) = char::from_u32(end + 1) {
                assert!(!is_wide(&after.to_string()), "{:X}", end + 1);
            }
        }
    }

    // Lone surrogates cannot start a Rune.
    assert!(!is_wide_utf16(&[0xD83D]));
    assert!(!is_wide_utf16(&[0xD83D, 0x0041]));
    assert!(!is_wide_utf16(&[0xDC00]));
    assert!(is_wide_utf16(&[0xD83D, 0xDE00]));
}

#[test]
fn wide_span_and_step_rules() {
    assert_eq!(span_of(WIDE_NARROW, 3), (3, 3));
    assert_eq!(span_of(WIDE_WIDE, 3), (3, 4));
    assert_eq!(span_of(WIDE_SPACER_TAIL, 3), (2, 3));
    assert_eq!(span_of(WIDE_SPACER_HEAD, 3), (3, 4));
    assert_eq!(span_of(WIDE_SPACER_TAIL, 0), (0, 0));

    assert_eq!(step(WIDE_NARROW, 3, 1), 4);
    assert_eq!(step(WIDE_NARROW, 3, -1), 2);
    assert_eq!(step(WIDE_NARROW, 3, 0), 3);
    assert_eq!(step(WIDE_WIDE, 3, 1), 5);
    assert_eq!(step(WIDE_WIDE, 3, -1), 2);
    assert_eq!(step(WIDE_SPACER_TAIL, 4, 1), 5);
    assert_eq!(step(WIDE_SPACER_TAIL, 4, -1), 2);
    assert_eq!(step(WIDE_SPACER_TAIL, 0, -1), -1);
    assert_eq!(step(WIDE_WIDE, i32::MAX, 1), i32::MIN + 1);
}

#[test]
fn font_style_names_parse_matches_csharp() {
    assert_eq!(
        parse_font_style(None, false, false),
        FaceStyle {
            disabled: false,
            weight: 400,
            italic: false
        }
    );
    assert_eq!(
        parse_font_style(None, true, false),
        FaceStyle {
            disabled: false,
            weight: 700,
            italic: false
        }
    );
    assert_eq!(
        parse_font_style(Some(" \t\n "), false, true),
        FaceStyle {
            disabled: false,
            weight: 400,
            italic: true
        }
    );
    assert_eq!(parse_font_style(Some("Heavy"), false, false).weight, 900);
    assert_eq!(parse_font_style(Some("Light"), false, false).weight, 300);
    assert_eq!(
        parse_font_style(Some("SemiBold Italic"), false, false),
        FaceStyle {
            disabled: false,
            weight: 600,
            italic: true
        }
    );
    assert!(parse_font_style(Some("false"), true, false).disabled);
    assert_eq!(
        parse_font_style(Some("FALSE"), true, true),
        FaceStyle {
            disabled: true,
            weight: 400,
            italic: false
        }
    );
    assert_eq!(
        parse_font_style(Some("UnknownStyle"), true, false).weight,
        700
    );
    assert_eq!(parse_font_style(Some("600"), false, false).weight, 600);
    assert_eq!(parse_font_style(Some("350"), false, true).weight, 350);
    assert_eq!(parse_font_style(Some("+600"), false, false).weight, 600);
    assert_eq!(parse_font_style(Some("0000600"), false, false).weight, 600);
    assert_eq!(parse_font_style(Some("0"), true, false).weight, 700);
    assert_eq!(parse_font_style(Some("1000"), true, false).weight, 700);
    assert_eq!(parse_font_style(Some("65536"), true, false).weight, 700);
    assert_eq!(parse_font_style(Some("-5"), false, false).weight, 400);
    // Tokens split only on space, '-' and '_' — tab is part of the token.
    assert_eq!(
        parse_font_style(Some("bold\titalic"), false, false).weight,
        400
    );
    assert_eq!(
        parse_font_style(Some("bold_light-italic"), false, false),
        FaceStyle {
            disabled: false,
            weight: 300,
            italic: true
        }
    );
    // slant is never set back to false by tokens.
    assert_eq!(
        parse_font_style(Some("oblique regular"), false, true).italic,
        true
    );
}

#[test]
fn font_locale_picks_first_cjk_primary_subtag() {
    assert_eq!(
        font_locale_for_fallback(["en-US", "zh-Hans-CN"], "en-US"),
        "zh-Hans-CN"
    );
    assert_eq!(
        font_locale_for_fallback(["ja-JP", "zh-Hans-CN"], "en-US"),
        "ja-JP"
    );
    assert_eq!(
        font_locale_for_fallback(["en-US", "de-DE"], "en-US"),
        "en-US"
    );
    assert_eq!(
        font_locale_for_fallback(Vec::<&str>::new(), "en-US"),
        "en-US"
    );
    assert_eq!(font_locale_for_fallback(["zh-Hans"], "en-US"), "zh-Hans");
    assert_eq!(
        font_locale_for_fallback(["kok-IN", "zho"], "en-US"),
        "en-US"
    );
    assert_eq!(
        font_locale_for_fallback(["", "-zh", "ZH-hant"], "en-US"),
        "ZH-hant"
    );
}

#[test]
fn theme_names_legacy_aliases() {
    assert!(theme_names_equal("light", "Gui Light"));
    assert!(theme_names_equal("dark", "Gui Dark"));
    assert!(theme_names_equal("LIGHT", " Gui Light "));
    assert!(theme_names_equal("gui light", "Gui Light"));
    assert!(theme_names_equal("", "   "));
    assert!(!theme_names_equal("light", "dark"));
    assert!(!theme_names_equal("Catppuccin Mocha", "Catppuccin Latte"));
    // Verified against .NET StringComparison.OrdinalIgnoreCase casing table:
    assert!(!theme_names_equal("ı", "I")); // dotless i does not fold into ASCII I
    assert!(!theme_names_equal("ſ", "S")); // long s does not fold into ASCII S
    assert!(!theme_names_equal("i", "İ"));
    assert!(theme_names_equal("ᾀ", "ᾈ")); // Greek ypogegrammeni pairs fold to titlecase
    assert!(theme_names_equal("ς", "Σ"));
}

#[test]
fn backdrop_choice_exhaustive_and_warnings() {
    assert_eq!(
        resolve_backdrop("mica", true, true, true),
        (Some(BackdropKind::Mica), None)
    );
    assert_eq!(
        resolve_backdrop("micaalt", true, true, true),
        (Some(BackdropKind::MicaAlt), None)
    );
    assert_eq!(
        resolve_backdrop("acrylic", true, true, true),
        (Some(BackdropKind::Acrylic), None)
    );
    let (kind, warning) = resolve_backdrop("mica", true, false, true);
    assert_eq!(kind, Some(BackdropKind::Acrylic));
    assert!(warning.unwrap().contains("not available"));

    assert_eq!(
        resolve_backdrop("acrylic", false, false, true),
        (Some(BackdropKind::Acrylic), None)
    );
    let (kind, warning) = resolve_backdrop("mica", false, false, true);
    assert_eq!(kind, Some(BackdropKind::Acrylic));
    assert!(warning.unwrap().contains("Windows 10"));
    assert_eq!(
        resolve_backdrop("acrylic", false, false, false),
        (None, None)
    );
    assert_eq!(resolve_backdrop("mica", true, false, false), (None, None));
}
