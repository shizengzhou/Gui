use crate::session_api::get_session;
use crate::{bytes, copy_out, ghostty_err, invalid_arg, run_api, text, ApiResult, STATUS_EMPTY};

#[repr(C)]
pub struct GuiProgramStatus {
    pub struct_size: u32,
    pub state: i32,
    pub kind: i32,
    pub progress: i32,
    pub active: u32,
    pub reserved: u32,
}

#[cfg(test)]
mod tests {
    use super::GuiProgramStatus;

    #[test]
    fn program_status_layout_is_24_bytes() {
        assert_eq!(std::mem::size_of::<GuiProgramStatus>(), 24);
        assert_eq!(std::mem::offset_of!(GuiProgramStatus, progress), 12);
        assert_eq!(std::mem::offset_of!(GuiProgramStatus, active), 16);
    }
}

#[no_mangle]
pub extern "C" fn gui_session_set_enquiry_response(
    handle: u64,
    input: *const u8,
    len: usize,
) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?.set_enquiry_response(crate::bytes(input, len)?);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_osc_color_report_format(
    handle: u64,
    input: *const u8,
    len: usize,
) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?.set_osc_color_report_format(text(input, len)?);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_program_status(
    handle: u64,
    out_status: *mut GuiProgramStatus,
) -> i32 {
    run_api(|| unsafe {
        if out_status.is_null() {
            return Err(invalid_arg("out_status is null"));
        }
        let data = get_session(handle)?.program_status();
        *out_status = GuiProgramStatus {
            struct_size: std::mem::size_of::<GuiProgramStatus>() as u32,
            state: data.state,
            kind: data.kind,
            progress: data.progress,
            active: if data.active { 1 } else { 0 },
            reserved: 0,
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_program_status_text(
    handle: u64,
    which: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let data = get_session(handle)?.program_status();
        let bytes: &[u8] = match which {
            0 => &data.title,
            1 => &data.message,
            2 => &data.app,
            3 => &data.id,
            _ => return Err(invalid_arg("which must be 0..=3")),
        };
        if bytes.is_empty() {
            if !out_len.is_null() {
                *out_len = 0;
            }
            return Err((STATUS_EMPTY, "program status field is empty".to_owned()));
        }
        copy_out(bytes, dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_kitty_animation_tick(
    handle: u64,
    now_ms: u64,
    out_next_ms: *mut u64,
    out_playing: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_next_ms.is_null() || out_playing.is_null() {
            return Err(invalid_arg("kitty tick out pointer is null"));
        }
        let session = get_session(handle)?;
        match session.kitty_animation_tick(now_ms).map_err(ghostty_err)? {
            Some(next) => {
                *out_next_ms = next;
                *out_playing = 1;
            }
            None => {
                *out_next_ms = 0;
                *out_playing = 0;
            }
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_owner_attached(handle: u64, attached: i32) -> i32 {
    run_api(|| {
        get_session(handle)?.set_owner_attached(attached != 0);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_kitty_image_options(
    handle: u64,
    storage_limit: u64,
    file_enabled: i32,
    temp_dir: *const u8,
    temp_dir_len: usize,
    shared_mem_enabled: i32,
) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        let dir = if temp_dir_len == 0 {
            None
        } else {
            Some(text(temp_dir, temp_dir_len)?)
        };
        session.set_kitty_image_options(
            storage_limit,
            file_enabled != 0,
            dir,
            shared_mem_enabled != 0,
        );
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_mode_default(handle: u64, mode: u16, enabled: i32) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?.set_mode_default(mode, enabled != 0);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_selection_screen(
    handle: u64,
    start_x: u16,
    start_y: u32,
    end_x: u16,
    end_y: u32,
) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        if !session.set_selection_screen(start_x, start_y, end_x, end_y) {
            return Err(ghostty_err("gui_session_set_selection_screen failed"));
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_selection_screen_cells(
    handle: u64,
    out_start_x: *mut u16,
    out_start_y: *mut u32,
    out_end_x: *mut u16,
    out_end_y: *mut u32,
) -> i32 {
    run_api(|| unsafe {
        if out_start_x.is_null()
            || out_start_y.is_null()
            || out_end_x.is_null()
            || out_end_y.is_null()
        {
            return Err(invalid_arg("selection out pointer is null"));
        }
        let session = get_session(handle)?;
        match session.selection_screen_cells() {
            Some((sx, sy, ex, ey)) => {
                *out_start_x = sx;
                *out_start_y = sy;
                *out_end_x = ex;
                *out_end_y = ey;
                Ok(())
            }
            None => Err((STATUS_EMPTY, "no selection".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_cursor_cell(
    handle: u64,
    out_x: *mut u16,
    out_y: *mut u16,
) -> i32 {
    run_api(|| unsafe {
        if out_x.is_null() || out_y.is_null() {
            return Err(invalid_arg("cursor out pointer is null"));
        }
        let session = get_session(handle)?;
        match session.cursor_cell() {
            Some((x, y)) => {
                *out_x = x;
                *out_y = y;
                Ok(())
            }
            None => Err((STATUS_EMPTY, "cursor is not in viewport".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_kitty_keyboard_flags(handle: u64, out_flags: *mut u32) -> i32 {
    run_api(|| unsafe {
        if out_flags.is_null() {
            return Err(invalid_arg("out_flags is null"));
        }
        *out_flags = get_session(handle)?.kitty_keyboard_flags();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_mouse_tracking_active(handle: u64, out_active: *mut i32) -> i32 {
    run_api(|| unsafe {
        if out_active.is_null() {
            return Err(invalid_arg("out_active is null"));
        }
        *out_active = if get_session(handle)?.mouse_tracking_active() {
            1
        } else {
            0
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_search_tick(
    handle: u64,
    budget_ms: i64,
    out_complete: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_complete.is_null() {
            return Err(invalid_arg("out_complete is null"));
        }
        *out_complete = if get_session(handle)?.search_tick(budget_ms) {
            1
        } else {
            0
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_xt_checksum(
    handle: u64,
    report: i32,
    extension: u8,
) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?.set_xt_checksum(report != 0, extension);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_clipboard_policies(
    handle: u64,
    read_allowed: i32,
    write_allowed: i32,
    write_limit_bytes: u64,
) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?.set_clipboard_policies(
            read_allowed != 0,
            write_allowed != 0,
            write_limit_bytes,
        );
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_send_key_ex(
    handle: u64,
    key: i32,
    mods: u32,
    action: u32,
    utf8: *const u8,
    utf8_len: usize,
    unshifted_codepoint: u32,
    consumed_mods: u32,
) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?
            .send_key_full(
                key,
                mods,
                action,
                bytes(utf8, utf8_len)?,
                unshifted_codepoint,
                consumed_mods,
            )
            .map_err(ghostty_err)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_encode_mouse_ex(
    handle: u64,
    action: i32,
    button: i32,
    mods: u32,
    position_x: f32,
    position_y: f32,
    screen_width: u32,
    screen_height: u32,
    cell_width: u32,
    cell_height: u32,
    padding_left: u32,
    padding_top: u32,
    padding_right: u32,
    padding_bottom: u32,
    any_button_pressed: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
    out_encoded: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        if out_encoded.is_null() {
            return Err(invalid_arg("out_encoded is null"));
        }
        match session.encode_mouse_pixels(
            action,
            button,
            mods,
            position_x,
            position_y,
            screen_width,
            screen_height,
            cell_width,
            cell_height,
            padding_left,
            padding_top,
            padding_right,
            padding_bottom,
            any_button_pressed != 0,
        ) {
            Some(encoded) if !encoded.is_empty() => {
                *out_encoded = 1;
                copy_out(&encoded, dst, cap, out_len)
            }
            _ => {
                *out_encoded = 0;
                if !out_len.is_null() {
                    *out_len = 0;
                }
                Err((STATUS_EMPTY, "mouse event not reported".to_owned()))
            }
        }
    })
}

unsafe fn out_applied(ptr: *mut i32, value: bool) -> ApiResult {
    if ptr.is_null() {
        return Err(invalid_arg("out_applied is null"));
    }
    *ptr = if value { 1 } else { 0 };
    Ok(())
}

unsafe fn boundary_slice<'a>(
    ptr: *const u32,
    len: usize,
) -> Result<&'a [u32], (i32, String)> {
    if len == 0 {
        return Ok(&[]);
    }
    if ptr.is_null() {
        return Err(invalid_arg("non-empty boundary buffer has null pointer"));
    }
    Ok(std::slice::from_raw_parts(ptr, len))
}

#[no_mangle]
pub extern "C" fn gui_session_set_selection_rect(
    handle: u64,
    start_x: u16,
    start_y: u16,
    end_x: u16,
    end_y: u16,
    rectangle: i32,
    out_ok: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let ok = get_session(handle)?.set_selection_rect(
            start_x,
            start_y,
            end_x,
            end_y,
            rectangle != 0,
        );
        out_applied(out_ok, ok)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_selection_screen_rect(
    handle: u64,
    start_x: u16,
    start_y: u32,
    end_x: u16,
    end_y: u32,
    rectangle: i32,
    out_ok: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let ok = get_session(handle)?.set_selection_screen_rect(
            start_x,
            start_y,
            end_x,
            end_y,
            rectangle != 0,
        );
        out_applied(out_ok, ok)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_select_word(
    handle: u64,
    col: u16,
    row: u32,
    boundaries: *const u32,
    boundaries_len: usize,
    out_ok: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let slice = boundary_slice(boundaries, boundaries_len)?;
        let ok = get_session(handle)?.select_word(col, row, slice);
        out_applied(out_ok, ok)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_select_word_between(
    handle: u64,
    start_col: u16,
    start_row: u32,
    end_col: u16,
    end_row: u32,
    boundaries: *const u32,
    boundaries_len: usize,
    out_ok: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let slice = boundary_slice(boundaries, boundaries_len)?;
        let ok = get_session(handle)?.select_word_between(
            start_col,
            start_row,
            end_col,
            end_row,
            slice,
        );
        out_applied(out_ok, ok)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_select_words_between(
    handle: u64,
    start_col: u16,
    start_row: u32,
    end_col: u16,
    end_row: u32,
    boundaries: *const u32,
    boundaries_len: usize,
    out_ok: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let slice = boundary_slice(boundaries, boundaries_len)?;
        let ok = get_session(handle)?.select_words_between(
            start_col,
            start_row,
            end_col,
            end_row,
            slice,
        );
        out_applied(out_ok, ok)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_select_line(
    handle: u64,
    row: u16,
    col: u16,
    semantic_prompt_boundary: i32,
    out_ok: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let ok = get_session(handle)?.select_line(
            row,
            col,
            semantic_prompt_boundary != 0,
        );
        out_applied(out_ok, ok)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_select_all(handle: u64, out_ok: *mut i32) -> i32 {
    run_api(|| unsafe {
        let ok = get_session(handle)?.select_all();
        out_applied(out_ok, ok)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_select_output(
    handle: u64,
    col: u16,
    row: u32,
    out_ok: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let ok = get_session(handle)?.select_output(col, row);
        out_applied(out_ok, ok)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_adjust_selection(
    handle: u64,
    adjustment: i32,
    out_ok: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let ok = get_session(handle)?.adjust_selection(adjustment);
        out_applied(out_ok, ok)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_selection_viewport_range(
    handle: u64,
    cols: u16,
    rows: u16,
    out_location: *mut u32,
    out_length: *mut u32,
) -> i32 {
    run_api(|| unsafe {
        if out_location.is_null() || out_length.is_null() {
            return Err(invalid_arg("range out pointer is null"));
        }
        let (location, length) = get_session(handle)?.selection_viewport_range(cols, rows);
        *out_location = location;
        *out_length = length;
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_selection_top_left_cell(
    handle: u64,
    out_col: *mut u16,
    out_row: *mut u32,
) -> i32 {
    run_api(|| unsafe {
        if out_col.is_null() || out_row.is_null() {
            return Err(invalid_arg("cell out pointer is null"));
        }
        match get_session(handle)?.selection_top_left_viewport_cell() {
            Some((col, row)) => {
                *out_col = col;
                *out_row = row;
                Ok(())
            }
            None => Err((STATUS_EMPTY, "no selection".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scroll_to_selection(handle: u64) -> i32 {
    run_api(|| {
        get_session(handle)?.scroll_to_selection();
        Ok(())
    })
}

#[repr(C)]
#[derive(Default)]
pub struct GuiSelectionGestureOutcome {
    pub produced_selection: i32,
    pub cleared_selection: i32,
    pub click_count: i32,
    pub dragged: i32,
    pub autoscroll: i32,
    pub behavior: i32,
}

fn write_gesture_outcome(
    out: *mut GuiSelectionGestureOutcome,
    value: gui_core::terminal::vt::session::SelectionGestureOutcome,
) -> ApiResult {
    if out.is_null() {
        return Err(invalid_arg("outcome pointer is null"));
    }
    unsafe {
        *out = GuiSelectionGestureOutcome {
            produced_selection: if value.produced_selection { 1 } else { 0 },
            cleared_selection: if value.cleared_selection { 1 } else { 0 },
            click_count: value.click_count,
            dragged: if value.dragged { 1 } else { 0 },
            autoscroll: value.autoscroll,
            behavior: value.behavior,
        };
    }
    Ok(())
}

#[no_mangle]
pub extern "C" fn gui_session_selection_gesture_press(
    handle: u64,
    position_x: f64,
    position_y: f64,
    time_ns: u64,
    ctrl_or_super: i32,
    columns: u32,
    rows: u32,
    cell_width: u32,
    cell_height: u32,
    padding_left: u32,
    padding_top: u32,
    screen_height: u32,
    repeat_interval_ns: u64,
    boundaries: *const u32,
    boundaries_len: usize,
    out: *mut GuiSelectionGestureOutcome,
) -> i32 {
    run_api(|| unsafe {
        let slice = boundary_slice(boundaries, boundaries_len)?;
        let outcome = get_session(handle)?.selection_gesture_press(
            position_x,
            position_y,
            time_ns,
            ctrl_or_super != 0,
            columns,
            rows,
            cell_width,
            cell_height,
            padding_left,
            padding_top,
            screen_height,
            repeat_interval_ns,
            slice,
        );
        write_gesture_outcome(out, outcome)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_selection_gesture_drag(
    handle: u64,
    position_x: f64,
    position_y: f64,
    rectangle: i32,
    columns: u32,
    rows: u32,
    cell_width: u32,
    cell_height: u32,
    padding_left: u32,
    padding_top: u32,
    screen_height: u32,
    boundaries: *const u32,
    boundaries_len: usize,
    out: *mut GuiSelectionGestureOutcome,
) -> i32 {
    run_api(|| unsafe {
        let slice = boundary_slice(boundaries, boundaries_len)?;
        let outcome = get_session(handle)?.selection_gesture_drag(
            position_x,
            position_y,
            rectangle != 0,
            columns,
            rows,
            cell_width,
            cell_height,
            padding_left,
            padding_top,
            screen_height,
            slice,
        );
        write_gesture_outcome(out, outcome)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_selection_gesture_autoscroll_tick(
    handle: u64,
    position_x: f64,
    position_y: f64,
    rectangle: i32,
    columns: u32,
    rows: u32,
    cell_width: u32,
    cell_height: u32,
    padding_left: u32,
    padding_top: u32,
    screen_height: u32,
    boundaries: *const u32,
    boundaries_len: usize,
    out: *mut GuiSelectionGestureOutcome,
) -> i32 {
    run_api(|| unsafe {
        let slice = boundary_slice(boundaries, boundaries_len)?;
        let outcome = get_session(handle)?.selection_gesture_autoscroll_tick(
            position_x,
            position_y,
            rectangle != 0,
            columns,
            rows,
            cell_width,
            cell_height,
            padding_left,
            padding_top,
            screen_height,
            slice,
        );
        write_gesture_outcome(out, outcome)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_selection_gesture_release(
    handle: u64,
    has_position: i32,
    position_x: f64,
    position_y: f64,
    columns: u32,
    rows: u32,
    cell_width: u32,
    cell_height: u32,
    padding_left: u32,
    padding_top: u32,
    screen_height: u32,
    out: *mut GuiSelectionGestureOutcome,
) -> i32 {
    run_api(|| {
        let outcome = get_session(handle)?.selection_gesture_release(
            has_position != 0,
            position_x,
            position_y,
            columns,
            rows,
            cell_width,
            cell_height,
            padding_left,
            padding_top,
            screen_height,
        );
        write_gesture_outcome(out, outcome)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_selection_gesture_deep_press(
    handle: u64,
    boundaries: *const u32,
    boundaries_len: usize,
    out: *mut GuiSelectionGestureOutcome,
) -> i32 {
    run_api(|| unsafe {
        let slice = boundary_slice(boundaries, boundaries_len)?;
        let outcome = get_session(handle)?.selection_gesture_deep_press(slice);
        write_gesture_outcome(out, outcome)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_selection_gesture_reset(handle: u64) -> i32 {
    run_api(|| {
        get_session(handle)?.selection_gesture_reset();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_selection_gesture_state(
    handle: u64,
    out: *mut GuiSelectionGestureOutcome,
) -> i32 {
    run_api(|| {
        let outcome = get_session(handle)?.selection_gesture_state();
        write_gesture_outcome(out, outcome)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_format_full(
    handle: u64,
    emit_kind: u32,
    selection_only: i32,
    history_only: i32,
    trim: i32,
    unwrap: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let bytes = get_session(handle)?
            .format_full(
                emit_kind,
                selection_only != 0,
                history_only != 0,
                trim != 0,
                unwrap != 0,
            )
            .map_err(ghostty_err)?;
        if bytes.is_empty() {
            if !out_len.is_null() {
                *out_len = 0;
            }
            return Err((STATUS_EMPTY, "no text".to_owned()));
        }
        copy_out(&bytes, dst, cap, out_len)
    })
}

#[repr(C)]
#[derive(Default)]
pub struct GuiMemoryUsage {
    pub compression_supported: i32,
    pub primary_pages: u64,
    pub primary_virtual_bytes: u64,
    pub primary_resident_bytes: u64,
    pub primary_compressed_pages: u64,
    pub primary_compressed_bytes: u64,
    pub primary_image_bytes: u64,
    pub alternate_pages: u64,
    pub alternate_virtual_bytes: u64,
    pub alternate_resident_bytes: u64,
    pub alternate_compressed_pages: u64,
    pub alternate_compressed_bytes: u64,
    pub alternate_image_bytes: u64,
}

#[repr(C)]
#[derive(Default)]
pub struct GuiPromptCell {
    pub semantic: i32,
    pub wide: i32,
    pub has_text: i32,
}

#[no_mangle]
pub extern "C" fn gui_session_set_xtversion(handle: u64, input: *const u8, len: usize) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?.set_xtversion(bytes(input, len)?);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scrollback_rows(handle: u64, out_value: *mut usize) -> i32 {
    run_api(|| unsafe {
        if out_value.is_null() {
            return Err(invalid_arg("out_value is null"));
        }
        match get_session(handle)?.scrollback_rows() {
            Some(v) => { *out_value = v; Ok(()) }
            None => Err((STATUS_EMPTY, "unavailable".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_total_rows(handle: u64, out_value: *mut usize) -> i32 {
    run_api(|| unsafe {
        if out_value.is_null() {
            return Err(invalid_arg("out_value is null"));
        }
        match get_session(handle)?.total_rows() {
            Some(v) => { *out_value = v; Ok(()) }
            None => Err((STATUS_EMPTY, "unavailable".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scrollback_max_bytes(handle: u64, out_value: *mut u64) -> i32 {
    run_api(|| unsafe {
        if out_value.is_null() {
            return Err(invalid_arg("out_value is null"));
        }
        match get_session(handle)?.scrollback_max_bytes() {
            Some(v) => { *out_value = v; Ok(()) }
            None => Err((STATUS_EMPTY, "unlimited".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scrollback_max_lines(handle: u64, out_value: *mut u64) -> i32 {
    run_api(|| unsafe {
        if out_value.is_null() {
            return Err(invalid_arg("out_value is null"));
        }
        match get_session(handle)?.scrollback_max_lines() {
            Some(v) => { *out_value = v; Ok(()) }
            None => Err((STATUS_EMPTY, "unlimited".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_clipboard_write_limit(handle: u64, out_value: *mut u64) -> i32 {
    run_api(|| unsafe {
        if out_value.is_null() {
            return Err(invalid_arg("out_value is null"));
        }
        match get_session(handle)?.clipboard_write_limit() {
            Some(v) => { *out_value = v; Ok(()) }
            None => Err((STATUS_EMPTY, "unavailable".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_memory_usage(handle: u64, out: *mut GuiMemoryUsage) -> i32 {
    run_api(|| unsafe {
        if out.is_null() {
            return Err(invalid_arg("out is null"));
        }
        let Some(u) = get_session(handle)?.memory_usage() else {
            return Err((STATUS_EMPTY, "unavailable".to_owned()));
        };
        *out = GuiMemoryUsage {
            compression_supported: if u.compression_supported { 1 } else { 0 },
            primary_pages: u.primary_pages,
            primary_virtual_bytes: u.primary_virtual_bytes,
            primary_resident_bytes: u.primary_resident_bytes,
            primary_compressed_pages: u.primary_compressed_pages,
            primary_compressed_bytes: u.primary_compressed_bytes,
            primary_image_bytes: u.primary_image_bytes,
            alternate_pages: u.alternate_pages,
            alternate_virtual_bytes: u.alternate_virtual_bytes,
            alternate_resident_bytes: u.alternate_resident_bytes,
            alternate_compressed_pages: u.alternate_compressed_pages,
            alternate_compressed_bytes: u.alternate_compressed_bytes,
            alternate_image_bytes: u.alternate_image_bytes,
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_compression_activity_token(handle: u64, out_value: *mut u64) -> i32 {
    run_api(|| unsafe {
        if out_value.is_null() {
            return Err(invalid_arg("out_value is null"));
        }
        match get_session(handle)?.compression_activity_token() {
            Some(v) => { *out_value = v; Ok(()) }
            None => Err((STATUS_EMPTY, "unavailable".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_compress_scrollback(
    handle: u64,
    mode: i32,
    out_status: *mut i32,
    out_result: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_status.is_null() || out_result.is_null() {
            return Err(invalid_arg("compress out pointer is null"));
        }
        let (status, result) = get_session(handle)?.compress_scrollback(mode);
        *out_status = status;
        *out_result = result;
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_kitty_image_options(
    handle: u64,
    out_storage_limit: *mut u64,
    out_file_enabled: *mut i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
    out_shared_memory: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_storage_limit.is_null() || out_file_enabled.is_null() || out_shared_memory.is_null() {
            return Err(invalid_arg("kitty options out pointer is null"));
        }
        let Some((storage, file, dir, shared)) = get_session(handle)?.kitty_image_options() else {
            return Err((STATUS_EMPTY, "unavailable".to_owned()));
        };
        *out_storage_limit = storage;
        *out_file_enabled = if file { 1 } else { 0 };
        *out_shared_memory = if shared { 1 } else { 0 };
        copy_out(&dir, dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_mouse_shape(handle: u64, out_shape: *mut i32) -> i32 {
    run_api(|| unsafe {
        if out_shape.is_null() {
            return Err(invalid_arg("out_shape is null"));
        }
        match get_session(handle)?.mouse_shape() {
            Some(v) => { *out_shape = v; Ok(()) }
            None => Err((STATUS_EMPTY, "unavailable".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_active_screen(handle: u64, out_screen: *mut i32) -> i32 {
    run_api(|| unsafe {
        if out_screen.is_null() {
            return Err(invalid_arg("out_screen is null"));
        }
        match get_session(handle)?.active_screen() {
            Some(v) => { *out_screen = v; Ok(()) }
            None => Err((STATUS_EMPTY, "unavailable".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_cursor_at_prompt(handle: u64, out_prompt: *mut i32) -> i32 {
    run_api(|| unsafe {
        if out_prompt.is_null() {
            return Err(invalid_arg("out_prompt is null"));
        }
        *out_prompt = if get_session(handle)?.cursor_at_prompt() { 1 } else { 0 };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_cursor_screen_cell(
    handle: u64,
    out_col: *mut u16,
    out_row: *mut u32,
) -> i32 {
    run_api(|| unsafe {
        if out_col.is_null() || out_row.is_null() {
            return Err(invalid_arg("cursor out pointer is null"));
        }
        match get_session(handle)?.cursor_screen_cell() {
            Some((col, row)) => { *out_col = col; *out_row = row; Ok(()) }
            None => Err((STATUS_EMPTY, "unavailable".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_viewport_to_screen(
    handle: u64,
    col: u16,
    row: u32,
    out_col: *mut u16,
    out_row: *mut u32,
) -> i32 {
    run_api(|| unsafe {
        if out_col.is_null() || out_row.is_null() {
            return Err(invalid_arg("screen out pointer is null"));
        }
        match get_session(handle)?.viewport_to_screen(col, row) {
            Some((x, y)) => { *out_col = x; *out_row = y; Ok(()) }
            None => Err((STATUS_EMPTY, "unavailable".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_output_bottom_pin(
    handle: u64,
    cols: u16,
    rows: u16,
    out_node: *mut u64,
    out_x: *mut u32,
    out_y: *mut u32,
) -> i32 {
    run_api(|| unsafe {
        if out_node.is_null() || out_x.is_null() || out_y.is_null() {
            return Err(invalid_arg("pin out pointer is null"));
        }
        match get_session(handle)?.output_bottom_pin(cols, rows) {
            Some((node, x, y)) => {
                *out_node = node;
                *out_x = x;
                *out_y = y;
                Ok(())
            }
            None => Err((STATUS_EMPTY, "unavailable".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_prompt_row_info(
    handle: u64,
    screen_y: u32,
    cols: u16,
    out_wrap: *mut i32,
    out_wrap_continuation: *mut i32,
    out_semantic_prompt: *mut i32,
    out_cells: *mut GuiPromptCell,
    cells_cap: usize,
) -> i32 {
    run_api(|| unsafe {
        if out_wrap.is_null() || out_wrap_continuation.is_null() || out_semantic_prompt.is_null() {
            return Err(invalid_arg("prompt row out pointer is null"));
        }
        let Some(info) = get_session(handle)?.prompt_row_info(screen_y, cols) else {
            return Err((STATUS_EMPTY, "unavailable".to_owned()));
        };
        if cols as usize > cells_cap || (cols > 0 && out_cells.is_null()) {
            return Err(invalid_arg("prompt cell buffer too small"));
        }
        *out_wrap = if info.wrap { 1 } else { 0 };
        *out_wrap_continuation = if info.wrap_continuation { 1 } else { 0 };
        *out_semantic_prompt = info.semantic_prompt;
        for (i, cell) in info.cells.iter().enumerate().take(cols as usize) {
            *out_cells.add(i) = GuiPromptCell {
                semantic: cell.semantic,
                wide: cell.wide,
                has_text: if cell.has_text { 1 } else { 0 },
            };
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_color_scheme_report(
    handle: u64,
    light: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let bytes = get_session(handle)?.color_scheme_report(light != 0);
        if bytes.is_empty() {
            if !out_len.is_null() {
                *out_len = 0;
            }
            return Err((STATUS_EMPTY, "empty".to_owned()));
        }
        copy_out(&bytes, dst, cap, out_len)
    })
}
#[no_mangle]
pub extern "C" fn gui_session_set_terminfo_name(handle: u64, input: *const u8, len: usize) -> i32 {
    run_api(|| unsafe {
        let name = std::str::from_utf8(bytes(input, len)?).map_err(|_| invalid_arg("invalid utf8"))?;
        get_session(handle)?.set_terminfo_name(name);
        Ok(())
    })
}
