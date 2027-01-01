//! Design tokens and colour maths (`Gui.Core/Theme/ThemeTokens.cs`, `Contrast.cs`).
//! Mirrors the C# token evaluation used by the macOS Swift front end.

use crate::theme::color::{Rgb, Rgba};

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct ThemeState {
    pub light: bool,
    pub window_light: bool,
    pub custom: bool,
    pub design: bool,
    pub background: Rgb,
    pub foreground: Rgb,
    pub accent_normal: Rgb,
    pub accent_bright: Rgb,
}

impl ThemeState {
    pub fn rgba(a: u8, r: u8, g: u8, b: u8) -> Rgba {
        Rgba::new(a, r, g, b)
    }

    pub fn perceived_luminance(color: Rgb) -> f64 {
        0.299 * (f64::from(color.r) / 255.0)
            + 0.587 * (f64::from(color.g) / 255.0)
            + 0.114 * (f64::from(color.b) / 255.0)
    }

    fn blend_byte(a: u8, b: u8, t: f64) -> u8 {
        let value = f64::from(a) + (f64::from(b) - f64::from(a)) * t;
        (value + 0.5) as u8
    }

    pub fn mix_rgb(from: Rgb, to: Rgb, amount: f64) -> Rgb {
        Rgb::new(
            Self::blend_byte(from.r, to.r, amount),
            Self::blend_byte(from.g, to.g, amount),
            Self::blend_byte(from.b, to.b, amount),
        )
    }

    pub fn tone(&self, amount: f64) -> Rgb {
        let pole = if self.light { Rgb::BLACK } else { Rgb::WHITE };
        Self::mix_rgb(self.background, pole, amount)
    }

    pub fn tint(alpha: u8, color: Rgb) -> Rgba {
        Rgba::new(alpha, color.r, color.g, color.b)
    }

    pub fn over(top: Rgba, bottom: Rgba) -> Rgba {
        let alpha = f64::from(top.a) / 255.0;
        let blend = |over: u8, under: u8| -> u8 {
            (f64::from(under) + (f64::from(over) - f64::from(under)) * alpha + 0.5) as u8
        };
        Rgba::new(
            255,
            blend(top.r, bottom.r),
            blend(top.g, bottom.g),
            blend(top.b, bottom.b),
        )
    }

    fn wash(&self, bottom: Rgba, amount: f64) -> Rgba {
        let pole = if self.light { Rgb::BLACK } else { Rgb::WHITE };
        Self::over(Self::tint((amount * 255.0 + 0.5) as u8, pole), bottom)
    }

    pub fn window_mica(&self) -> Rgba {
        if self.custom {
            Self::tint(255, self.tone(if self.light { 0.06 } else { 0.18 }))
        } else if self.light {
            Rgba::new(255, 241, 244, 250)
        } else {
            Rgba::new(255, 45, 50, 67)
        }
    }

    pub fn scrim(&self) -> Rgba {
        if self.custom {
            let wash = if self.light {
                Self::mix_rgb(self.background, Rgb::WHITE, 0.04)
            } else {
                self.tone(0.06)
            };
            Self::tint(if self.light { 0x8C } else { 0x4D }, wash)
        } else if self.light {
            Rgba::new(0x8C, 249, 250, 253)
        } else {
            Rgba::new(0x4D, 20, 23, 31)
        }
    }

    pub fn content_bg(&self) -> Rgba {
        if self.custom {
            Self::over(self.scrim(), self.window_mica())
        } else if self.light {
            Rgba::new(255, 245, 247, 252)
        } else {
            Rgba::new(255, 37, 42, 56)
        }
    }

    pub fn term_surface_rgb(&self) -> Rgb {
        if self.custom || self.design {
            self.background
        } else if self.light {
            Rgb::WHITE
        } else {
            Rgb::new(7, 9, 14)
        }
    }

    pub fn term_surface_bg(&self) -> Rgba {
        let rgb = self.term_surface_rgb();
        Rgba::new(255, rgb.r, rgb.g, rgb.b)
    }

    pub fn stroke(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.light { 0x17 } else { 0x1A }, self.foreground)
        } else if self.light {
            Rgba::new(0x17, 0, 0, 0)
        } else {
            Rgba::new(0x1A, 255, 255, 255)
        }
    }

    pub fn stroke_strong(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.light { 0x29 } else { 0x2C }, self.foreground)
        } else if self.light {
            Rgba::new(0x29, 0, 0, 0)
        } else {
            Rgba::new(0x2C, 255, 255, 255)
        }
    }

    pub fn pane_stroke(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.light { 0x17 } else { 0x12 }, self.foreground)
        } else if self.light {
            Rgba::new(0x17, 0, 0, 0)
        } else {
            Rgba::new(0x12, 255, 255, 255)
        }
    }

    pub fn pane_stroke_hover(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.light { 0x29 } else { 0x2C }, self.foreground)
        } else if self.light {
            Rgba::new(0x29, 0, 0, 0)
        } else {
            Rgba::new(0x2C, 255, 255, 255)
        }
    }

    pub fn panel_stroke(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.light { 0x17 } else { 0x1A }, self.foreground)
        } else {
            let alpha = if self.light { 0x17 } else { 0x1A };
            let color = if self.light { Rgb::BLACK } else { Rgb::WHITE };
            Self::tint(alpha, color)
        }
    }

    pub fn text_strong_for(&self, light_theme: bool) -> Rgba {
        if self.custom {
            Self::tint(255, self.foreground)
        } else if light_theme {
            Rgba::new(255, 27, 28, 32)
        } else {
            Rgba::new(255, 245, 245, 247)
        }
    }

    pub fn text_body_for(&self, light_theme: bool) -> Rgba {
        if self.custom {
            Self::tint(if light_theme { 0xA8 } else { 0xAD }, self.foreground)
        } else if light_theme {
            Rgba::new(0xA8, 0, 0, 0)
        } else {
            Rgba::new(0xAD, 255, 255, 255)
        }
    }

    pub fn text_faint_for(&self, light_theme: bool) -> Rgba {
        if self.custom {
            Self::tint(if light_theme { 0x94 } else { 0x80 }, self.foreground)
        } else if light_theme {
            Rgba::new(0x94, 0, 0, 0)
        } else {
            Rgba::new(0x80, 255, 255, 255)
        }
    }

    pub fn chip_hover_for(&self, light_theme: bool) -> Rgba {
        if self.custom {
            Self::tint(if light_theme { 0x14 } else { 0x1A }, self.foreground)
        } else if light_theme {
            Rgba::new(0x14, 0, 0, 0)
        } else {
            Rgba::new(0x1A, 255, 255, 255)
        }
    }

    pub fn text_strong(&self) -> Rgba {
        self.text_strong_for(self.light)
    }
    pub fn text_body(&self) -> Rgba {
        self.text_body_for(self.light)
    }
    pub fn text_faint(&self) -> Rgba {
        self.text_faint_for(self.light)
    }

    pub fn chrome_text_strong(&self) -> Rgba {
        self.text_strong_for(self.window_light)
    }
    pub fn chrome_text_body(&self) -> Rgba {
        self.text_body_for(self.window_light)
    }
    pub fn chrome_chip_hover(&self) -> Rgba {
        self.chip_hover_for(self.window_light)
    }

    pub fn chrome_close_button_hover(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.window_light { 0x1A } else { 0x24 }, self.foreground)
        } else if self.window_light {
            Rgba::new(0x1A, 0, 0, 0)
        } else {
            Rgba::new(0x24, 255, 255, 255)
        }
    }

    pub fn chrome_stroke(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.window_light { 0x17 } else { 0x1A }, self.foreground)
        } else if self.window_light {
            Rgba::new(0x17, 0, 0, 0)
        } else {
            Rgba::new(0x1A, 255, 255, 255)
        }
    }

    fn neutral_strong(light_theme: bool) -> Rgba {
        if light_theme {
            Rgba::new(255, 27, 28, 32)
        } else {
            Rgba::new(255, 245, 245, 247)
        }
    }
    fn neutral_body(light_theme: bool) -> Rgba {
        if light_theme {
            Rgba::new(0xA8, 0, 0, 0)
        } else {
            Rgba::new(0xAD, 255, 255, 255)
        }
    }
    fn neutral_faint(light_theme: bool) -> Rgba {
        if light_theme {
            Rgba::new(0x94, 0, 0, 0)
        } else {
            Rgba::new(0x80, 255, 255, 255)
        }
    }

    pub fn chrome_icon_strong(&self) -> Rgba {
        Self::neutral_strong(self.window_light)
    }
    pub fn chrome_icon_body(&self) -> Rgba {
        Self::neutral_body(self.window_light)
    }
    pub fn chrome_icon_faint(&self) -> Rgba {
        Self::neutral_faint(self.window_light)
    }
    pub fn pane_icon_strong(&self) -> Rgba {
        Self::neutral_strong(self.light)
    }
    pub fn pane_icon_faint(&self) -> Rgba {
        Self::neutral_faint(self.light)
    }

    pub fn chrome_header_fill(&self) -> Rgba {
        if self.window_light == self.light {
            return Rgba::new(0, 0, 0, 0);
        }
        if self.window_light {
            Rgba::new(255, 245, 247, 252)
        } else {
            Rgba::new(255, 37, 41, 52)
        }
    }

    pub fn accent_rgb(&self) -> Rgb {
        let normal = self.accent_normal;
        let bright = self.accent_bright;
        let background = Self::perceived_luminance(self.background);
        let normal_distance = (Self::perceived_luminance(normal) - background).abs();
        let bright_distance = (Self::perceived_luminance(bright) - background).abs();
        if normal_distance >= bright_distance {
            normal
        } else {
            bright
        }
    }

    pub fn accent(&self) -> Rgba {
        if self.custom {
            Self::tint(255, self.accent_rgb())
        } else if self.light {
            Rgba::new(255, 0, 95, 184)
        } else {
            Rgba::new(255, 96, 205, 255)
        }
    }

    pub fn accent_soft(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.light { 0x1A } else { 0x21 }, self.accent_rgb())
        } else if self.light {
            Rgba::new(0x1A, 0, 95, 184)
        } else {
            Rgba::new(0x21, 96, 205, 255)
        }
    }

    pub fn accent_stroke(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.light { 0x3D } else { 0x4D }, self.accent_rgb())
        } else if self.light {
            Rgba::new(0x3D, 0, 95, 184)
        } else {
            Rgba::new(0x4D, 96, 205, 255)
        }
    }

    pub fn warning(&self) -> Rgba {
        Rgba::new(255, 0x9D, 0x5D, 0x00)
    }

    pub fn program_status_color(&self, state: i32) -> Rgba {
        match state {
            1 => self.accent(),
            3 => Rgba::new(255, 0xC2, 0x7C, 0x0E),
            4 => Rgba::new(255, 0xC4, 0x2B, 0x1C),
            2 => Rgba::new(255, 0x0F, 0x7B, 0x0F),
            _ => self.text_faint(),
        }
    }

    pub fn chip_hover(&self) -> Rgba {
        self.chip_hover_for(self.light)
    }

    pub fn settings_card_fill(&self) -> Rgba {
        self.wash(self.term_surface_bg(), if self.light { 0.03 } else { 0.05 })
    }

    pub fn settings_field_fill(&self) -> Rgba {
        self.wash(
            self.settings_card_fill(),
            if self.light { 0.04 } else { 0.06 },
        )
    }

    pub fn settings_field_hover(&self) -> Rgba {
        self.wash(
            self.settings_field_fill(),
            if self.light { 0.04 } else { 0.06 },
        )
    }

    pub fn settings_rail_field_fill(&self) -> Rgba {
        self.wash(self.content_bg(), if self.light { 0.05 } else { 0.08 })
    }

    pub fn settings_rail_field_hover(&self) -> Rgba {
        self.wash(
            self.settings_rail_field_fill(),
            if self.light { 0.05 } else { 0.06 },
        )
    }

    pub fn card_hover(&self) -> Rgba {
        Self::over(self.chip_hover(), self.settings_card_fill())
    }

    pub fn close_button_hover(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.light { 0x1A } else { 0x24 }, self.foreground)
        } else if self.light {
            Rgba::new(0x1A, 0, 0, 0)
        } else {
            Rgba::new(0x24, 255, 255, 255)
        }
    }

    pub fn close_hover(&self) -> Rgba {
        Rgba::new(255, 0xE8, 0x11, 0x23)
    }

    pub fn danger(&self) -> Rgba {
        Rgba::new(255, 0xC4, 0x2B, 0x1C)
    }

    pub fn caption_hover(&self) -> Rgba {
        if self.custom {
            Self::tint(if self.window_light { 0x1A } else { 0x17 }, self.foreground)
        } else if self.window_light {
            Rgba::new(0x1A, 0, 0, 0)
        } else {
            Rgba::new(0x17, 255, 255, 255)
        }
    }

    pub fn palette_bg(&self) -> Rgba {
        if self.custom {
            Self::tint(
                if self.light { 247 } else { 245 },
                self.tone(if self.light { 0.02 } else { 0.11 }),
            )
        } else if self.light {
            Rgba::new(247, 252, 252, 254)
        } else {
            Rgba::new(245, 32, 33, 38)
        }
    }

    pub fn palette_tint(&self) -> Rgba {
        if self.custom {
            Self::tint(255, self.tone(if self.light { 0.02 } else { 0.11 }))
        } else if self.light {
            Rgba::new(255, 252, 252, 254)
        } else {
            Rgba::new(255, 32, 33, 38)
        }
    }

    pub fn palette_tint_opacity(&self) -> f64 {
        0.5
    }

    pub fn eval_rgba(&self, token: i32, arg_int: i32) -> Rgba {
        match token {
            0 => self.window_mica(),
            1 => self.scrim(),
            2 => self.content_bg(),
            4 => self.term_surface_bg(),
            5 => self.stroke(),
            6 => self.stroke_strong(),
            7 => self.pane_stroke(),
            8 => self.pane_stroke_hover(),
            9 => self.panel_stroke(),
            10 => self.text_strong_for(arg_int != 0),
            11 => self.text_body_for(arg_int != 0),
            12 => self.text_faint_for(arg_int != 0),
            13 => self.chip_hover_for(arg_int != 0),
            14 => self.text_strong(),
            15 => self.text_body(),
            16 => self.text_faint(),
            17 => self.chip_hover(),
            18 => self.chrome_text_strong(),
            19 => self.chrome_text_body(),
            20 => self.chrome_chip_hover(),
            21 => self.chrome_close_button_hover(),
            22 => self.chrome_stroke(),
            23 => self.chrome_icon_strong(),
            24 => self.chrome_icon_body(),
            25 => self.chrome_icon_faint(),
            26 => self.pane_icon_strong(),
            27 => self.pane_icon_faint(),
            28 => self.chrome_header_fill(),
            30 => self.accent(),
            31 => self.accent_soft(),
            32 => self.accent_stroke(),
            33 => self.warning(),
            34 => self.program_status_color(arg_int),
            35 => self.settings_card_fill(),
            36 => self.settings_field_fill(),
            37 => self.settings_field_hover(),
            38 => self.settings_rail_field_fill(),
            39 => self.settings_rail_field_hover(),
            40 => self.card_hover(),
            41 => self.palette_bg(),
            42 => self.close_button_hover(),
            43 => self.close_hover(),
            44 => self.danger(),
            45 => self.caption_hover(),
            46 => self.palette_tint(),
            _ => Rgba::default(),
        }
    }

    pub fn eval_rgb(&self, token: i32, arg_double: f64) -> Rgb {
        match token {
            3 => self.term_surface_rgb(),
            29 => self.accent_rgb(),
            47 => self.tone(arg_double),
            _ => Rgb::default(),
        }
    }
}
