use std::ffi::c_void;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::{Mutex, OnceLock};

pub type HostPngDecodeFn = unsafe extern "C" fn(
    userdata: *mut c_void,
    png: *const u8,
    png_len: usize,
    out_w: *mut u32,
    out_h: *mut u32,
    rgba_dst: *mut u8,
    rgba_cap: usize,
    out_rgba_len: *mut usize,
) -> i32;

#[derive(Clone, Copy)]
pub struct PngDecoderRegistration {
    pub userdata: usize,
    pub decode: HostPngDecodeFn,
}

static REGISTRATION: OnceLock<Mutex<Option<PngDecoderRegistration>>> = OnceLock::new();
static NATIVE_STATUS: OnceLock<i32> = OnceLock::new();

unsafe extern "C" {
    fn ghostty_sys_set(option: i32, value: *const c_void) -> i32;
    fn ghostty_alloc(allocator: *const c_void, len: usize) -> *mut u8;
    fn ghostty_free(allocator: *const c_void, ptr: *mut u8, len: usize);
}

#[repr(C)]
struct RawSysImage {
    width: u32,
    height: u32,
    data: *mut u8,
    data_len: usize,
}

fn slot() -> &'static Mutex<Option<PngDecoderRegistration>> {
    REGISTRATION.get_or_init(|| Mutex::new(None))
}

pub fn register_png_decoder(registration: PngDecoderRegistration) -> Result<(), String> {
    let mut guard = slot().lock().unwrap_or_else(|e| e.into_inner());
    *guard = Some(registration);
    drop(guard);

    let status = *NATIVE_STATUS
        .get_or_init(|| unsafe { ghostty_sys_set(2, png_decode_trampoline as *const c_void) });
    if status == 0 {
        Ok(())
    } else {
        Err(format!(
            "ghostty_sys_set(DECODE_PNG) failed result={status}"
        ))
    }
}

unsafe extern "C" fn png_decode_trampoline(
    _userdata: *mut c_void,
    allocator: *const c_void,
    data: *const u8,
    data_len: usize,
    out: *mut RawSysImage,
) -> bool {
    catch_unwind(AssertUnwindSafe(|| unsafe {
        if out.is_null() || data.is_null() || data_len == 0 || allocator.is_null() {
            return false;
        }
        let registration = {
            let guard = slot().lock().unwrap_or_else(|e| e.into_inner());
            match *guard {
                Some(reg) => reg,
                None => return false,
            }
        };
        let mut width = 0u32;
        let mut height = 0u32;
        let mut needed = 0usize;
        let probe_status = (registration.decode)(
            registration.userdata as *mut c_void,
            data,
            data_len,
            &mut width,
            &mut height,
            std::ptr::null_mut(),
            0,
            &mut needed,
        );
        if probe_status != 0 && probe_status != 2 {
            return false;
        }
        let expected = (width as usize)
            .checked_mul(height as usize)
            .and_then(|v| v.checked_mul(4));
        let capacity = match expected {
            Some(value)
                if value > 0 && value <= 512 * 1024 * 1024 && (needed == 0 || needed == value) =>
            {
                value
            }
            _ => return false,
        };
        let buffer = ghostty_alloc(allocator, capacity);
        if buffer.is_null() {
            return false;
        }
        let mut written = 0usize;
        let decode_status = (registration.decode)(
            registration.userdata as *mut c_void,
            data,
            data_len,
            &mut width,
            &mut height,
            buffer,
            capacity,
            &mut written,
        );
        if decode_status != 0 || written != capacity {
            ghostty_free(allocator, buffer, capacity);
            return false;
        }
        (*out).width = width;
        (*out).height = height;
        (*out).data = buffer;
        (*out).data_len = capacity;
        true
    }))
    .unwrap_or(false)
}
