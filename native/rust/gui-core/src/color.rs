//! Pure color types, hex/named parsing and WCAG 2.0 contrast helpers.
//!
//! Mirrors `Gui.Core/Theme/Rgba.cs`, `Gui.Core/Theme/Contrast.cs`, `Rgb` from
//! `TerminalTheme.cs` and the color parsing helpers in `Config.cs` / `TerminalTheme.cs`.

/// Three-channel RGB color, laid out exactly like `GhosttyColorRgb` (3 bytes).
#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Hash)]
pub struct Rgb {
    pub r: u8,
    pub g: u8,
    pub b: u8,
}

impl Rgb {
    pub const fn new(r: u8, g: u8, b: u8) -> Self {
        Self { r, g, b }
    }

    pub const WHITE: Self = Self::new(255, 255, 255);
    pub const BLACK: Self = Self::new(0, 0, 0);

    pub fn to_hex(self) -> String {
        format!("#{:02x}{:02x}{:02x}", self.r, self.g, self.b)
    }
}

impl std::fmt::Display for Rgb {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "#{:02x}{:02x}{:02x}", self.r, self.g, self.b)
    }
}

/// One 8-bit-per-channel colour with alpha, matching C# `Rgba(A, R, G, B)` field order.
#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Hash)]
pub struct Rgba {
    pub a: u8,
    pub r: u8,
    pub g: u8,
    pub b: u8,
}

impl Rgba {
    pub const fn new(a: u8, r: u8, g: u8, b: u8) -> Self {
        Self { a, r, g, b }
    }

    pub const fn from_rgb(rgb: Rgb, a: u8) -> Self {
        Self {
            a,
            r: rgb.r,
            g: rgb.g,
            b: rgb.b,
        }
    }
}

/// A 256-bit mask of palette indices (`GhosttyColorPaletteMask` layout).
#[repr(C)]
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct ColorPaletteMask {
    pub bits: [u64; 4],
}

impl ColorPaletteMask {
    pub const fn new() -> Self {
        Self { bits: [0; 4] }
    }

    pub fn set(&mut self, index: usize) {
        debug_assert!(index < 256);
        self.bits[index >> 6] |= 1u64 << (index & 63);
    }

    pub fn is_set(&self, index: usize) -> bool {
        (self.bits[index >> 6] & (1u64 << (index & 63))) != 0
    }
}

/// Relative luminance of a colour, per WCAG 2.0 (sRGB, linearised).
pub fn luminance(color: Rgb) -> f64 {
    0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b)
}

fn channel(value: u8) -> f64 {
    let c = f64::from(value) / 255.0;
    if c <= 0.03928 {
        c / 12.92
    } else {
        ((c + 0.055) / 1.055).powf(2.4)
    }
}

/// The contrast ratio of two colours, 1 (identical) to 21 (black on white).
pub fn contrast_ratio(first: Rgb, second: Rgb) -> f64 {
    ratio_of(luminance(first), luminance(second))
}

fn ratio_of(first: f64, second: f64) -> f64 {
    (first.max(second) + 0.05) / (first.min(second) + 0.05)
}

/// Perceived luminance in 0..=1 as used by Ghostty's theme list (`0.299 R + 0.587 G + 0.114 B`).
pub fn perceived_luminance(color: Rgb) -> f64 {
    (0.299 * f64::from(color.r) + 0.587 * f64::from(color.g) + 0.114 * f64::from(color.b)) / 255.0
}

/// Returns the colour to draw text in so that it reaches `minimum` against `background`.
///
/// Port of `Contrast.Raise`: a qualifying colour is returned unchanged; otherwise it is
/// moved the smallest distance toward white or black that reaches the ratio. Values at
/// or below 1 mean "no minimum".
pub fn raise_contrast(foreground: Rgb, background: Rgb, minimum: f32) -> Rgb {
    if minimum <= 1.0 {
        return foreground;
    }
    let min_d = f64::from(minimum);
    let background_luminance = luminance(background);
    let foreground_luminance = luminance(foreground);
    if ratio_of(foreground_luminance, background_luminance) >= min_d {
        return foreground;
    }

    let lighter = min_d * (background_luminance + 0.05) - 0.05;
    let darker = (background_luminance + 0.05) / min_d - 0.05;

    let can_lighten = lighter <= 1.0;
    let can_darken = darker >= 0.0;

    let (lighten, target) = if can_lighten && can_darken {
        let light = lighter - foreground_luminance <= foreground_luminance - darker;
        (light, if light { lighter } else { darker })
    } else if can_lighten {
        (true, lighter)
    } else if can_darken {
        (false, darker)
    } else {
        return if ratio_of(1.0, background_luminance) >= ratio_of(0.0, background_luminance) {
            Rgb::WHITE
        } else {
            Rgb::BLACK
        };
    };

    let mut result = if lighten { Rgb::WHITE } else { Rgb::BLACK };
    let mut low = 0.0f64;
    let mut high = 1.0f64;
    for _ in 0..12 {
        let amount = (low + high) / 2.0;
        let candidate = blend(foreground, lighten, amount);
        let reached = if lighten {
            luminance(candidate) >= target
        } else {
            luminance(candidate) <= target
        };
        if reached {
            result = candidate;
            high = amount;
        } else {
            low = amount;
        }
    }
    result
}

fn blend(color: Rgb, to_white: bool, amount: f64) -> Rgb {
    let mix = |value: u8| -> u8 {
        let v = f64::from(value);
        let target = if to_white { 255.0 } else { 0.0 };
        round_to_even(v + (target - v) * amount).clamp(0.0, 255.0) as u8
    };
    Rgb::new(mix(color.r), mix(color.g), mix(color.b))
}

/// C# `Math.Round(double)` default: midpoint rounds to even.
fn round_to_even(x: f64) -> f64 {
    let r = x.round();
    if (x - x.trunc()).abs() == 0.5 && (r as i64) % 2 != 0 {
        r - 1.0
    } else {
        r
    }
}

/// C# `TerminalThemes.ParseColor`: `#RGB`, `#RRGGBB` or `#RRGGBBAA` (alpha ignored).
pub fn parse_hex_color(value: &str) -> Option<Rgb> {
    let text = value.trim();
    let bytes = text.as_bytes();
    if bytes.len() != 4 && bytes.len() != 7 && bytes.len() != 9 {
        return None;
    }
    if bytes[0] != b'#' {
        return None;
    }
    if bytes.len() == 4 {
        let r = hex_val(bytes[1])?;
        let g = hex_val(bytes[2])?;
        let b = hex_val(bytes[3])?;
        return Some(Rgb::new(r * 17, g * 17, b * 17));
    }
    let r = hex_pair(bytes[1], bytes[2])?;
    let g = hex_pair(bytes[3], bytes[4])?;
    let b = hex_pair(bytes[5], bytes[6])?;
    Some(Rgb::new(r, g, b))
}

fn hex_val(ch: u8) -> Option<u8> {
    match ch {
        b'0'..=b'9' => Some(ch - b'0'),
        b'a'..=b'f' => Some(ch - b'a' + 10),
        b'A'..=b'F' => Some(ch - b'A' + 10),
        _ => None,
    }
}

fn hex_pair(hi: u8, lo: u8) -> Option<u8> {
    Some(hex_val(hi)? * 16 + hex_val(lo)?)
}

/// C# `Config.TryParseColor`: `#RGB`/`#RRGGBB`/`#RRGGBBAA`, bare hex without `#` (3, 6 or 8
/// digits), or one of the named colors from C#'s table (case-insensitive).
pub fn parse_color(value: &str) -> Option<Rgb> {
    let text = value.trim();
    if text.starts_with('#') {
        return parse_hex_color(text);
    }
    if matches!(text.len(), 3 | 6 | 8) && text.bytes().all(|b| hex_val(b).is_some()) {
        return parse_hex_color(&format!("#{text}"));
    }
    named_color(text)
}

pub fn named_color(name: &str) -> Option<Rgb> {
    let lower = name.trim().to_ascii_lowercase();
    NAMED_COLORS
        .iter()
        .find(|(n, _)| *n == lower.as_str())
        .map(|(_, rgb)| *rgb)
}

/// The `NamedColors` table from `Config.cs` (keyed lowercase).
pub const NAMED_COLORS: &[(&str, Rgb)] = &[
    ("black", Rgb::new(0, 0, 0)),
    ("silver", Rgb::new(192, 192, 192)),
    ("gray", Rgb::new(128, 128, 128)),
    ("gray50", Rgb::new(127, 127, 127)),
    ("white", Rgb::new(255, 255, 255)),
    ("maroon", Rgb::new(128, 0, 0)),
    ("red", Rgb::new(255, 0, 0)),
    ("green", Rgb::new(0, 128, 0)),
    ("lime", Rgb::new(0, 255, 0)),
    ("olive", Rgb::new(128, 128, 0)),
    ("yellow", Rgb::new(255, 255, 0)),
    ("navy", Rgb::new(0, 0, 128)),
    ("blue", Rgb::new(0, 0, 255)),
    ("purple", Rgb::new(128, 0, 128)),
    ("magenta", Rgb::new(255, 0, 255)),
    ("fuchsia", Rgb::new(255, 0, 255)),
    ("teal", Rgb::new(0, 128, 128)),
    ("aqua", Rgb::new(0, 255, 255)),
    ("cyan", Rgb::new(0, 255, 255)),
    ("orange", Rgb::new(255, 165, 0)),
    ("pink", Rgb::new(255, 192, 203)),
    ("brown", Rgb::new(165, 42, 42)),
    ("gold", Rgb::new(255, 215, 0)),
    ("indigo", Rgb::new(75, 0, 130)),
    ("violet", Rgb::new(238, 130, 238)),
    ("darkgray", Rgb::new(169, 169, 169)),
    ("lightgray", Rgb::new(211, 211, 211)),
    ("whitesmoke", Rgb::new(245, 245, 245)),
    ("transparent", Rgb::new(0, 0, 0)),
];

/// ANSI names for indices 0..16 (`black`, `red`, ..., `bright-white`, plus `bright-black` etc.).
pub fn ansi_color_name(index: u8) -> Option<&'static str> {
    const NAMES: [&str; 16] = [
        "black",
        "red",
        "green",
        "yellow",
        "blue",
        "magenta",
        "cyan",
        "white",
        "bright-black",
        "bright-red",
        "bright-green",
        "bright-yellow",
        "bright-blue",
        "bright-magenta",
        "bright-cyan",
        "bright-white",
    ];
    NAMES.get(usize::from(index)).copied()
}

/// Pure-Rust fallback 256-color palette (ANSI 16 + xterm 6x6x6 cube + grayscale ramp).
pub fn default_palette_pure() -> [Rgb; 256] {
    let mut out = [Rgb::BLACK; 256];
    let base16 = [
        (0, 0, 0),
        (205, 0, 0),
        (0, 205, 0),
        (205, 205, 0),
        (0, 0, 238),
        (205, 0, 205),
        (0, 205, 205),
        (229, 229, 229),
        (127, 127, 127),
        (255, 0, 0),
        (0, 255, 0),
        (255, 255, 0),
        (92, 92, 255),
        (255, 0, 255),
        (0, 255, 255),
        (255, 255, 255),
    ];
    for (i, (r, g, b)) in base16.iter().enumerate() {
        out[i] = Rgb::new(*r, *g, *b);
    }
    const LEVELS: [u8; 6] = [0, 95, 135, 175, 215, 255];
    for r in 0..6 {
        for g in 0..6 {
            for b in 0..6 {
                out[16 + 36 * r + 6 * g + b] = Rgb::new(LEVELS[r], LEVELS[g], LEVELS[b]);
            }
        }
    }
    for i in 0..24 {
        let v = 8 + 10 * i as u8;
        out[232 + i] = Rgb::new(v, v, v);
    }
    out
}

#[cfg(feature = "vt")]
mod native {
    use super::{ColorPaletteMask, Rgb};

    extern "C" {
        pub fn ghostty_color_parse(value: *const u8, len: usize, out: *mut Rgb) -> i32;
        pub fn ghostty_color_parse_x11(name: *const u8, len: usize, out: *mut Rgb) -> i32;
        pub fn ghostty_color_palette_default(out: *mut Rgb);
        pub fn ghostty_color_palette_generate(
            base: *const Rgb,
            skip: *const ColorPaletteMask,
            bg: *const Rgb,
            fg: *const Rgb,
            harmonious: bool,
            out: *mut Rgb,
        );
        pub fn ghostty_color_luminance(color: *const Rgb) -> f64;
        pub fn ghostty_color_contrast(a: *const Rgb, b: *const Rgb) -> f64;
    }
}

/// Full Ghostty color syntax (X11 names, 3/6/9/12-digit hex, `rgb:`/`rgbi:`) via libghostty-vt.
#[cfg(feature = "vt")]
pub fn ghostty_parse_color(value: &str) -> Option<Rgb> {
    let mut out = Rgb::default();
    let rc = unsafe { native::ghostty_color_parse(value.as_ptr(), value.len(), &mut out) };
    if rc == 0 {
        Some(out)
    } else {
        None
    }
}

/// Parses an X11 color name via libghostty-vt.
#[cfg(feature = "vt")]
pub fn ghostty_parse_x11(name: &str) -> Option<Rgb> {
    let mut out = Rgb::default();
    let rc = unsafe { native::ghostty_color_parse_x11(name.as_ptr(), name.len(), &mut out) };
    if rc == 0 {
        Some(out)
    } else {
        None
    }
}

/// Ghostty's built-in default 256-color palette.
#[cfg(feature = "vt")]
pub fn palette_default() -> [Rgb; 256] {
    let mut out = [Rgb::BLACK; 256];
    unsafe { native::ghostty_color_palette_default(out.as_mut_ptr()) };
    out
}

/// Generates a 256-color palette from base colors, preserving `skip` entries from `base`.
#[cfg(feature = "vt")]
pub fn palette_generate(
    base: &[Rgb; 256],
    skip: Option<&ColorPaletteMask>,
    bg: Rgb,
    fg: Rgb,
    harmonious: bool,
) -> [Rgb; 256] {
    let mut out = [Rgb::BLACK; 256];
    let skip_ptr = skip.map_or(std::ptr::null(), |s| s as *const ColorPaletteMask);
    unsafe {
        native::ghostty_color_palette_generate(
            base.as_ptr(),
            skip_ptr,
            &bg,
            &fg,
            harmonious,
            out.as_mut_ptr(),
        )
    };
    out
}

/// W3C relative luminance via libghostty-vt (equals pure [`luminance`]).
#[cfg(feature = "vt")]
pub fn ghostty_luminance(color: Rgb) -> f64 {
    unsafe { native::ghostty_color_luminance(&color) }
}

/// WCAG contrast ratio via libghostty-vt (equals pure [`contrast_ratio`]).
#[cfg(feature = "vt")]
pub fn ghostty_contrast(a: Rgb, b: Rgb) -> f64 {
    unsafe { native::ghostty_color_contrast(&a, &b) }
}
