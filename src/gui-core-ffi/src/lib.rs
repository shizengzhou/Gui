mod config_api;
mod keys_wave3_api;
mod mac_api;
mod pure_api;
mod pure_wave2_api;
mod registry;
mod session_api;
mod session_ext_api;
mod text_theme_wave3_api;

use std::cell::RefCell;
use std::panic::{catch_unwind, AssertUnwindSafe};

pub(crate) const STATUS_OK: i32 = 0;
pub(crate) const STATUS_EMPTY: i32 = 1;
pub(crate) const STATUS_BUFFER_TOO_SMALL: i32 = 2;
pub(crate) const STATUS_INVALID_ARG: i32 = 3;
pub(crate) const STATUS_INVALID_HANDLE: i32 = 4;
#[allow(dead_code)]
pub(crate) const STATUS_UNSUPPORTED: i32 = 5;
pub(crate) const STATUS_IO: i32 = 6;
pub(crate) const STATUS_PANIC: i32 = 7;
pub(crate) const STATUS_GHOSTTY: i32 = 8;
pub(crate) const STATUS_PENDING: i32 = 9;

pub(crate) type ApiResult = Result<(), (i32, String)>;

pub(crate) fn copy_staged_bytes<F>(
    compute: F,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> ApiResult
where
    F: FnOnce() -> Result<Vec<u8>, (i32, String)>,
{
    if out_len.is_null() {
        return Err(invalid_arg("out_len is null"));
    }
    unsafe {
        if dst.is_null() {
            let bytes = compute()?;
            *out_len = bytes.len();
            BYTE_STAGING.with(|slot| *slot.borrow_mut() = Some(bytes));
            return Ok(());
        }

        let staged = BYTE_STAGING.with(|slot| slot.borrow_mut().take());
        if let Some(bytes) = staged {
            if cap < bytes.len() {
                *out_len = bytes.len();
                BYTE_STAGING.with(|slot| *slot.borrow_mut() = Some(bytes));
                return Err((STATUS_BUFFER_TOO_SMALL, "buffer too small".to_owned()));
            }
            if !bytes.is_empty() {
                std::ptr::copy_nonoverlapping(bytes.as_ptr(), dst, bytes.len());
            }
            *out_len = bytes.len();
            return Ok(());
        }

        let bytes = compute()?;
        if cap < bytes.len() {
            *out_len = bytes.len();
            return Err((STATUS_BUFFER_TOO_SMALL, "buffer too small".to_owned()));
        }
        if !bytes.is_empty() {
            std::ptr::copy_nonoverlapping(bytes.as_ptr(), dst, bytes.len());
        }
        *out_len = bytes.len();
        Ok(())
    }
}

thread_local! {
    static BYTE_STAGING: std::cell::RefCell<Option<Vec<u8>>> = const { std::cell::RefCell::new(None) };
}

struct NativeSnapGuard {
    ptr: usize,
    len: usize,
}

impl Drop for NativeSnapGuard {
    fn drop(&mut self) {
        gui_core::terminal::vt::session::SessionCore::free_native_bytes(self.ptr, self.len);
    }
}

thread_local! {
    static SNAP_STAGING: std::cell::RefCell<Option<NativeSnapGuard>> = const { std::cell::RefCell::new(None) };
}

pub(crate) fn copy_native_snapshot(
    compute: impl FnOnce() -> Result<(usize, usize), (i32, String)>,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> ApiResult {
    if out_len.is_null() {
        return Err(invalid_arg("out_len is null"));
    }
    unsafe {
        if dst.is_null() {
            let (ptr, len) = compute()?;
            *out_len = len;
            SNAP_STAGING.with(|slot| *slot.borrow_mut() = Some(NativeSnapGuard { ptr, len }));
            return Ok(());
        }

        let guard_opt = SNAP_STAGING.with(|slot| slot.borrow_mut().take());
        if let Some(guard) = guard_opt {
            if cap < guard.len {
                *out_len = guard.len;
                SNAP_STAGING.with(|slot| *slot.borrow_mut() = Some(guard));
                return Err((STATUS_BUFFER_TOO_SMALL, "buffer too small".to_owned()));
            }
            std::ptr::copy_nonoverlapping(guard.ptr as *const u8, dst, guard.len);
            *out_len = guard.len;
            drop(guard);
            return Ok(());
        }

        let (ptr, len) = compute()?;
        let temp = NativeSnapGuard { ptr, len };
        if cap < temp.len {
            *out_len = temp.len;
            return Err((STATUS_BUFFER_TOO_SMALL, "buffer too small".to_owned()));
        }
        std::ptr::copy_nonoverlapping(temp.ptr as *const u8, dst, temp.len);
        *out_len = temp.len;
        Ok(())
    }
}

thread_local! {
    static LAST_ERROR: RefCell<String> = const { RefCell::new(String::new()) };
}

pub(crate) fn set_error(message: &str) {
    LAST_ERROR.with(|slot| *slot.borrow_mut() = message.to_owned());
}

pub(crate) fn run_api<F>(body: F) -> i32
where
    F: FnOnce() -> ApiResult,
{
    let result = catch_unwind(AssertUnwindSafe(body));
    match result {
        Ok(Ok(())) => STATUS_OK,
        Ok(Err((code, message))) => {
            set_error(&message);
            code
        }
        Err(_) => {
            set_error("panic contained at FFI boundary");
            STATUS_PANIC
        }
    }
}

pub(crate) fn invalid_arg(message: impl Into<String>) -> (i32, String) {
    (STATUS_INVALID_ARG, message.into())
}

pub(crate) fn invalid_handle() -> (i32, String) {
    (
        STATUS_INVALID_HANDLE,
        "invalid or released handle".to_owned(),
    )
}

#[allow(dead_code)]
pub(crate) fn unsupported(message: impl Into<String>) -> (i32, String) {
    (STATUS_UNSUPPORTED, message.into())
}

pub(crate) fn io_err(message: impl Into<String>) -> (i32, String) {
    (STATUS_IO, message.into())
}

pub(crate) fn ghostty_err(message: impl Into<String>) -> (i32, String) {
    (STATUS_GHOSTTY, message.into())
}

pub(crate) unsafe fn bytes<'a>(ptr: *const u8, len: usize) -> Result<&'a [u8], (i32, String)> {
    if len == 0 {
        return Ok(&[]);
    }
    if ptr.is_null() {
        return Err(invalid_arg("non-empty byte buffer has null pointer"));
    }
    Ok(std::slice::from_raw_parts(ptr, len))
}

pub(crate) unsafe fn text<'a>(ptr: *const u8, len: usize) -> Result<&'a str, (i32, String)> {
    let slice = bytes(ptr, len)?;
    std::str::from_utf8(slice).map_err(|_| invalid_arg("expected UTF-8 text"))
}

pub(crate) unsafe fn copy_out(
    value: &[u8],
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> ApiResult {
    if out_len.is_null() {
        return Err(invalid_arg("out_len is null"));
    }
    *out_len = value.len();
    if dst.is_null() {
        return Ok(());
    }
    if cap < value.len() {
        return Err((STATUS_BUFFER_TOO_SMALL, "buffer too small".to_owned()));
    }
    if !value.is_empty() {
        std::ptr::copy_nonoverlapping(value.as_ptr(), dst, value.len());
    }
    Ok(())
}

#[no_mangle]
pub extern "C" fn gui_core_abi_version() -> u32 {
    1
}

#[no_mangle]
pub extern "C" fn gui_last_error_copy(dst: *mut u8, cap: usize, out_len: *mut usize) -> i32 {
    let message = LAST_ERROR.with(|slot| slot.borrow().as_bytes().to_vec());
    run_api(|| unsafe { copy_out(&message, dst, cap, out_len) })
}

#[cfg(test)]
mod ffi_boundary_tests {
    use super::*;

    #[test]
    fn panicking_export_body_returns_panic_status_and_recovers() {
        let code = run_api(|| -> ApiResult { panic!("deliberate test panic inside ffi body") });
        assert_eq!(code, STATUS_PANIC);
        let msg = LAST_ERROR.with(|s| s.borrow().clone());
        assert!(
            msg.contains("panic"),
            "last error should describe panic: {msg}"
        );
        assert_eq!(run_api(|| Ok(())), STATUS_OK);
        assert_eq!(crate::gui_core_abi_version(), 1);
    }
}

pub(crate) fn stage_bytes(bytes: Vec<u8>) {
    BYTE_STAGING.with(|slot| *slot.borrow_mut() = Some(bytes));
}

pub(crate) fn take_staged_bytes() -> Option<Vec<u8>> {
    BYTE_STAGING.with(|slot| slot.borrow_mut().take())
}
