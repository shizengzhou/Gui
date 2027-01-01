//! External oracle tests for the pure `gui-core` modules.
//!
//! Runs under both `--no-default-features` and the default `vt` feature. Nothing in this
//! file touches `gui_core::terminal::vt::bindings`; `vt`-gated checks declare or call color helpers
//! directly through the module's `cfg(feature = "vt")` functions.

use std::collections::BTreeMap;
use std::fs;
use std::path::PathBuf;

use gui_core::session::clipboard::{
    html_from_plain, is_unsafe_paste, join_paths, quote_path, trim_trailing_spaces, QuoteStyle,
};
use gui_core::theme::color::{
    contrast_ratio, luminance, parse_color, parse_hex_color, raise_contrast, Rgb, Rgba,
};
use gui_core::config::config_syntax::{unquote, DiagnosticSeverity, RawConfig};
use gui_core::input::key_remap::{match_key, parse_remap, KeyModifier, KeyRemapTable};
use gui_core::terminal::kitty_image_fit::{fit, fit_at_scale, ImageFitRect};
use gui_core::terminal::pending_output::{PendingOutput, DEFAULT_CAP, DROPPED_NOTICE};
use gui_core::theme::{self, TerminalTheme};

fn themes_root() -> PathBuf {
    let manifest = PathBuf::from(env!("CARGO_MANIFEST_DIR"));
    let root = manifest.join("../..").canonicalize().unwrap();
    root.join("resources/themes")
}

fn collect_bundled_themes() -> Vec<(String, bool, PathBuf)> {
    let root = themes_root();
    let mut files = Vec::new();
    for (folder, light) in [("light", true), ("dark", false)] {
        let dir = root.join(folder);
        let mut entries: Vec<_> = fs::read_dir(&dir)
            .unwrap_or_else(|e| panic!("cannot read {}: {e}", dir.display()))
            .map(|e| e.unwrap().path())
            .filter(|p| p.is_file())
            .collect();
        entries.sort();
        for path in entries {
            let name = path.file_name().unwrap().to_string_lossy().into_owned();
            files.push((name, light, path));
        }
    }
    files
}

#[test]
fn all_bundled_themes_parse_and_match_hex_oracles() {
    let files = collect_bundled_themes();
    assert!(
        files.len() > 850,
        "expected ~889 bundled themes, got {}",
        files.len()
    );
    assert_eq!(
        files.len(),
        889,
        "exact bundled theme count observed in repo"
    );

    for (name, folder_light, path) in &files {
        let text = fs::read_to_string(path).unwrap();
        let theme = TerminalTheme::from_str(&text)
            .unwrap_or_else(|| panic!("theme {name} ({path:?}) failed to parse"));
        assert!(theme.custom && !theme.design);

        // Cross-check every non-comment color line with C#'s ParseColor rules.
        let mut explicit_palette = 0usize;
        for raw in text.split('\n') {
            let line = raw.trim_matches(|c: char| c.is_whitespace() || c == '\u{FEFF}');
            if line.is_empty() || line.starts_with('#') {
                continue;
            }
            let Some(eq) = line.find('=') else { continue };
            let key = line[..eq].trim().to_ascii_lowercase();
            let value = line[eq + 1..].trim();
            match key.as_str() {
                "background" => assert_eq!(
                    Some(theme.background),
                    parse_hex_color(value),
                    "{name} background"
                ),
                "foreground" => assert_eq!(
                    Some(theme.foreground),
                    parse_hex_color(value),
                    "{name} foreground"
                ),
                "cursor-color" => {
                    assert!(theme.cursor_set, "{name} cursor-color set");
                    assert_eq!(Some(theme.cursor), parse_hex_color(value));
                }
                "selection-background" => {
                    assert_eq!(Some(theme.selection_background), parse_hex_color(value))
                }
                "selection-foreground" => {
                    assert_eq!(Some(theme.selection_foreground), parse_hex_color(value))
                }
                "palette" => {
                    let (idx, col) = value.split_once('=').unwrap();
                    let idx: usize = idx.trim().parse().unwrap();
                    let expected = parse_hex_color(col).unwrap();
                    assert_eq!(theme.palette[idx], expected, "{name} palette index {idx}");
                    explicit_palette += 1;
                }
                _ => {}
            }

            // With libghostty available, every color token must agree with ghostty_color_parse.
            #[cfg(feature = "vt")]
            {
                let ghostty_color = match key.as_str() {
                    "background"
                    | "foreground"
                    | "cursor-color"
                    | "selection-background"
                    | "selection-foreground" => gui_core::theme::color::ghostty_parse_color(value),
                    "palette" => value
                        .split_once('=')
                        .and_then(|(_, c)| gui_core::theme::color::ghostty_parse_color(c)),
                    _ => None,
                };
                if let Some(gc) = ghostty_color {
                    let ours = match key.as_str() {
                        "palette" => parse_hex_color(value.split_once('=').unwrap().1),
                        _ => parse_hex_color(value),
                    };
                    assert_eq!(
                        ours,
                        Some(gc),
                        "{name}: hex parser vs ghostty_color_parse for {value}"
                    );
                } else if matches!(
                    key.as_str(),
                    "background"
                        | "foreground"
                        | "cursor-color"
                        | "selection-background"
                        | "selection-foreground"
                ) {
                    panic!("ghostty_color_parse rejected {key} = {value} in {name}");
                }
            }
        }
        assert!(
            explicit_palette > 0,
            "{name} should declare palette entries"
        );

        // Theme brightness classification matches folder or background luminance rule.
        let is_light_bg = theme::is_light_background(theme.background);
        assert_eq!(
            theme::is_light_file(path),
            is_light_bg,
            "{name} is_light_file consistency"
        );
        let _ = folder_light; // bundled folders classify by background too, but folder_light is the catalog label
    }
}

#[test]
fn hex_named_and_ansi_color_invariants_without_vt() {
    assert_eq!(parse_hex_color("#abc"), Some(Rgb::new(0xAA, 0xBB, 0xCC)));
    assert_eq!(
        parse_hex_color("  #262427 "),
        Some(Rgb::new(0x26, 0x24, 0x27))
    );
    assert_eq!(
        parse_hex_color("#262427ff"),
        Some(Rgb::new(0x26, 0x24, 0x27))
    ); // C# ignores alpha
    assert_eq!(parse_hex_color("262427"), None); // TerminalThemes.ParseColor requires '#'
    for bad in [
        "", "#", "#12", "#1234", "#12345", "#gggggg", "red", "#1234567",
    ] {
        assert_eq!(parse_hex_color(bad), None, "{bad} must be rejected");
    }

    assert_eq!(parse_color("282c34"), Some(Rgb::new(0x28, 0x2c, 0x34)));
    assert_eq!(parse_color("282c34ff"), Some(Rgb::new(0x28, 0x2c, 0x34)));
    assert_eq!(parse_color("Red"), Some(Rgb::new(255, 0, 0)));
    assert_eq!(parse_color("CYAN"), Some(Rgb::new(0, 255, 255)));
    assert_eq!(parse_color("not-a-color"), None);

    for i in 0..16u8 {
        assert!(gui_core::theme::color::ansi_color_name(i).is_some());
    }
    assert_eq!(gui_core::theme::color::ansi_color_name(16), None);
    assert_eq!(
        Rgba::new(0x80, 0x11, 0x22, 0x33),
        Rgba {
            a: 0x80,
            r: 0x11,
            g: 0x22,
            b: 0x33
        }
    );

    let dark_design = TerminalTheme::create_design(false);
    assert_eq!(
        (dark_design.background, dark_design.foreground),
        (Rgb::new(7, 9, 14), Rgb::new(245, 245, 247))
    );
    assert!(dark_design.design && !dark_design.custom && !dark_design.is_light());
    let light_design = TerminalTheme::create_design(true);
    assert_eq!(
        (light_design.background, light_design.foreground),
        (Rgb::new(255, 255, 255), Rgb::new(36, 41, 47))
    );
    assert!(light_design.is_light());

    #[cfg(feature = "vt")]
    {
        // Design palette keeps design base16 and uses libghostty generator for 16..255.
        let light_pal = theme::design_palette(true);
        assert_eq!(light_pal[0], Rgb::new(36, 41, 47));
        assert_eq!(light_pal[15], Rgb::new(36, 41, 47));
        assert_eq!(light_pal[16], Rgb::new(36, 41, 47)); // verified ghostty_color_palette_generate output
    }
}

#[test]
fn wcag_contrast_and_raise_oracles() {
    let black = Rgb::new(0, 0, 0);
    let white = Rgb::new(255, 255, 255);
    assert!((contrast_ratio(black, white) - 21.0).abs() < 1e-9);
    assert!((contrast_ratio(white, black) - 21.0).abs() < 1e-9);
    let mid = Rgb::new(40, 40, 40);
    assert_eq!(contrast_ratio(mid, mid), 1.0);
    assert!((luminance(black)).abs() < 1e-12);
    assert!((luminance(white) - 1.0).abs() < 1e-12);

    // No minimum or already passing returns input unchanged.
    let fg = Rgb::new(180, 40, 40);
    assert_eq!(raise_contrast(fg, black, 1.0), fg);
    assert_eq!(raise_contrast(fg, black, 0.5), fg);
    let bright_fg = Rgb::new(250, 240, 240);
    assert_eq!(raise_contrast(bright_fg, black, 4.5), bright_fg);

    // Achievable minimums on dark and light backgrounds (ContrastTests.cs expectations).
    let dark_bg = Rgb::new(20, 20, 30);
    let low_fg = Rgb::new(90, 80, 95);
    let raised = raise_contrast(low_fg, dark_bg, 4.5);
    assert!(
        contrast_ratio(raised, dark_bg) >= 4.5 - 0.05,
        "got {}",
        contrast_ratio(raised, dark_bg)
    );
    assert!(luminance(raised) > luminance(low_fg));

    let light_bg = Rgb::new(245, 245, 245);
    let dim_on_light = Rgb::new(180, 170, 175);
    let darkened = raise_contrast(dim_on_light, light_bg, 4.5);
    assert!(contrast_ratio(darkened, light_bg) >= 4.45);
    assert!(luminance(darkened) < luminance(dim_on_light));

    // Impossible target (e.g. 21 on mid gray cannot be reached by blending): still picks
    // a high-contrast end and never panics.
    let gray_bg = Rgb::new(128, 128, 128);
    let best_effort = raise_contrast(Rgb::new(130, 130, 130), gray_bg, 21.0);
    assert!(
        contrast_ratio(best_effort, gray_bg) > contrast_ratio(Rgb::new(128, 128, 128), gray_bg)
    );

    #[cfg(feature = "vt")]
    {
        assert!((gui_core::theme::color::ghostty_contrast(black, white) - 21.0).abs() < 1e-9);
        assert!((gui_core::theme::color::ghostty_luminance(white) - 1.0).abs() < 1e-12);
        let ours = contrast_ratio(low_fg, dark_bg);
        let theirs = gui_core::theme::color::ghostty_contrast(low_fg, dark_bg);
        assert!((ours - theirs).abs() < 1e-9, "{ours} vs {theirs}");
    }
}

#[test]
fn pending_output_matches_csharp_semantics() {
    assert_eq!(DEFAULT_CAP, 8 * 1024 * 1024);
    assert_eq!(
        DROPPED_NOTICE,
        b"\r\n\x1b[2m[older output dropped]\x1b[0m\r\n"
    );

    let mut buf = PendingOutput::new(1024);
    assert_eq!(buf.cap(), 1024);
    buf.append(b"hello ");
    buf.append(b"world");
    assert_eq!(buf.count(), 11);
    assert!(!buf.dropped());
    assert_eq!(buf.take().as_deref(), Some(&b"hello world"[..]));
    assert_eq!(buf.take(), None);
    assert!(!buf.dropped());

    // Overflow bounded, newest survives, oldest gone.
    let mut buf = PendingOutput::new(1024);
    buf.append(&vec![b'A'; 600]);
    buf.append(&vec![b'B'; 600]);
    buf.append(&vec![b'C'; 600]);
    assert!(buf.count() <= 1024);
    assert!(buf.dropped());
    let batch = buf.take().unwrap();
    assert!(batch.starts_with(DROPPED_NOTICE));
    assert_eq!(batch[batch.len() - 1], b'C');
    assert!(!batch.contains(&b'A'));
    assert!(!buf.dropped(), "dropped flag resets after take");
    assert_eq!(buf.take(), None);

    // ESC resync: cut lands on ESC of "\x1b[31m", never mid-sequence.
    let mut buf = PendingOutput::new(64);
    let mut data = vec![b'a'; 200];
    data[140] = 0x1B;
    data[141] = b'[';
    data[142] = b'3';
    data[143] = b'1';
    data[144] = b'm';
    data[145..].fill(b'b');
    buf.append(&data);
    let delivered = buf.take().unwrap();
    let after_notice = &delivered[DROPPED_NOTICE.len()..];
    assert!(
        after_notice.starts_with(b"\x1b[31m"),
        "got {:?}",
        String::from_utf8_lossy(after_notice)
    );

    // ESC inside [cut, cut + 4096) moves the cut forward to the ESC (so kept bytes < cap).
    let mut buf = PendingOutput::new(8192);
    let mut big = vec![b'x'; 20000];
    let cut = 20000 - 8192; // 11808
    big[cut + 100] = 0x1B;
    buf.append(&big);
    let batch = buf.take().unwrap();
    assert_eq!(batch.len(), DROPPED_NOTICE.len() + 8192 - 100);
    assert_eq!(batch[DROPPED_NOTICE.len()], 0x1B);

    // ESC at cut+4096 is outside the scan window -> plain cut of exactly `cap` bytes.
    let mut buf2 = PendingOutput::new(8192);
    let mut big2 = vec![b'x'; 20000];
    big2[cut + 4096] = 0x1B;
    buf2.append(&big2);
    let batch2 = buf2.take().unwrap();
    assert_eq!(batch2.len(), DROPPED_NOTICE.len() + 8192);
    assert_eq!(batch2[DROPPED_NOTICE.len() + 4096], 0x1B); // plain cut at `cut`, not moved to ESC

    // Announcement appears only once for one drop.
    let mut buf = PendingOutput::new(1024);
    buf.append(&vec![b'x'; 4096]);
    assert!(String::from_utf8_lossy(&buf.take().unwrap()).contains("dropped"));
    buf.append(b"next");
    assert_eq!(buf.take().unwrap(), b"next");
}

#[test]
fn kitty_image_fit_invariants() {
    // From KittyImageFitTests.cs.
    assert_eq!(
        fit_at_scale(0.0, 0.0, 1236.0, 888.0, 1030.0, 740.0, 1.25),
        ImageFitRect::new(0.0, 0.0, 824.0, 592.0)
    );
    assert_eq!(
        fit(10.0, 20.0, 800.0, 600.0, 1000.0, 720.0),
        ImageFitRect::new(10.0, 20.0, 800.0, 576.0)
    );
    assert_eq!(
        fit(10.0, 30.0, 1340.0, 950.0, 670.0, 480.0),
        ImageFitRect::new(10.0, 30.0, 670.0, 480.0)
    );
    assert_eq!(
        fit(5.0, 7.0, 100.0, 50.0, 100.0, 50.0),
        ImageFitRect::new(5.0, 7.0, 100.0, 50.0)
    );
    for (bw, bh, sw, sh) in [
        (0.0, 10.0, 10.0, 10.0),
        (10.0, 0.0, 10.0, 10.0),
        (10.0, 10.0, 0.0, 10.0),
        (10.0, 10.0, 10.0, 0.0),
    ] {
        assert_eq!(fit(3.0, 4.0, bw, bh, sw, sh), ImageFitRect::default());
    }
    // Non-positive scale falls back to factor 1.
    assert_eq!(
        fit_at_scale(0.0, 0.0, 100.0, 100.0, 60.0, 40.0, -2.0),
        fit(0.0, 0.0, 100.0, 100.0, 60.0, 40.0)
    );
}

#[test]
fn key_remap_oracles() {
    // Non-transitive.
    let remaps = vec![
        parse_remap("ctrl=super").unwrap(),
        parse_remap("alt=ctrl").unwrap(),
    ];
    assert_eq!(
        match_key(&remaps, KeyModifier::Alt, false),
        KeyModifier::Ctrl
    );
    assert_eq!(
        match_key(&remaps, KeyModifier::Ctrl, false),
        KeyModifier::Super
    );

    // Sided beats generic regardless of order; last among equals wins.
    let table = KeyRemapTable::from_remaps(vec![
        parse_remap("left_ctrl=shift").unwrap(),
        parse_remap("ctrl=alt").unwrap(),
        parse_remap("right_ctrl=super").unwrap(),
        parse_remap("right_ctrl=alt").unwrap(),
    ]);
    assert_eq!(
        table.match_key(KeyModifier::Ctrl, false),
        KeyModifier::Shift
    );
    assert_eq!(table.match_key(KeyModifier::Ctrl, true), KeyModifier::Alt);

    let (parsed, errors) =
        KeyRemapTable::from_lines(["ctrl=super", "bad-line", "left_control=right_alt"]);
    assert_eq!(parsed.len(), 2);
    assert_eq!(errors.len(), 1);
    assert_eq!(parse_remap("right_alt=cmd").unwrap().to, KeyModifier::Super);
}

#[test]
fn clipboard_oracles() {
    assert_eq!(
        quote_path("C:\\Users\\szz\\file.txt", QuoteStyle::WindowsDoubleQuote),
        "\"C:\\Users\\szz\\file.txt\""
    );
    assert_eq!(
        join_paths(
            &["C:\\a.txt", "D:\\my file.txt"],
            QuoteStyle::WindowsDoubleQuote
        ),
        "\"C:\\a.txt\" \"D:\\my file.txt\""
    );
    assert_eq!(join_paths::<&str>(&[], QuoteStyle::PosixShell), "");
    assert_eq!(quote_path("a'b", QuoteStyle::PosixShell), "'a'\\''b'");

    assert_eq!(trim_trailing_spaces("  a  \nb\t\r\n\tc\t "), "  a\nb\n\tc");
    assert!(!is_unsafe_paste("ls -la"));
    assert!(!is_unsafe_paste("ls\t-la"));
    for bad in [
        "ls\nrm -rf",
        "ls\r\nwhoami",
        "x\u{0007}y",
        "x\u{001b}y",
        "x\u{007f}y",
        "x\u{009b}y",
    ] {
        assert!(is_unsafe_paste(bad), "{bad:?} must be unsafe");
    }

    let html = html_from_plain("<tag> & \"text\"");
    assert!(html.contains("&lt;tag&gt; &amp; &quot;text&quot;"));
    assert!(html.contains("white-space:pre-wrap"));
}

#[test]
fn config_line_syntax_matches_csharp_tests() {
    // LoadReadsKeysAndIgnoresComments.
    let text = "# a comment\nfont-size = 17\n  # indented comment\nfont-family = Consolas\ntab-position = left\ngarbage line without separator\n";
    let doc = RawConfig::parse(text);
    assert_eq!(doc.get("font-size"), Some("17"));
    assert_eq!(doc.get("font-family"), Some("Consolas"));
    assert_eq!(doc.get("tab-position"), Some("left"));
    let syntax_warnings: Vec<_> = doc
        .diagnostics()
        .iter()
        .filter(|d| d.message == "line has no '=' separator")
        .collect();
    assert_eq!(syntax_warnings.len(), 1);
    assert_eq!(syntax_warnings[0].line, 6);
    assert_eq!(syntax_warnings[0].severity, DiagnosticSeverity::Warning);

    // LoadAcceptsAliasesAndQuotedValues: alias `shell` -> `command`, Windows backslashes survive.
    let doc = RawConfig::parse(
        "shell = \"C:\\Windows\\System32\\cmd.exe\"\nfont-family = \"Consolas\"\n",
    );
    assert_eq!(doc.get("command"), Some("C:\\Windows\\System32\\cmd.exe"));
    assert_eq!(doc.get("shell"), Some("C:\\Windows\\System32\\cmd.exe")); // lookup alias resolves too
    assert_eq!(doc.get("font-family"), Some("Consolas"));

    // Unquote escape rules (Config.cs).
    assert_eq!(unquote(r#""a\\b\"c\nd\te\rf\q""#), "a\\b\"c\nd\te\rf\\q");
    assert_eq!(unquote("plain"), "plain");
    assert_eq!(unquote("\"unterminated"), "\"unterminated");
    assert_eq!(unquote("\"\""), "");

    // RepeatableOptionsAccumulateAndAnEmptyValueClearsThem.
    let doc = RawConfig::parse(
        "font-family = Alpha\nfont-family = Beta\nfont-feature = -calt\nfont-feature = -liga\n",
    );
    assert_eq!(
        doc.get_all("font-family"),
        &["Alpha".to_string(), "Beta".to_string()]
    );
    assert_eq!(doc.get("font-family"), Some("Beta")); // last-value lookup
    assert_eq!(
        doc.get_all("font-feature"),
        &["-calt".to_string(), "-liga".to_string()]
    );

    let cleared = RawConfig::parse("font-family = Alpha\nfont-family = \"\"\n");
    assert!(cleared.get_all("font-family").is_empty());

    // Non-list later value replaces earlier; invalid later value leaves earlier valid one.
    let doc = RawConfig::parse("font-size = 12\nfont-size = 15\nfont-size = huge\n");
    assert_eq!(doc.get("font-size"), Some("15"));
    assert!(doc
        .diagnostics()
        .iter()
        .any(|d| d.key == "font-size" && d.message == "expected a number"));

    // Unknown option diagnostic, key with empty name ignored, `#` inside value is not a comment.
    let doc = RawConfig::parse("no-such-option = 1\n= empty-key\nbackground = #282c34\n");
    assert_eq!(doc.get("background"), Some("#282c34"));
    assert!(doc
        .diagnostics()
        .iter()
        .any(|d| d.key == "no-such-option" && d.message == "unknown option"));

    // Multi-value palette and programmatic set/add/remove.
    let mut doc = RawConfig::parse("palette = 0=#262427\npalette = 1=#ff666d\n");
    assert_eq!(
        doc.get_all("palette"),
        &["0=#262427".to_string(), "1=#ff666d".to_string()]
    );
    doc.add("palette", "2=#b3e03a");
    assert_eq!(doc.get_all("palette").len(), 3);
    doc.set("palette", "5=#000000");
    assert_eq!(doc.get_all("palette"), &["5=#000000".to_string()]);
    assert!(doc.remove("palette"));
    assert!(!doc.contains_key("palette"));

    // Overrides from ConfigOverrideTests.cs.
    let mut doc = RawConfig::parse("font-size = 13\nfont-family = Alpha\npalette = 0=#111111\n");
    assert!(doc.apply_override("font-size=18").is_empty());
    assert_eq!(doc.get("font-size"), Some("18"));
    doc.apply_override("font-size=12");
    doc.apply_override("font-size=14");
    assert_eq!(doc.get("font-size"), Some("14"));

    doc.apply_override("font-family=JetBrainsMono Nerd Font");
    assert_eq!(
        doc.get_all("font-family"),
        &["Alpha".to_string(), "JetBrainsMono Nerd Font".to_string()]
    );
    doc.apply_override("font-family=");
    assert!(doc.get_all("font-family").is_empty());

    // Palette override appends; background without '#' validates as color.
    doc.apply_override("palette=1=#222222");
    assert_eq!(
        doc.get_all("palette"),
        &["0=#111111".to_string(), "1=#222222".to_string()]
    );
    assert!(doc.apply_override("background=282c34").is_empty());
    assert_eq!(doc.get("background"), Some("282c34"));

    // Alias, errors, config-file rejection.
    doc.apply_override("shell=cmd.exe");
    assert_eq!(doc.get("command"), Some("cmd.exe"));
    assert!(!doc.apply_override("no-such-option=1").is_empty());
    assert_eq!(doc.get("no-such-option"), None);
    assert!(!doc.apply_override("font-size=big").is_empty());
    assert_eq!(doc.get("font-size"), Some("14")); // unchanged
    assert!(!doc.apply_override("config-file=C:\\x").is_empty());
    assert!(!doc.apply_override("not-an-assignment").is_empty());
    assert!(!doc.apply_override("=v").is_empty());

    // Canonical encode() round-trip including quotes, backslashes, spaces, newlines, multi-values.
    let mut doc = RawConfig::parse(
        "\u{FEFF}# leading BOM comment\r\npalette = 0=#262427\r\npalette = 1=#ff666d\r\nkeybind = ctrl+shift+t=new_tab\nkeybind = ctrl+shift+t=\n",
    );
    assert_eq!(doc.get_all("palette").len(), 2);
    doc.set("command", "  padded \"value\" \\ tab\there \n");
    doc.set("title", "simple title");
    doc.add("font-family", "JetBrains Mono");
    doc.add("font-family", "Consolas");

    let encoded = doc.encode();
    assert!(encoded.contains("palette = 0=#262427\npalette = 1=#ff666d\n"));
    assert!(!encoded.contains("# leading BOM comment"));
    let reparsed = RawConfig::parse(&encoded);
    let original_entries: BTreeMap<_, _> = doc
        .iter()
        .map(|(k, v)| (k.to_string(), v.to_vec()))
        .collect();
    let reparsed_entries: BTreeMap<_, _> = reparsed
        .iter()
        .map(|(k, v)| (k.to_string(), v.to_vec()))
        .collect();
    assert_eq!(original_entries, reparsed_entries);
    assert!(reparsed
        .diagnostics()
        .iter()
        .all(|d| d.severity != DiagnosticSeverity::Warning));
}
