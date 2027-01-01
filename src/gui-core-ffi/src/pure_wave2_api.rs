use crate::{bytes, copy_out, invalid_arg, run_api, text, STATUS_BUFFER_TOO_SMALL};
use gui_core::theme::color_report;
use gui_core::text::font_feature_tag;
use gui_core::input::key_remap::KeyRemap;
use gui_core::config::launch_arguments::{self, LaunchArguments};
use gui_core::terminal::link_path;
use gui_core::input::modifier_keys::{self, ModifierKeyStates};
use gui_core::theme::palette_search;
use gui_core::terminal::restore_text;

#[no_mangle]
pub extern "C" fn gui_modifier_chord(
    rules: *const u8,
    rules_len: usize,
    physical_bits: u32,
    out_mods: *mut u32,
) -> i32 {
    run_api(|| unsafe {
        if out_mods.is_null() {
            return Err(invalid_arg("out_mods is null"));
        }
        let content = text(rules, rules_len)?;
        let mut remaps: Vec<KeyRemap> = Vec::new();
        for line in content.lines().map(str::trim).filter(|l| !l.is_empty()) {
            if let Ok(remap) = KeyRemap::parse(line) {
                remaps.push(remap);
            }
        }
        let keys: ModifierKeyStates = modifier_keys::physical_bits_from_u32(physical_bits);
        *out_mods = modifier_keys::chord(&remaps, &keys);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_font_feature_name(
    input: *const u8,
    len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let result = font_feature_tag::name(text(input, len)?);
        copy_out(result.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_font_feature_parse(
    input: *const u8,
    len: usize,
    out_tag: *mut u32,
    out_parameter: *mut u32,
    out_ok: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_tag.is_null() || out_parameter.is_null() || out_ok.is_null() {
            return Err(invalid_arg("font feature out pointer is null"));
        }
        match font_feature_tag::try_parse(text(input, len)?) {
            Some((tag, parameter)) => {
                *out_tag = tag;
                *out_parameter = parameter;
                *out_ok = 1;
            }
            None => {
                *out_tag = 0;
                *out_parameter = 1;
                *out_ok = 0;
            }
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_link_path_resolve(
    text_ptr: *const u8,
    text_len: usize,
    cwd_ptr: *const u8,
    cwd_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let result =
            link_path::resolve_for_opening(text(text_ptr, text_len)?, text(cwd_ptr, cwd_len)?);
        copy_out(result.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_palette_matches(
    display: *const u8,
    dlen: usize,
    english: *const u8,
    elen: usize,
    query: *const u8,
    qlen: usize,
    out_match: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_match.is_null() {
            return Err(invalid_arg("out_match is null"));
        }
        *out_match = if palette_search::matches(
            text(display, dlen)?,
            text(english, elen)?,
            text(query, qlen)?,
        ) {
            1
        } else {
            0
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_palette_compare_labels(
    left: *const u8,
    llen: usize,
    right: *const u8,
    rlen: usize,
    out_cmp: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_cmp.is_null() {
            return Err(invalid_arg("out_cmp is null"));
        }
        let cmp = palette_search::compare_labels(text(left, llen)?, text(right, rlen)?);
        *out_cmp = if cmp < 0 {
            -1
        } else if cmp > 0 {
            1
        } else {
            0
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_palette_match_ranges(
    text_ptr: *const u8,
    tlen: usize,
    query: *const u8,
    qlen: usize,
    out_pairs: *mut u32,
    pair_capacity: usize,
    out_pair_count: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out_pair_count.is_null() {
            return Err(invalid_arg("out_pair_count is null"));
        }
        let ranges = palette_search::match_ranges(text(text_ptr, tlen)?, text(query, qlen)?);
        *out_pair_count = ranges.len();
        if out_pairs.is_null() {
            return Ok(());
        }
        if pair_capacity < ranges.len() {
            return Err((STATUS_BUFFER_TOO_SMALL, "pair buffer too small".to_owned()));
        }
        for (i, (start, length)) in ranges.iter().enumerate() {
            *out_pairs.add(i * 2) = *start;
            *out_pairs.add(i * 2 + 1) = *length;
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_launch_arguments_parse(
    args_lines: *const u8,
    len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let content = text(args_lines, len)?;
        let args: Vec<String> = if content.is_empty() {
            Vec::new()
        } else {
            content.split('\n').map(str::to_owned).collect()
        };
        let parsed = LaunchArguments::parse(&args);
        let json = launch_arguments::to_json(&parsed);
        copy_out(json.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_color_report_apply(
    data: *const u8,
    len: usize,
    format: *const u8,
    format_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
    out_suppressed: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_suppressed.is_null() {
            return Err(invalid_arg("out_suppressed is null"));
        }
        let input = bytes(data, len)?;
        let format_str = text(format, format_len)?;
        match color_report::apply(input, format_str) {
            Some(output) if !output.is_empty() => {
                *out_suppressed = 0;
                copy_out(&output, dst, cap, out_len)
            }
            Some(_) => {
                *out_suppressed = 0;
                copy_out(&[], dst, cap, out_len)
            }
            None => {
                *out_suppressed = 1;
                if !out_len.is_null() {
                    *out_len = 0;
                }
                Ok(())
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_restore_without_dividers(
    text_ptr: *const u8,
    len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let result = restore_text::without_dividers(text(text_ptr, len)?);
        copy_out(result.as_bytes(), dst, cap, out_len)
    })
}
