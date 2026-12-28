//! C ABI for wave-3 Text & Theme pure rules (`gui_core_text_theme.h`).

use crate::{
    copy_out, invalid_arg, run_api, text, ApiResult, STATUS_BUFFER_TOO_SMALL, STATUS_EMPTY,
};
use gui_core::text_theme::{text_rules, theme_rules};

/// UTF-8 byte slice passed by value in an array (e.g. font fallback language list).
#[repr(C)]
pub struct GuiTextSlice {
    pub data: *const u8,
    pub len: usize,
}

unsafe fn u16_slice<'a>(ptr: *const u16, len: usize) -> Result<&'a [u16], (i32, String)> {
    if len == 0 {
        return Ok(&[]);
    }
    if ptr.is_null() {
        return Err(invalid_arg("non-empty UTF-16 buffer has null pointer"));
    }
    Ok(std::slice::from_raw_parts(ptr, len))
}

unsafe fn copy_u16_out(value: &[u16], dst: *mut u16, cap: usize, out_len: *mut usize) -> ApiResult {
    if out_len.is_null() {
        return Err(invalid_arg("out_len is null"));
    }
    *out_len = value.len();
    if dst.is_null() {
        return Ok(());
    }
    if cap < value.len() {
        return Err((
            STATUS_BUFFER_TOO_SMALL,
            "UTF-16 buffer too small".to_owned(),
        ));
    }
    if !value.is_empty() {
        std::ptr::copy_nonoverlapping(value.as_ptr(), dst, value.len());
    }
    Ok(())
}

#[no_mangle]
pub extern "C" fn gui_text_surrogates_join(
    units: *const u16,
    units_len: usize,
    pending: u16,
    out_pending: *mut u16,
    dst: *mut u16,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out_pending.is_null() {
            return Err(invalid_arg("out_pending is null"));
        }
        let input = u16_slice(units, units_len)?;
        let mut next_pending = pending;
        let joined = text_rules::join_surrogates_utf16(input, &mut next_pending);
        *out_pending = next_pending;
        copy_u16_out(&joined, dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_text_emoji_asks(
    text_ptr: *const u8,
    text_len: usize,
    out_asks: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_asks.is_null() {
            return Err(invalid_arg("out_asks is null"));
        }
        *out_asks = if text_rules::asks_emoji_presentation(text(text_ptr, text_len)?) {
            1
        } else {
            0
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_text_wide_is_wide(
    units: *const u16,
    units_len: usize,
    out_wide: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_wide.is_null() {
            return Err(invalid_arg("out_wide is null"));
        }
        *out_wide = if text_rules::is_wide_utf16(u16_slice(units, units_len)?) {
            1
        } else {
            0
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_text_wide_span(
    kind: i32,
    x: i32,
    out_start: *mut i32,
    out_end: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_start.is_null() || out_end.is_null() {
            return Err(invalid_arg("span out pointer is null"));
        }
        let (start, end) = text_rules::span_of(kind, x);
        *out_start = start;
        *out_end = end;
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_text_wide_step(kind: i32, x: i32, direction: i32, out_step: *mut i32) -> i32 {
    run_api(|| unsafe {
        if out_step.is_null() {
            return Err(invalid_arg("out_step is null"));
        }
        *out_step = text_rules::step(kind, x, direction);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_text_font_style_parse(
    value: *const u8,
    value_len: usize,
    bold: i32,
    italic: i32,
    out_disabled: *mut i32,
    out_weight: *mut u16,
    out_italic: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_disabled.is_null() || out_weight.is_null() || out_italic.is_null() {
            return Err(invalid_arg("font style out pointer is null"));
        }
        let value_ref = if value.is_null() && value_len == 0 {
            None
        } else {
            Some(text(value, value_len)?)
        };
        let face = text_rules::parse_font_style(value_ref, bold != 0, italic != 0);
        *out_disabled = if face.disabled { 1 } else { 0 };
        *out_weight = face.weight;
        *out_italic = if face.italic { 1 } else { 0 };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_text_font_locale_for_fallback(
    languages: *const GuiTextSlice,
    languages_len: usize,
    otherwise: *const u8,
    otherwise_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let fallback = text(otherwise, otherwise_len)?;
        let items: Vec<&str> = if languages_len == 0 {
            Vec::new()
        } else {
            if languages.is_null() {
                return Err(invalid_arg("languages array is null"));
            }
            let slices = std::slice::from_raw_parts(languages, languages_len);
            let mut list = Vec::with_capacity(slices.len());
            for item in slices {
                list.push(text(item.data, item.len)?);
            }
            list
        };
        let chosen = text_rules::font_locale_for_fallback(items.into_iter(), fallback);
        copy_out(chosen.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_theme_names_equal(
    configured: *const u8,
    configured_len: usize,
    name: *const u8,
    name_len: usize,
    out_equal: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_equal.is_null() {
            return Err(invalid_arg("out_equal is null"));
        }
        *out_equal = if theme_rules::theme_names_equal(
            text(configured, configured_len)?,
            text(name, name_len)?,
        ) {
            1
        } else {
            0
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_theme_backdrop_resolve(
    wanted: *const u8,
    wanted_len: usize,
    windows11: i32,
    mica_supported: i32,
    acrylic_supported: i32,
    out_kind: *mut i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out_kind.is_null() || out_len.is_null() {
            return Err(invalid_arg("backdrop out pointer is null"));
        }
        let (kind, warning) = theme_rules::resolve_backdrop(
            text(wanted, wanted_len)?,
            windows11 != 0,
            mica_supported != 0,
            acrylic_supported != 0,
        );
        *out_kind = match kind {
            Some(k) => k as i32,
            None => -1,
        };
        match warning {
            Some(message) => copy_out(message.as_bytes(), dst, cap, out_len),
            None => {
                *out_len = 0;
                Err((STATUS_EMPTY, "backdrop warning is not present".to_owned()))
            }
        }
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn surrogates_join_two_phase_and_buffer_too_small() {
        let input = [0x0061u16, 0xD83D];
        let mut pending_out = 0u16;
        let mut out_len = 0usize;
        let status = gui_text_surrogates_join(
            input.as_ptr(),
            input.len(),
            0,
            &mut pending_out,
            std::ptr::null_mut(),
            0,
            &mut out_len,
        );
        assert_eq!(status, crate::STATUS_OK);
        assert_eq!(out_len, 1);
        assert_eq!(pending_out, 0xD83D);

        let mut dst = [0u16; 1];
        let status = gui_text_surrogates_join(
            input.as_ptr(),
            input.len(),
            0,
            &mut pending_out,
            dst.as_mut_ptr(),
            0,
            &mut out_len,
        );
        assert_eq!(status, crate::STATUS_BUFFER_TOO_SMALL);
        assert_eq!(out_len, 1);

        // Invalid UTF-16 pointer with non-zero length is rejected without panicking.
        let status = gui_text_surrogates_join(
            std::ptr::null(),
            2,
            0,
            &mut pending_out,
            dst.as_mut_ptr(),
            1,
            &mut out_len,
        );
        assert_eq!(status, crate::STATUS_INVALID_ARG);
    }

    #[test]
    fn backdrop_empty_writes_kind_and_zero_len() {
        let wanted = b"acrylic";
        let mut kind = -99;
        let mut out_len = 123;
        let status = gui_theme_backdrop_resolve(
            wanted.as_ptr(),
            wanted.len(),
            1,
            1,
            1,
            &mut kind,
            std::ptr::null_mut(),
            0,
            &mut out_len,
        );
        assert_eq!(status, crate::STATUS_EMPTY);
        assert_eq!(kind, 0);
        assert_eq!(out_len, 0);
    }

    #[test]
    fn font_style_null_value_uses_default() {
        let mut disabled = -1;
        let mut weight = 0u16;
        let mut italic_out = -1;
        let status = gui_text_font_style_parse(
            std::ptr::null(),
            0,
            1,
            0,
            &mut disabled,
            &mut weight,
            &mut italic_out,
        );
        assert_eq!(status, crate::STATUS_OK);
        assert_eq!((disabled, weight, italic_out), (0, 700, 0));
    }
}
