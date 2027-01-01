use crate::{copy_out, invalid_arg, run_api, text, STATUS_INVALID_ARG};
use gui_core::session::clipboard::{self, QuoteStyle};
use gui_core::theme::color::{self, Rgb};
use gui_core::input::key_remap::{match_key, KeyModifier};
use gui_core::terminal::kitty_image_fit::fit_at_scale;

#[repr(C)]
pub struct GuiFitRect {
    pub x: f32,
    pub y: f32,
    pub width: f32,
    pub height: f32,
}

fn unpack_rgb(value: u32) -> Rgb {
    Rgb::new(
        ((value >> 16) & 0xFF) as u8,
        ((value >> 8) & 0xFF) as u8,
        (value & 0xFF) as u8,
    )
}

fn pack_rgb(value: Rgb) -> u32 {
    ((value.r as u32) << 16) | ((value.g as u32) << 8) | value.b as u32
}

#[no_mangle]
pub extern "C" fn gui_contrast_raise(
    fg_rgb: u32,
    bg_rgb: u32,
    minimum: f32,
    out_fg_rgb: *mut u32,
) -> i32 {
    run_api(|| unsafe {
        if out_fg_rgb.is_null() {
            return Err(invalid_arg("out_fg_rgb is null"));
        }
        let result = color::raise_contrast(unpack_rgb(fg_rgb), unpack_rgb(bg_rgb), minimum);
        *out_fg_rgb = pack_rgb(result);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_contrast_ratio(fg_rgb: u32, bg_rgb: u32, out_ratio: *mut f64) -> i32 {
    run_api(|| unsafe {
        if out_ratio.is_null() {
            return Err(invalid_arg("out_ratio is null"));
        }
        *out_ratio = color::contrast_ratio(unpack_rgb(fg_rgb), unpack_rgb(bg_rgb));
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_kitty_image_fit(
    box_x: f32,
    box_y: f32,
    box_w: f32,
    box_h: f32,
    src_w: f32,
    src_h: f32,
    scale: f32,
    out_rect: *mut GuiFitRect,
) -> i32 {
    run_api(|| unsafe {
        if out_rect.is_null() {
            return Err(invalid_arg("out_rect is null"));
        }
        let fitted = fit_at_scale(box_x, box_y, box_w, box_h, src_w, src_h, scale);
        *out_rect = GuiFitRect {
            x: fitted.x,
            y: fitted.y,
            width: fitted.width,
            height: fitted.height,
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_key_remap_match(
    rules: *const u8,
    rules_len: usize,
    from_modifier: i32,
    right: i32,
    out_modifier: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_modifier.is_null() {
            return Err(invalid_arg("out_modifier is null"));
        }
        let from = match from_modifier {
            0 => KeyModifier::Ctrl,
            1 => KeyModifier::Alt,
            2 => KeyModifier::Shift,
            3 => KeyModifier::Super,
            _ => return Err(invalid_arg("from_modifier must be 0..=3")),
        };
        let input = text(rules, rules_len)?;
        let entries: Vec<&str> = input
            .lines()
            .map(str::trim)
            .filter(|l| !l.is_empty())
            .collect();
        let mut remaps = Vec::new();
        for line in &entries {
            if let Ok(remap) = gui_core::input::key_remap::KeyRemap::parse(line) {
                remaps.push(remap);
            }
        }
        let result = match_key(&remaps, from, right != 0);
        *out_modifier = match result {
            KeyModifier::Ctrl => 0,
            KeyModifier::Alt => 1,
            KeyModifier::Shift => 2,
            KeyModifier::Super => 3,
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_clipboard_html_from_plain(
    input: *const u8,
    len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let value = clipboard::html_from_plain(text(input, len)?);
        copy_out(value.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_clipboard_trim_trailing_spaces(
    input: *const u8,
    len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let value = clipboard::trim_trailing_spaces(text(input, len)?);
        copy_out(value.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_clipboard_is_unsafe_paste(
    input: *const u8,
    len: usize,
    out_unsafe: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_unsafe.is_null() {
            return Err(invalid_arg("out_unsafe is null"));
        }
        *out_unsafe = if clipboard::is_unsafe_paste(text(input, len)?) {
            1
        } else {
            0
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_clipboard_quote_path(
    input: *const u8,
    path_len: usize,
    style: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let quote_style = match style {
            0 => QuoteStyle::PosixShell,
            1 => QuoteStyle::WindowsDoubleQuote,
            _ => {
                return Err((
                    STATUS_INVALID_ARG,
                    "style must be 0 (posix) or 1 (windows)".into(),
                ))
            }
        };
        let value = clipboard::quote_path(text(input, path_len)?, quote_style);
        copy_out(value.as_bytes(), dst, cap, out_len)
    })
}
