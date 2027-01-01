//! Terminal theme model and Ghostty theme-file parser (`TerminalTheme.cs` / `TerminalThemes`).
//!
//! Pure hex/theme parsing works without libghostty (`--no-default-features`). With the
//! `vt` feature enabled, the 256-color palette uses `ghostty_color_palette_default` and
//! `ghostty_color_palette_generate` exactly like the C# implementation.

#[cfg(not(feature = "vt"))]
use crate::theme::color::default_palette_pure;
use crate::theme::color::parse_hex_color;
pub use crate::theme::color::{
    contrast_ratio, luminance, perceived_luminance, raise_contrast, ColorPaletteMask, Rgb, Rgba,
};

/// Resolved terminal palette (`TerminalTheme` in C#).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TerminalTheme {
    pub custom: bool,
    pub design: bool,
    pub background: Rgb,
    pub foreground: Rgb,
    pub cursor_set: bool,
    pub cursor: Rgb,
    pub selection_background_set: bool,
    pub selection_background: Rgb,
    pub selection_foreground_set: bool,
    pub selection_foreground: Rgb,
    pub palette: [Rgb; 256],
}

fn initial_palette() -> [Rgb; 256] {
    #[cfg(feature = "vt")]
    {
        crate::theme::color::palette_default()
    }
    #[cfg(not(feature = "vt"))]
    {
        default_palette_pure()
    }
}

impl Default for TerminalTheme {
    fn default() -> Self {
        Self {
            custom: false,
            design: false,
            background: Rgb::new(7, 9, 14),
            foreground: Rgb::new(245, 245, 247),
            cursor_set: false,
            cursor: Rgb::default(),
            selection_background_set: false,
            selection_background: Rgb::default(),
            selection_foreground_set: false,
            selection_foreground: Rgb::default(),
            palette: initial_palette(),
        }
    }
}

impl TerminalTheme {
    /// The built-in "Gui Light" or "Gui Dark" design theme's surface and text colors.
    pub fn create_design(light: bool) -> Self {
        let mut theme = if light {
            Self {
                background: Rgb::new(255, 255, 255),
                foreground: Rgb::new(36, 41, 47),
                ..Self::default()
            }
        } else {
            Self::default()
        };
        theme.design = true;
        theme.palette = design_palette(light);
        theme
    }

    /// Parses a Ghostty theme file's contents (`TerminalThemes.Load` parsing rules).
    ///
    /// Returns `None` when either `background` or `foreground` is missing/invalid.
    /// Leading UTF-8 BOMs are tolerated (all bundled themes carry one).
    pub fn from_str(text: &str) -> Option<Self> {
        let text = text.strip_prefix('\u{FEFF}').unwrap_or(text);
        let mut result = Self {
            custom: true,
            ..Self::default()
        };
        let mut base_colors = initial_palette();
        let mut skip = ColorPaletteMask::new();
        let mut have_background = false;
        let mut have_foreground = false;

        for raw_line in text.split('\n') {
            let line = raw_line.trim_matches(|c: char| c.is_whitespace() || c == '\u{FEFF}');
            if line.is_empty() || line.starts_with('#') {
                continue;
            }
            let Some(equals) = line.find('=') else {
                continue;
            };
            let key = line[..equals].trim().to_lowercase();
            let value = line[equals + 1..].trim();

            match key.as_str() {
                "background" => {
                    if let Some(bg) = parse_hex_color(value) {
                        result.background = bg;
                        have_background = true;
                    }
                }
                "foreground" => {
                    if let Some(fg) = parse_hex_color(value) {
                        result.foreground = fg;
                        have_foreground = true;
                    }
                }
                "cursor-color" => {
                    let parsed = parse_hex_color(value);
                    result.cursor_set = parsed.is_some();
                    result.cursor = parsed.unwrap_or_default();
                }
                "selection-background" => {
                    let parsed = parse_hex_color(value);
                    result.selection_background_set = parsed.is_some();
                    result.selection_background = parsed.unwrap_or_default();
                }
                "selection-foreground" => {
                    let parsed = parse_hex_color(value);
                    result.selection_foreground_set = parsed.is_some();
                    result.selection_foreground = parsed.unwrap_or_default();
                }
                "palette" => {
                    let Some(split) = value.find('=') else {
                        continue;
                    };
                    let index_text = value[..split].trim();
                    let Ok(index) = index_text.parse::<i32>() else {
                        continue;
                    };
                    if !(0..256).contains(&index) {
                        continue;
                    }
                    if let Some(color) = parse_hex_color(&value[split + 1..]) {
                        base_colors[index as usize] = color;
                        skip.set(index as usize);
                    }
                }
                _ => {}
            }
        }

        if !have_background || !have_foreground {
            return None;
        }

        result.palette =
            generate_theme_palette(&base_colors, &skip, result.background, result.foreground);
        Some(result)
    }

    /// Reads and parses a theme file from disk. Unreadable/invalid files yield `None`.
    pub fn from_file(path: impl AsRef<std::path::Path>) -> Option<Self> {
        let bytes = std::fs::read(path).ok()?;
        let text = String::from_utf8(bytes).ok()?;
        Self::from_str(&text)
    }

    pub fn is_light(&self) -> bool {
        is_light_background(self.background)
    }
}

fn generate_theme_palette(
    base: &[Rgb; 256],
    skip: &ColorPaletteMask,
    bg: Rgb,
    fg: Rgb,
) -> [Rgb; 256] {
    #[cfg(feature = "vt")]
    {
        crate::theme::color::palette_generate(base, Some(skip), bg, fg, false)
    }
    #[cfg(not(feature = "vt"))]
    {
        // Pure fallback: keep base16 and skipped slots, derive a simple cube/ramp from bg/fg.
        let mut out = *base;
        for idx in 16..256usize {
            if skip.is_set(idx) {
                continue;
            }
            let t = (idx - 16) as f32 / 239.0;
            let channel = |a: u8, b: u8| -> u8 {
                (f32::from(a) + (f32::from(b) - f32::from(a)) * t)
                    .round()
                    .clamp(0.0, 255.0) as u8
            };
            out[idx] = if idx < 232 {
                Rgb::new(
                    channel(bg.r, fg.r),
                    channel(bg.g, fg.g),
                    channel(bg.b, fg.b),
                )
            } else {
                let v = 8 + 10 * (idx - 232) as u8;
                Rgb::new(v, v, v)
            };
        }
        out
    }
}

/// The 256-color design palette (C# `TerminalThemes.DesignPalette`).
/// Without `vt`, uses a deterministic pure-Rust fallback for 16..255.
pub fn design_palette(light: bool) -> [Rgb; 256] {
    #[cfg(feature = "vt")]
    {
        if !light {
            return crate::theme::color::palette_default();
        }
        let mut source = crate::theme::color::palette_default();
        let light_base = light_base_colors();
        source[..16].copy_from_slice(&light_base);
        crate::theme::color::palette_generate(
            &source,
            None,
            Rgb::new(255, 255, 255),
            Rgb::new(36, 41, 47),
            false,
        )
    }
    #[cfg(not(feature = "vt"))]
    {
        let mut pal = default_palette_pure();
        if light {
            pal[..16].copy_from_slice(&light_base_colors());
        }
        pal
    }
}

fn light_base_colors() -> [Rgb; 16] {
    [
        Rgb::new(36, 41, 47),
        Rgb::new(207, 34, 46),
        Rgb::new(17, 99, 41),
        Rgb::new(154, 103, 0),
        Rgb::new(9, 105, 218),
        Rgb::new(130, 80, 223),
        Rgb::new(27, 124, 131),
        Rgb::new(110, 119, 129),
        Rgb::new(87, 96, 106),
        Rgb::new(168, 25, 35),
        Rgb::new(26, 127, 55),
        Rgb::new(191, 135, 0),
        Rgb::new(33, 139, 255),
        Rgb::new(164, 117, 249),
        Rgb::new(49, 146, 170),
        Rgb::new(36, 41, 47),
    ]
}

/// C# `TerminalThemes.ParseColor`: `#RGB` / `#RRGGBB` / `#RRGGBBAA` only.
pub fn parse_color(value: &str) -> Option<Rgb> {
    parse_hex_color(value)
}

/// Whether a background reads as light (`perceived luminance > 0.5`, Ghostty's rule).
pub fn is_light_background(background: Rgb) -> bool {
    perceived_luminance(background) > 0.5
}

/// Classifies a theme file's brightness from its `background` line (`TerminalThemes.IsLightFile`).
pub fn is_light_file(path: impl AsRef<std::path::Path>) -> bool {
    let Ok(bytes) = std::fs::read(path) else {
        return false;
    };
    let Ok(text) = String::from_utf8(bytes) else {
        return false;
    };
    for raw in text.split('\n') {
        let line = raw.trim_matches(|c: char| c.is_whitespace() || c == '\u{FEFF}');
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let Some(equals) = line.find('=') else {
            continue;
        };
        if !line[..equals].trim().eq_ignore_ascii_case("background") {
            continue;
        }
        return match parse_hex_color(line[equals + 1..].trim()) {
            Some(bg) => is_light_background(bg),
            None => false,
        };
    }
    false
}

/// C# `ValidName` check for theme file names.
pub fn valid_theme_name(name: &str) -> bool {
    !name.is_empty()
        && !name.contains("..")
        && !name
            .chars()
            .any(|c| matches!(c, '\\' | '/' | ':' | '*' | '?' | '"' | '<' | '>' | '|'))
}

// Convenience re-export under `vt` so theme callers can find Ghostty color parsing too.
#[cfg(feature = "vt")]
pub use crate::theme::color::{ghostty_parse_color, palette_default as ghostty_palette_default};
