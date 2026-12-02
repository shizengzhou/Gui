//! Minimal Win32 clipboard text access for the selection/paste commands.
use std::ffi::c_void;

type Hwnd = *mut c_void;
type Handle = *mut c_void;

const CF_UNICODETEXT: u32 = 13;
const GMEM_MOVEABLE: u32 = 0x0002;

#[link(name = "user32")]
unsafe extern "system" {
    fn OpenClipboard(owner: Hwnd) -> i32;
    fn CloseClipboard() -> i32;
    fn EmptyClipboard() -> i32;
    fn SetClipboardData(format: u32, data: Handle) -> Handle;
    fn GetClipboardData(format: u32) -> Handle;
    fn IsClipboardFormatAvailable(format: u32) -> i32;
}

#[link(name = "kernel32")]
unsafe extern "system" {
    fn GlobalAlloc(flags: u32, bytes: usize) -> Handle;
    fn GlobalLock(handle: Handle) -> *mut u8;
    fn GlobalUnlock(handle: Handle) -> i32;
    fn lstrlenW(text: *const u16) -> i32;
}

pub fn copy_text(text: &str) -> bool {
    let mut utf16: Vec<u16> = text.encode_utf16().collect();
    utf16.push(0);
    unsafe {
        if OpenClipboard(std::ptr::null_mut()) == 0 {
            return false;
        }
        let _ = EmptyClipboard();
        let bytes = utf16.len() * std::mem::size_of::<u16>();
        let handle = GlobalAlloc(GMEM_MOVEABLE, bytes);
        if handle.is_null() {
            let _ = CloseClipboard();
            return false;
        }
        let target = GlobalLock(handle);
        if target.is_null() {
            let _ = CloseClipboard();
            return false;
        }
        std::ptr::copy_nonoverlapping(utf16.as_ptr() as *const u8, target, bytes);
        let _ = GlobalUnlock(handle);
        let stored = SetClipboardData(CF_UNICODETEXT, handle);
        let _ = CloseClipboard();
        !stored.is_null()
    }
}

pub fn paste_text() -> Option<String> {
    unsafe {
        if IsClipboardFormatAvailable(CF_UNICODETEXT) == 0
            || OpenClipboard(std::ptr::null_mut()) == 0
        {
            return None;
        }
        let handle = GetClipboardData(CF_UNICODETEXT);
        if handle.is_null() {
            let _ = CloseClipboard();
            return None;
        }
        let data = GlobalLock(handle);
        if data.is_null() {
            let _ = CloseClipboard();
            return None;
        }
        let len = lstrlenW(data as *const u16).max(0) as usize;
        let text = String::from_utf16_lossy(std::slice::from_raw_parts(data as *const u16, len));
        let _ = GlobalUnlock(handle);
        let _ = CloseClipboard();
        Some(text)
    }
}
