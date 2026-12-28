use crate::session_api::get_session;
use crate::{copy_out, ghostty_err, invalid_arg, run_api, text, STATUS_EMPTY};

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
