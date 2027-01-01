use crate::config_api::get_config_arc;
use crate::registry::Table;
use crate::{
    bytes, copy_native_snapshot, copy_out, copy_staged_bytes, ghostty_err, invalid_arg,
    invalid_handle, run_api, text, ApiResult, STATUS_EMPTY,
};
use gui_core::session::sys::{self, HostPngDecodeFn};
use gui_core::terminal::vt::frame::{
    FrameSnapshot, GuiEvent, GuiEventBatch, GuiFrameCell, GuiFrameRow, GuiImagePlacement,
    GuiScrollbar, GuiTheme,
};
use gui_core::terminal::vt::session::{snapshot_to_vt, SessionCallbacks, SessionCore, SessionOptions};
use std::ffi::c_void;
use std::path::PathBuf;
use std::ptr;
use std::sync::Arc;

static SESSIONS: std::sync::LazyLock<Table<SessionCore>> = std::sync::LazyLock::new(Table::new);
static FRAMES: std::sync::LazyLock<Table<FrameSnapshot>> = std::sync::LazyLock::new(Table::new);
static EVENTS: std::sync::LazyLock<Table<GuiEventBatch>> = std::sync::LazyLock::new(Table::new);
static DRAIN_STAGING: std::sync::LazyLock<
    std::sync::Mutex<std::collections::HashMap<u64, Vec<u8>>>,
> = std::sync::LazyLock::new(|| std::sync::Mutex::new(std::collections::HashMap::new()));

#[repr(C)]
#[derive(Clone, Copy)]
pub struct RawGuiCallbacks {
    pub struct_size: u32,
    pub version: u32,
    pub userdata: *mut c_void,
    pub on_wake: Option<unsafe extern "C" fn(*mut c_void, u64)>,
    pub write_output: Option<unsafe extern "C" fn(*mut c_void, *const u8, usize)>,
    pub clipboard_read: Option<gui_core::terminal::vt::bridge::GuiClipboardReadHostFn>,
    pub clipboard_write: Option<gui_core::terminal::vt::bridge::GuiClipboardWriteHostFn>,
}

/// Legacy 32-byte `GuiCallbacks` prefix (no clipboard callbacks). Kept separate
/// so a caller passing only the prefix never causes a full-struct read.
#[repr(C)]
#[derive(Clone, Copy)]
struct RawGuiCallbacksPrefix {
    struct_size: u32,
    version: u32,
    userdata: *mut c_void,
    on_wake: Option<unsafe extern "C" fn(*mut c_void, u64)>,
    write_output: Option<unsafe extern "C" fn(*mut c_void, *const u8, usize)>,
}

const _: () = assert!(std::mem::size_of::<RawGuiCallbacks>() == 48);
const _: () = assert!(std::mem::size_of::<RawGuiCallbacksPrefix>() == 32);

#[repr(C)]
pub struct RawGuiPngDecoder {
    pub struct_size: u32,
    pub userdata: *mut c_void,
    pub decode: Option<HostPngDecodeFn>,
}

#[repr(C)]
pub struct GuiFrameView {
    pub struct_size: u32,
    pub abi_version: u32,
    pub dirty: u32,
    pub flags: u32,
    pub cols: u16,
    pub rows: u16,
    pub cursor_x: u16,
    pub cursor_y: u16,
    pub cursor_style: u32,
    pub cursor_flags: u32,
    pub default_bg: u32,
    pub default_fg: u32,
    pub cursor_color: u32,
    pub scrollbar_total: u64,
    pub scrollbar_offset: u64,
    pub scrollbar_len: u64,
    pub revision: u64,
    pub selection_hash: u64,
    pub search_total: u64,
    pub search_selected: u64,
    pub row_count: usize,
    pub cell_count: usize,
    pub strings_len: usize,
    pub image_count: usize,
    pub row_items: *const GuiFrameRow,
    pub cell_items: *const GuiFrameCell,
    pub strings: *const u8,
    pub images: *const GuiImagePlacement,
}

#[repr(C)]
pub struct GuiEventsView {
    pub struct_size: u32,
    pub count: u32,
    pub dropped: u64,
    pub strings_len: usize,
    pub events: *const GuiEvent,
    pub strings: *const u8,
}

#[cfg(test)]
mod layout_tests {
    use super::*;

    #[test]
    fn c_header_layout_matches_clang() {
        assert_eq!(std::mem::size_of::<GuiTheme>(), 1052);
        assert_eq!(std::mem::size_of::<GuiScrollbar>(), 24);
        assert_eq!(std::mem::size_of::<GuiFrameRow>(), 32);
        assert_eq!(std::mem::size_of::<GuiFrameCell>(), 32);
        assert_eq!(std::mem::size_of::<GuiImagePlacement>(), 88);
        assert_eq!(std::mem::size_of::<GuiFrameView>(), 168);
        assert_eq!(std::mem::offset_of!(GuiFrameView, row_items), 136);
        assert_eq!(std::mem::offset_of!(GuiFrameView, cell_items), 144);
        assert_eq!(std::mem::offset_of!(GuiFrameView, strings), 152);
        assert_eq!(std::mem::offset_of!(GuiFrameView, images), 160);
        assert_eq!(std::mem::size_of::<GuiEvent>(), 40);
        assert_eq!(std::mem::size_of::<GuiEventsView>(), 40);
        assert_eq!(std::mem::offset_of!(GuiEventsView, events), 24);
        assert_eq!(std::mem::size_of::<RawGuiCallbacks>(), 48);
        assert_eq!(std::mem::size_of::<RawGuiPngDecoder>(), 24);
    }
}

#[cfg(test)]
mod callback_contract_tests {
    use super::*;
    use std::sync::atomic::{AtomicI32, AtomicUsize, Ordering};
    use std::sync::Mutex;

    struct SelfClearState {
        handle: Mutex<u64>,
        calls: AtomicUsize,
        status: AtomicI32,
    }

    unsafe extern "C" fn self_clear_wake(userdata: *mut c_void, _revision: u64) {
        let state = &*(userdata as *const SelfClearState);
        state.calls.fetch_add(1, Ordering::SeqCst);
        let handle = *state.handle.lock().unwrap();
        let status = gui_session_clear_callbacks(handle);
        state.status.store(status, Ordering::SeqCst);
    }

    #[test]
    fn clear_callbacks_reports_pending_then_ok_completion() {
        unsafe {
            let state = Box::new(SelfClearState {
                handle: Mutex::new(0),
                calls: AtomicUsize::new(0),
                status: AtomicI32::new(-1),
            });
            let mut callbacks = RawGuiCallbacks {
                struct_size: std::mem::size_of::<RawGuiCallbacks>() as u32,
                version: 1,
                userdata: (&*state as *const SelfClearState) as *mut c_void,
                on_wake: Some(self_clear_wake),
                write_output: None,
                clipboard_read: None,
                clipboard_write: None,
            };
            let mut handle = 0u64;
            assert_eq!(
                gui_session_create(0, ptr::null(), 0, 80, 24, &callbacks, &mut handle),
                crate::STATUS_OK
            );
            *state.handle.lock().unwrap() = handle;
            assert_eq!(gui_session_feed_vt(handle, b"first".as_ptr(), 5), crate::STATUS_OK);
            assert_eq!(state.calls.load(Ordering::SeqCst), 1);
            assert_eq!(
                state.status.load(Ordering::SeqCst),
                crate::STATUS_PENDING,
                "callback-internal clear must report deferred cleanup"
            );
            // The callback has returned; calling clear outside reports completion.
            assert_eq!(gui_session_clear_callbacks(handle), crate::STATUS_OK);
            assert_eq!(gui_session_feed_vt(handle, b"second".as_ptr(), 6), crate::STATUS_OK);
            assert_eq!(state.calls.load(Ordering::SeqCst), 1);
            assert_eq!(gui_session_release(handle), crate::STATUS_OK);
            // Keep the callback struct addressable while the test state is alive.
            callbacks.version = 1;
        }
    }

    #[repr(C)]
    #[derive(Clone, Copy)]
    struct LegacyCallbacksPrefix {
        struct_size: u32,
        version: u32,
        userdata: *mut c_void,
        on_wake: Option<unsafe extern "C" fn(*mut c_void, u64)>,
        write_output: Option<unsafe extern "C" fn(*mut c_void, *const u8, usize)>,
    }

    const _: () = assert!(std::mem::size_of::<LegacyCallbacksPrefix>() == 32);

    #[derive(Default)]
    struct PrefixCounts {
        wake: AtomicUsize,
        write: AtomicUsize,
    }

    unsafe extern "C" fn prefix_wake(userdata: *mut c_void, _revision: u64) {
        let counts = &*(userdata as *const PrefixCounts);
        counts.wake.fetch_add(1, Ordering::SeqCst);
    }

    unsafe extern "C" fn prefix_write(userdata: *mut c_void, _data: *const u8, _len: usize) {
        let counts = &*(userdata as *const PrefixCounts);
        counts.write.fetch_add(1, Ordering::SeqCst);
    }

    #[test]
    fn legacy_prefix_callbacks_read_only_covered_fields() {
        unsafe {
            let counts = Box::new(PrefixCounts::default());
            let prefix = LegacyCallbacksPrefix {
                struct_size: 32,
                version: 1,
                userdata: (&*counts as *const PrefixCounts) as *mut c_void,
                on_wake: Some(prefix_wake),
                write_output: Some(prefix_write),
            };
            let mut handle = 0u64;
            assert_eq!(
                gui_session_create(
                    0,
                    ptr::null(),
                    0,
                    80,
                    24,
                    (&prefix as *const LegacyCallbacksPrefix).cast::<RawGuiCallbacks>(),
                    &mut handle,
                ),
                crate::STATUS_OK
            );
            assert_eq!(gui_session_feed_vt(handle, b"x".as_ptr(), 1), crate::STATUS_OK);
            assert!(counts.wake.load(Ordering::SeqCst) > 0);
            assert_eq!(gui_session_write_input(handle, b"y".as_ptr(), 1), crate::STATUS_OK);
            assert!(counts.write.load(Ordering::SeqCst) > 0);
            // OSC 52 still works without reading past the 32-byte prefix.
            let osc = b"\x1b]52;c;aGVsbG8=\x1b\\";
            assert_eq!(gui_session_feed_vt(handle, osc.as_ptr(), osc.len()), crate::STATUS_OK);
            assert_eq!(gui_session_release(handle), crate::STATUS_OK);
        }
    }

    #[test]
    fn undersized_callbacks_header_is_rejected_without_full_read() {
        unsafe {
            // Only four bytes are valid here; the function must inspect struct_size
            // and reject before reading the rest of a full GuiCallbacks.
            let mut tiny_size: u32 = 31;
            let mut handle = 0u64;
            assert_eq!(
                gui_session_create(
                    0,
                    ptr::null(),
                    0,
                    80,
                    24,
                    (&mut tiny_size as *mut u32).cast::<RawGuiCallbacks>(),
                    &mut handle,
                ),
                crate::STATUS_INVALID_ARG
            );
            assert_eq!(handle, 0);
        }
    }
}

pub(crate) fn get_session(handle: u64) -> Result<Arc<SessionCore>, (i32, String)> {
    SESSIONS.get(handle).ok_or_else(invalid_handle)
}

unsafe fn out_u64(ptr: *mut u64, value: u64) -> ApiResult {
    if ptr.is_null() {
        return Err(invalid_arg("out handle is null"));
    }
    *ptr = value;
    Ok(())
}

unsafe fn out_i32(ptr: *mut i32, value: i32) -> ApiResult {
    if ptr.is_null() {
        return Err(invalid_arg("out int is null"));
    }
    *ptr = value;
    Ok(())
}

unsafe fn copy_string_opt(
    value: Option<String>,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> ApiResult {
    match value {
        Some(text) if !text.is_empty() => copy_out(text.as_bytes(), dst, cap, out_len),
        _ => {
            if !out_len.is_null() {
                *out_len = 0;
            }
            Err((STATUS_EMPTY, "value is not available".to_owned()))
        }
    }
}

#[no_mangle]
pub extern "C" fn gui_core_ghostty_version(dst: *mut u8, cap: usize, out_len: *mut usize) -> i32 {
    run_api(|| unsafe {
        unsafe extern "C" {
            fn ghostty_version() -> *const std::ffi::c_char;
        }
        let ptr = ghostty_version();
        if ptr.is_null() {
            return Err(ghostty_err("ghostty_version returned null"));
        }
        let slice = std::ffi::CStr::from_ptr(ptr).to_bytes();
        copy_out(slice, dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_sys_set_png_decoder(decoder: *const RawGuiPngDecoder) -> i32 {
    run_api(|| unsafe {
        if decoder.is_null() {
            return Err(invalid_arg("decoder is null"));
        }
        let size = ptr::read_unaligned(decoder.cast::<u32>()) as usize;
        if size != 0 && size < std::mem::size_of::<RawGuiPngDecoder>() {
            return Err(invalid_arg("decoder struct_size too small"));
        }
        let d = ptr::read_unaligned(decoder);
        let Some(cb) = d.decode else {
            return Err(invalid_arg("decoder callback is null"));
        };
        sys::register_png_decoder(sys::PngDecoderRegistration {
            userdata: d.userdata as usize,
            decode: cb,
        })
        .map_err(crate::io_err)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_create(
    config_handle: u64,
    snapshot: *const u8,
    snapshot_len: usize,
    cols: u16,
    rows: u16,
    callbacks: *const RawGuiCallbacks,
    out_handle: *mut u64,
) -> i32 {
    run_api(|| unsafe {
        let cfg_arc = if config_handle == 0 {
            None
        } else {
            Some(get_config_arc(config_handle).ok_or_else(invalid_handle)?)
        };
        let cfg_guard = cfg_arc
            .as_ref()
            .map(|arc| arc.read().unwrap_or_else(|e| e.into_inner()));
        let cb = if callbacks.is_null() {
            SessionCallbacks::default()
        } else {
            // Read only struct_size first; callers may pass the 32-byte legacy
            // prefix, so never form a full &RawGuiCallbacks from that memory.
            let size = ptr::read_unaligned(callbacks.cast::<u32>()) as usize;
            if size != 0 && size < std::mem::size_of::<RawGuiCallbacksPrefix>() {
                return Err(invalid_arg("callbacks struct_size too small"));
            }
            if size == 0 || size >= std::mem::size_of::<RawGuiCallbacks>() {
                let raw = ptr::read_unaligned(callbacks);
                SessionCallbacks {
                    userdata: raw.userdata as usize,
                    on_wake: raw.on_wake,
                    write_output: raw.write_output,
                    clipboard_read: raw.clipboard_read,
                    clipboard_write: raw.clipboard_write,
                }
            } else {
                let prefix = ptr::read_unaligned(callbacks.cast::<RawGuiCallbacksPrefix>());
                SessionCallbacks {
                    userdata: prefix.userdata as usize,
                    on_wake: prefix.on_wake,
                    write_output: prefix.write_output,
                    clipboard_read: None,
                    clipboard_write: None,
                }
            }
        };
        let options = SessionOptions {
            cols: if cols == 0 { 80 } else { cols },
            rows: if rows == 0 { 24 } else { rows },
            ..SessionOptions::default()
        };
        let snap = bytes(snapshot, snapshot_len)?;
        let session = SessionCore::create(cfg_guard.as_deref(), Some(snap), options, cb)
            .map_err(ghostty_err)?;
        drop(cfg_guard);
        drop(cfg_arc);
        let id = SESSIONS.insert(session);
        out_u64(out_handle, id)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_retain(handle: u64) -> i32 {
    run_api(|| {
        if SESSIONS.retain(handle) {
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_release(handle: u64) -> i32 {
    run_api(|| {
        if SESSIONS.release(handle) {
            DRAIN_STAGING
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .remove(&handle);
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_clear_callbacks(handle: u64) -> i32 {
    run_api(|| {
        let complete = get_session(handle)?.clear_callbacks();
        if complete {
            Ok(())
        } else {
            Err((
                crate::STATUS_PENDING,
                "callback cleanup deferred until in-flight callback returns".to_owned(),
            ))
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_stop(handle: u64) -> i32 {
    run_api(|| {
        get_session(handle)?.stop();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_start_pty(
    handle: u64,
    command: *const u8,
    command_len: usize,
    cwd: *const u8,
    cwd_len: usize,
    term: *const u8,
    term_len: usize,
    cols: u16,
    rows: u16,
    cell_w_px: u32,
    cell_h_px: u32,
    integration_mode: i32,
    integration_features: *const u8,
    features_len: usize,
) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        let cmd = text(command, command_len)?;
        let cwd_str = text(cwd, cwd_len)?;
        let cwd_opt = if cwd_str.is_empty() {
            None
        } else {
            Some(PathBuf::from(cwd_str))
        };
        let term_str = text(term, term_len)?;
        let term_opt = if term_str.is_empty() {
            None
        } else {
            Some(term_str)
        };
        let features = text(integration_features, features_len)?;
        session
            .start_pty(
                cmd,
                cwd_opt,
                term_opt,
                cols,
                rows,
                cell_w_px,
                cell_h_px,
                integration_mode,
                features,
            )
            .map_err(|e| (crate::STATUS_IO, e))
    })
}

#[no_mangle]
pub extern "C" fn gui_session_feed_pty_output(handle: u64, data: *const u8, len: usize) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        session
            .feed_pty_output(bytes(data, len)?)
            .map_err(ghostty_err)?;
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_notify_exit(handle: u64, exit_code: i32) -> i32 {
    run_api(|| {
        get_session(handle)?.notify_host_exit(exit_code);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_write_input(handle: u64, data: *const u8, len: usize) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?
            .write_input(bytes(data, len)?)
            .map_err(ghostty_err)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_drain_output_bytes(
    handle: u64,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out_len.is_null() {
            return Err(invalid_arg("out_len is null"));
        }
        if dst.is_null() {
            let out = get_session(handle)?.drain_output_bytes();
            *out_len = out.len();
            DRAIN_STAGING
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .insert(handle, out);
            return Ok(());
        }
        let mut staging = DRAIN_STAGING.lock().unwrap_or_else(|e| e.into_inner());
        if !staging.contains_key(&handle) {
            return Err(ghostty_err(
                "drain_output_bytes requires a size query first",
            ));
        }
        let needed = staging[&handle].len();
        if cap < needed {
            *out_len = needed;
            return Err((
                crate::STATUS_BUFFER_TOO_SMALL,
                "buffer too small".to_owned(),
            ));
        }
        if let Some(bytes) = staging.remove(&handle) {
            if !bytes.is_empty() {
                std::ptr::copy_nonoverlapping(bytes.as_ptr(), dst, bytes.len());
            }
            *out_len = bytes.len();
        } else {
            *out_len = 0;
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_feed_vt(handle: u64, data: *const u8, len: usize) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?
            .feed_vt(bytes(data, len)?)
            .map_err(ghostty_err)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_resize(
    handle: u64,
    cols: u16,
    rows: u16,
    cell_w_px: u32,
    cell_h_px: u32,
) -> i32 {
    run_api(|| {
        get_session(handle)?
            .resize(cols, rows, cell_w_px, cell_h_px)
            .map_err(invalid_arg)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_is_running(handle: u64, out_running: *mut i32) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        out_i32(out_running, if session.is_running() { 1 } else { 0 })
    })
}

#[no_mangle]
pub extern "C" fn gui_session_exit_code(handle: u64, out_code: *mut i32) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        match session.exit_code() {
            Some(code) => out_i32(out_code, code),
            None => {
                if !out_code.is_null() {
                    *out_code = -1;
                }
                Err((STATUS_EMPTY, "process has not exited".to_owned()))
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_process_id(handle: u64, out_pid: *mut u32) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        if out_pid.is_null() {
            return Err(invalid_arg("out_pid is null"));
        }
        *out_pid = session.pid();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_revision(handle: u64, out_revision: *mut u64) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        if out_revision.is_null() {
            return Err(invalid_arg("out_revision is null"));
        }
        *out_revision = session.revision();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_working_directory(
    handle: u64,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        copy_string_opt(get_session(handle)?.working_directory(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_has_child_process(handle: u64, out_has_child: *mut i32) -> i32 {
    run_api(|| unsafe {
        out_i32(
            out_has_child,
            if get_session(handle)?.has_child_process() {
                1
            } else {
                0
            },
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_session_command_running(handle: u64, out_running: *mut i32) -> i32 {
    run_api(|| unsafe {
        out_i32(
            out_running,
            if get_session(handle)?.command_running() {
                1
            } else {
                0
            },
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_session_at_prompt(handle: u64, out_at_prompt: *mut i32) -> i32 {
    run_api(|| unsafe {
        out_i32(
            out_at_prompt,
            if get_session(handle)?.at_prompt() {
                1
            } else {
                0
            },
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_session_mode(handle: u64, mode: u16, out_set: *mut i32) -> i32 {
    run_api(|| unsafe {
        out_i32(
            out_set,
            if get_session(handle)?.mode(mode) {
                1
            } else {
                0
            },
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_session_wait_change(
    handle: u64,
    timeout_ms: u32,
    out_revision: *mut u64,
) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        if out_revision.is_null() {
            return Err(invalid_arg("out_revision is null"));
        }
        let before = session.events.generation();
        session.events.wait_generation(before, timeout_ms);
        *out_revision = session.revision();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_send_key(
    handle: u64,
    key: i32,
    mods: u32,
    action: u32,
    utf8: *const u8,
    utf8_len: usize,
    unshifted_codepoint: u32,
) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?
            .send_key(
                key,
                mods,
                action,
                bytes(utf8, utf8_len)?,
                unshifted_codepoint,
            )
            .map_err(ghostty_err)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_encode_mouse(
    handle: u64,
    action: i32,
    button: i32,
    mods: u32,
    cell_x: f32,
    cell_y: f32,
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
        match session.encode_mouse(action, button, mods, cell_x, cell_y) {
            Some(bytes) if !bytes.is_empty() => {
                *out_encoded = 1;
                copy_out(&bytes, dst, cap, out_len)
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

#[no_mangle]
pub extern "C" fn gui_session_paste_text(handle: u64, input: *const u8, len: usize) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?
            .paste_text(bytes(input, len)?)
            .map_err(ghostty_err)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_selection(
    handle: u64,
    sx: u16,
    sy: u16,
    ex: u16,
    ey: u16,
) -> i32 {
    run_api(|| {
        if get_session(handle)?.set_selection(sx, sy, ex, ey) {
            Ok(())
        } else {
            Err(ghostty_err("selection endpoints outside grid"))
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_clear_selection(handle: u64) -> i32 {
    run_api(|| {
        get_session(handle)?.clear_selection();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_has_selection(handle: u64, out_has: *mut i32) -> i32 {
    run_api(|| unsafe {
        out_i32(
            out_has,
            if get_session(handle)?.has_selection() {
                1
            } else {
                0
            },
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_session_copy_selection(
    handle: u64,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| {
        let session = get_session(handle)?;
        copy_staged_bytes(
            || {
                session
                    .format(gui_core::terminal::vt::raw::FORMAT_PLAIN as u32, true)
                    .map_err(ghostty_err)
            },
            dst,
            cap,
            out_len,
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_session_format(
    handle: u64,
    emit_kind: u32,
    selection_only: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| {
        let session = get_session(handle)?;
        copy_staged_bytes(
            || {
                session
                    .format(emit_kind, selection_only != 0)
                    .map_err(ghostty_err)
            },
            dst,
            cap,
            out_len,
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_session_hyperlink_at(
    handle: u64,
    col: u16,
    row: u16,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        if dst.is_null() {
            let url = session.hyperlink_at(col, row).filter(|s| !s.is_empty());
            match url {
                Some(bytes) => {
                    if out_len.is_null() {
                        return Err(invalid_arg("out_len is null"));
                    }
                    *out_len = bytes.len();
                    crate::stage_bytes(bytes);
                    Ok(())
                }
                None => Err((STATUS_EMPTY, "no hyperlink at cell".to_owned())),
            }
        } else {
            match crate::take_staged_bytes() {
                Some(bytes) => {
                    if out_len.is_null() {
                        return Err(invalid_arg("out_len is null"));
                    }
                    *out_len = bytes.len();
                    if cap < bytes.len() {
                        crate::stage_bytes(bytes);
                        return Err((
                            crate::STATUS_BUFFER_TOO_SMALL,
                            "buffer too small".to_owned(),
                        ));
                    }
                    if !bytes.is_empty() {
                        std::ptr::copy_nonoverlapping(bytes.as_ptr(), dst, bytes.len());
                    }
                    Ok(())
                }
                None => {
                    let bytes = session.hyperlink_at(col, row).unwrap_or_default();
                    if out_len.is_null() {
                        return Err(invalid_arg("out_len is null"));
                    }
                    *out_len = bytes.len();
                    if cap < bytes.len() {
                        return Err((
                            crate::STATUS_BUFFER_TOO_SMALL,
                            "buffer too small".to_owned(),
                        ));
                    }
                    if !bytes.is_empty() {
                        std::ptr::copy_nonoverlapping(bytes.as_ptr(), dst, bytes.len());
                    }
                    Ok(())
                }
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scroll_delta(handle: u64, rows: i64) -> i32 {
    run_api(|| {
        get_session(handle)?.scroll_delta(rows);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scroll_to(handle: u64, row: u64) -> i32 {
    run_api(|| {
        get_session(handle)?.scroll_to(row);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scroll_prompt(handle: u64, delta: i64) -> i32 {
    run_api(|| {
        get_session(handle)?.scroll_prompt(delta);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scroll_to_top(handle: u64) -> i32 {
    run_api(|| {
        get_session(handle)?.scroll_top();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scroll_to_bottom(handle: u64) -> i32 {
    run_api(|| {
        get_session(handle)?.scroll_bottom();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_scrollbar(handle: u64, out_scrollbar: *mut GuiScrollbar) -> i32 {
    run_api(|| unsafe {
        if out_scrollbar.is_null() {
            return Err(invalid_arg("out_scrollbar is null"));
        }
        *out_scrollbar = get_session(handle)?.scrollbar();
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_search_set(handle: u64, needle: *const u8, needle_len: usize) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        if session.search_set(bytes(needle, needle_len)?) {
            Ok(())
        } else {
            Err(ghostty_err("search set failed"))
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_search_step(handle: u64, forward: i32) -> i32 {
    run_api(|| {
        get_session(handle)?.search_step(forward);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_search_stats(
    handle: u64,
    out_total: *mut u64,
    out_selected: *mut u64,
) -> i32 {
    run_api(|| unsafe {
        if out_total.is_null() || out_selected.is_null() {
            return Err(invalid_arg("search stats out pointer is null"));
        }
        let (total, selected) = get_session(handle)?.search_stats();
        *out_total = total;
        *out_selected = selected;
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_apply_theme(handle: u64, theme: *const GuiTheme) -> i32 {
    run_api(|| unsafe {
        let Some(theme) = theme.as_ref() else {
            return Err(invalid_arg("theme is null"));
        };
        get_session(handle)?.apply_theme(theme);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_minimum_contrast(handle: u64, ratio: f32) -> i32 {
    run_api(|| {
        get_session(handle)?.set_minimum_contrast(ratio);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_scrollback_limits(
    handle: u64,
    max_bytes: usize,
    max_lines: usize,
) -> i32 {
    run_api(|| {
        get_session(handle)?.set_scrollback_limits(max_bytes, max_lines);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_kitty_image_limit(handle: u64, limit: usize) -> i32 {
    run_api(|| {
        get_session(handle)?.set_kitty_image_limit(limit);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_title_report(handle: u64, enabled: i32) -> i32 {
    run_api(|| {
        get_session(handle)?.set_title_report(enabled != 0);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_set_clipboard_text(handle: u64, input: *const u8, len: usize) -> i32 {
    run_api(|| unsafe {
        get_session(handle)?.set_clipboard_text(bytes(input, len)?);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_session_acquire_frame(handle: u64, out_frame: *mut u64) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        let frame = session.acquire_frame().map_err(ghostty_err)?;
        let id = FRAMES.insert(frame);
        out_u64(out_frame, id)
    })
}

#[no_mangle]
pub extern "C" fn gui_frame_view(frame: u64, out_view: *mut GuiFrameView) -> i32 {
    run_api(|| unsafe {
        if out_view.is_null() {
            return Err(invalid_arg("out_view is null"));
        }
        let frame = FRAMES.get(frame).ok_or_else(invalid_handle)?;
        let view = GuiFrameView {
            struct_size: std::mem::size_of::<GuiFrameView>() as u32,
            abi_version: 1,
            dirty: frame.dirty,
            flags: frame.flags,
            cols: frame.cols,
            rows: frame.rows,
            cursor_x: frame.cursor_x,
            cursor_y: frame.cursor_y,
            cursor_style: frame.cursor_style,
            cursor_flags: frame.cursor_flags,
            default_bg: frame.default_bg,
            default_fg: frame.default_fg,
            cursor_color: frame.cursor_color,
            scrollbar_total: frame.scrollbar.total,
            scrollbar_offset: frame.scrollbar.offset,
            scrollbar_len: frame.scrollbar.len,
            revision: frame.revision,
            selection_hash: frame.selection_hash,
            search_total: frame.search_total,
            search_selected: frame.search_selected,
            row_count: frame.row_items.len(),
            cell_count: frame.cell_items.len(),
            strings_len: frame.strings.len(),
            image_count: frame.images.len(),
            row_items: frame.row_items.as_ptr(),
            cell_items: frame.cell_items.as_ptr(),
            strings: frame.strings.as_ptr(),
            images: if frame.images.is_empty() {
                ptr::null()
            } else {
                frame.images.as_ptr()
            },
        };
        *out_view = view;
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_frame_retain(frame: u64) -> i32 {
    run_api(|| {
        if FRAMES.retain(frame) {
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_frame_release(frame: u64) -> i32 {
    run_api(|| {
        if FRAMES.release(frame) {
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_kitty_image_info(
    handle: u64,
    image_id: u64,
    out_w: *mut u32,
    out_h: *mut u32,
    out_format: *mut u32,
    out_generation: *mut u64,
    out_pixel_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out_w.is_null()
            || out_h.is_null()
            || out_format.is_null()
            || out_generation.is_null()
            || out_pixel_len.is_null()
        {
            return Err(invalid_arg("kitty info out pointer is null"));
        }
        let session = get_session(handle)?;
        match session.kitty_image_info(image_id) {
            Ok((w, h, fmt, gen, len)) => {
                *out_w = w;
                *out_h = h;
                *out_format = fmt;
                *out_generation = gen;
                *out_pixel_len = len;
                Ok(())
            }
            Err(message) if message.contains("not found") => Err((STATUS_EMPTY, message)),
            Err(message) => Err(ghostty_err(message)),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_session_copy_kitty_image_pixels(
    handle: u64,
    image_id: u64,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let session = get_session(handle)?;
        let pixels = session.kitty_image_pixels(image_id).map_err(|e| {
            if e.contains("not found") {
                (STATUS_EMPTY, e)
            } else {
                ghostty_err(e)
            }
        })?;
        copy_out(&pixels, dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_session_snapshot_encode(
    handle: u64,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| {
        let session = get_session(handle)?;
        copy_native_snapshot(
            || session.snapshot_encode_alloc().map_err(ghostty_err),
            dst,
            cap,
            out_len,
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_snapshot_to_vt(
    snapshot: *const u8,
    snapshot_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let input = bytes(snapshot, snapshot_len)?;
        copy_staged_bytes(
            || snapshot_to_vt(input).map_err(ghostty_err),
            dst,
            cap,
            out_len,
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_session_poll_events(handle: u64, out_events: *mut u64) -> i32 {
    run_api(|| unsafe {
        if out_events.is_null() {
            return Err(invalid_arg("out_events is null"));
        }
        let session = get_session(handle)?;
        let (records, dropped) = session.poll_event_records();
        if records.is_empty() {
            *out_events = 0;
            return Err((STATUS_EMPTY, "no events".to_owned()));
        }
        let batch = GuiEventBatch::from_records(records, dropped);
        *out_events = EVENTS.insert(Arc::new(batch));
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_events_view(events: u64, out_view: *mut GuiEventsView) -> i32 {
    run_api(|| unsafe {
        if out_view.is_null() {
            return Err(invalid_arg("out_view is null"));
        }
        let batch = EVENTS.get(events).ok_or_else(invalid_handle)?;
        *out_view = GuiEventsView {
            struct_size: std::mem::size_of::<GuiEventsView>() as u32,
            count: batch.events.len() as u32,
            dropped: batch.dropped,
            strings_len: batch.strings.len(),
            events: batch.events.as_ptr(),
            strings: batch.strings.as_ptr(),
        };
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_events_retain(events: u64) -> i32 {
    run_api(|| {
        if EVENTS.retain(events) {
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_events_release(events: u64) -> i32 {
    run_api(|| {
        if EVENTS.release(events) {
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

#[cfg(test)]
mod staging_tests {
    use super::*;
    use gui_core::terminal::vt::raw as r;

    #[test]
    fn staged_two_phase_format_isolates_sessions_and_supports_direct_calls() {
        unsafe {
            let mut a = 0u64;
            let mut b = 0u64;
            assert_eq!(
                gui_session_create(0, ptr::null(), 0, 80, 24, ptr::null(), &mut a),
                0
            );
            assert_eq!(
                gui_session_create(0, ptr::null(), 0, 80, 24, ptr::null(), &mut b),
                0
            );
            assert_eq!(gui_session_feed_vt(a, b"alpha".as_ptr(), 5), 0);
            assert_eq!(gui_session_feed_vt(b, b"bravo".as_ptr(), 5), 0);

            // Query on A stages A, query on B replaces staging with B; copying must return B.
            let mut len_a = 0usize;
            assert_eq!(
                gui_session_format(a, r::FORMAT_PLAIN as u32, 0, ptr::null_mut(), 0, &mut len_a),
                0
            );
            assert!(len_a > 0);
            let mut len_b = 0usize;
            assert_eq!(
                gui_session_format(b, r::FORMAT_PLAIN as u32, 0, ptr::null_mut(), 0, &mut len_b),
                0
            );
            assert_eq!(len_a, len_b);
            let mut out = vec![0u8; len_b];
            assert_eq!(
                gui_session_format(
                    b,
                    r::FORMAT_PLAIN as u32,
                    0,
                    out.as_mut_ptr(),
                    out.len(),
                    &mut len_b
                ),
                0
            );
            let text_b = String::from_utf8_lossy(&out[..len_b]).into_owned();
            assert!(
                text_b.contains("bravo"),
                "staged buffer must belong to session B, got {text_b:?}"
            );

            // Re-query A then copy returns A, not stale B.
            assert_eq!(
                gui_session_format(a, r::FORMAT_PLAIN as u32, 0, ptr::null_mut(), 0, &mut len_a),
                0
            );
            let mut out_a = vec![0u8; len_a];
            assert_eq!(
                gui_session_format(
                    a,
                    r::FORMAT_PLAIN as u32,
                    0,
                    out_a.as_mut_ptr(),
                    out_a.len(),
                    &mut len_a
                ),
                0
            );
            assert!(String::from_utf8_lossy(&out_a[..len_a]).contains("alpha"));

            // Direct non-query call into a caller-provided buffer without prior dst=NULL.
            let mut direct = vec![0u8; 65536];
            let mut direct_len = 0usize;
            assert_eq!(
                gui_session_format(
                    b,
                    r::FORMAT_PLAIN as u32,
                    0,
                    direct.as_mut_ptr(),
                    direct.len(),
                    &mut direct_len
                ),
                0
            );
            assert!(String::from_utf8_lossy(&direct[..direct_len]).contains("bravo"));

            gui_session_release(a);
            gui_session_release(b);
        }
    }
}
