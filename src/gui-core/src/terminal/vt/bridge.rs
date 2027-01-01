use super::bindings::{GhosttyColorScheme, GhosttyDeviceAttributes, GhosttyTerminalProgressReport};
use super::frame::EventRecord;
use super::session::CallbackGate;
use std::ffi::{c_char, c_int, c_void};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::ptr;
use std::sync::{Arc, Condvar, Mutex};
use std::time::{Duration, Instant};

pub const EVENT_OUTPUT_DIRTY: u32 = 1;
pub const EVENT_TITLE_CHANGED: u32 = 2;
pub const EVENT_PWD_CHANGED: u32 = 3;
pub const EVENT_BELL: u32 = 4;
pub const EVENT_EXITED: u32 = 5;
pub const EVENT_SEMANTIC_PROMPT: u32 = 6;
pub const EVENT_CLIPBOARD_WRITE: u32 = 7;
pub const EVENT_COMMAND_FINISHED: u32 = 8;
pub const EVENT_RESET: u32 = 14;
pub const EVENT_RENDER_HOLD: u32 = 15;

#[repr(C)]
#[derive(Clone, Copy)]
pub struct RawDesktopNotification {
    pub title: RawString,
    pub body: RawString,
}

#[repr(C)]
#[derive(Clone, Copy)]
pub struct RawResizeGrid {
    pub rows: u16,
    pub columns: u16,
}

#[repr(C)]
#[derive(Clone, Copy)]
pub union RawResizeValue {
    pub grid: RawResizeGrid,
    pub align: [u64; 2],
}

#[repr(C)]
#[derive(Clone, Copy)]
pub struct RawResizeWindow {
    pub tag: c_int,
    pub value: RawResizeValue,
}

#[repr(C)]
pub struct RawProgramStatus {
    pub state: c_int,
    pub kind: c_int,
    pub progress: i8,
    pub id: RawString,
    pub app: RawString,
    pub title: RawString,
    pub message: RawString,
}

const _: () = assert!(std::mem::size_of::<RawDesktopNotification>() == 32);
const _: () = assert!(std::mem::size_of::<RawResizeWindow>() == 24);
const _: () = assert!(std::mem::size_of::<RawProgramStatus>() == 80);
const _: () = assert!(std::mem::offset_of!(RawProgramStatus, id) == 16);
const _: () = assert!(std::mem::offset_of!(RawProgramStatus, message) == 64);

pub const EVENT_PROGRAM_STATUS_KIND_MASK: u32 = 0xFF;

#[derive(Clone, Debug)]
pub struct ProgramStatusData {
    pub state: i32,
    pub kind: i32,
    pub progress: i32,
    pub active: bool,
    pub title: Vec<u8>,
    pub message: Vec<u8>,
    pub app: Vec<u8>,
    pub id: Vec<u8>,
}

impl Default for ProgramStatusData {
    fn default() -> Self {
        Self {
            state: 0,
            kind: 0,
            progress: -1,
            active: false,
            title: Vec::new(),
            message: Vec::new(),
            app: Vec::new(),
            id: Vec::new(),
        }
    }
}

pub struct EnquirySlot {
    pub current: Vec<u8>,
    pub retired: Vec<Vec<u8>>,
}

pub const TDATA_TITLE: c_int = 12;
pub const TDATA_PWD: c_int = 13;

unsafe extern "C" {
    fn ghostty_terminal_get(term: *mut c_void, data: c_int, out: *mut c_void) -> c_int;
}

#[repr(C)]
#[derive(Clone, Copy)]
pub struct RawString {
    pub ptr: *const u8,
    pub len: usize,
}

#[repr(C)]
pub struct RawSizeReport {
    pub rows: u16,
    pub columns: u16,
    pub cell_width: u32,
    pub cell_height: u32,
}

#[repr(C)]
pub struct RawSemanticPrompt {
    pub kind: c_int,
    pub prompt_kind: c_int,
    pub has_exit_code: bool,
    pub exit_code: i32,
    pub command: RawString,
    pub error: RawString,
}

#[repr(C)]
#[derive(Clone, Copy)]
pub struct RawClipboardContent {
    pub mime: RawString,
    pub data: RawString,
}

#[repr(C)]
pub struct RawClipboardWrite {
    pub location: c_int,
    pub contents: *const RawClipboardContent,
    pub contents_len: usize,
    pub name: RawString,
    pub granted: bool,
    pub can_remember: bool,
    pub ctx: *const c_void,
    pub reply: unsafe extern "C" fn(*const RawClipboardWrite, *const RawClipboardWriteReply),
}

#[repr(C)]
pub struct RawClipboardWriteReply {
    pub size: usize,
    pub result: c_int,
    pub remember: bool,
}

#[repr(C)]
pub struct RawClipboardRead {
    pub location: c_int,
    pub mimes: *const RawString,
    pub mimes_len: usize,
    pub list: bool,
    pub name: RawString,
    pub granted: bool,
    pub can_remember: bool,
    pub ctx: *const c_void,
    pub reply: unsafe extern "C" fn(*const RawClipboardRead, *const RawClipboardReadReply),
}

#[repr(C)]
pub struct RawClipboardReadReply {
    pub size: usize,
    pub result: c_int,
    pub contents: *const RawClipboardContent,
    pub contents_len: usize,
    pub available: *const RawString,
    pub available_len: usize,
    pub remember: bool,
}

#[repr(C)]
pub struct GuiClipboardContent {
    pub mime: RawString,
    pub data: RawString,
}

#[repr(C)]
pub struct GuiClipboardReadReq {
    pub location: c_int,
    pub mimes: *const RawString,
    pub mimes_len: usize,
    pub list: c_int,
    pub name: RawString,
    pub granted: c_int,
    pub can_remember: c_int,
}

#[repr(C)]
pub struct GuiClipboardReadReply {
    pub result: c_int,
    pub contents: *const GuiClipboardContent,
    pub contents_len: usize,
    pub available: *const RawString,
    pub available_len: usize,
    pub remember: c_int,
}

#[repr(C)]
pub struct GuiClipboardWriteReq {
    pub location: c_int,
    pub contents: *const GuiClipboardContent,
    pub contents_len: usize,
    pub name: RawString,
    pub granted: c_int,
    pub can_remember: c_int,
}

#[repr(C)]
pub struct GuiClipboardWriteReply {
    pub result: c_int,
    pub remember: c_int,
}

pub type GuiClipboardReadHostFn = unsafe extern "C" fn(
    *mut c_void,
    *const GuiClipboardReadReq,
    *mut GuiClipboardReadReply,
) -> i32;
pub type GuiClipboardWriteHostFn = unsafe extern "C" fn(
    *mut c_void,
    *const GuiClipboardWriteReq,
    *mut GuiClipboardWriteReply,
) -> i32;

const _: () = assert!(std::mem::size_of::<RawSizeReport>() == 12);
const _: () = assert!(std::mem::size_of::<RawSemanticPrompt>() == 48);
const _: () = assert!(std::mem::size_of::<RawClipboardContent>() == 32);
const _: () = assert!(std::mem::size_of::<RawClipboardWrite>() == 64);
const _: () = assert!(std::mem::size_of::<RawClipboardWriteReply>() == 16);
const _: () = assert!(std::mem::size_of::<RawClipboardRead>() == 72);
const _: () = assert!(std::mem::size_of::<RawClipboardReadReply>() == 56);

struct EventHubInner {
    records: Vec<EventRecord>,
    generation: u64,
    dropped: u64,
}

pub struct EventHub {
    inner: Mutex<EventHubInner>,
    cv: Condvar,
}

impl EventHub {
    pub fn new() -> Self {
        Self {
            inner: Mutex::new(EventHubInner {
                records: Vec::new(),
                generation: 1,
                dropped: 0,
            }),
            cv: Condvar::new(),
        }
    }

    pub fn push(&self, record: EventRecord) {
        let mut inner = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        if record.kind == EVENT_OUTPUT_DIRTY {
            if let Some(last) = inner.records.last_mut() {
                if last.kind == EVENT_OUTPUT_DIRTY {
                    last.a = record.a;
                }
            } else {
                inner.records.push(record);
            }
        } else {
            const MAX_EVENTS: usize = 16384;
            if inner.records.len() >= MAX_EVENTS {
                inner.records.remove(0);
                inner.dropped += 1;
            }
            inner.records.push(record);
        }
        inner.generation = inner.generation.wrapping_add(1).max(1);
        self.cv.notify_all();
    }

    pub fn bump_generation(&self) {
        let mut inner = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        inner.generation = inner.generation.wrapping_add(1).max(1);
        self.cv.notify_all();
    }

    pub fn generation(&self) -> u64 {
        self.inner
            .lock()
            .unwrap_or_else(|e| e.into_inner())
            .generation
    }

    pub fn wait_generation(&self, after: u64, timeout_ms: u32) -> u64 {
        let deadline = Instant::now() + Duration::from_millis(timeout_ms as u64);
        let mut guard = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        while guard.generation == after {
            let now = Instant::now();
            if now >= deadline {
                break;
            }
            let remaining = deadline - now;
            let (next, res) = self
                .cv
                .wait_timeout(guard, remaining)
                .unwrap_or_else(|e| e.into_inner());
            guard = next;
            if res.timed_out() {
                break;
            }
        }
        guard.generation
    }

    pub fn drain(&self) -> (Vec<EventRecord>, u64) {
        let mut inner = self.inner.lock().unwrap_or_else(|e| e.into_inner());
        let records = std::mem::take(&mut inner.records);
        let dropped = std::mem::take(&mut inner.dropped);
        (records, dropped)
    }
}

pub struct CallbackBridge {
    pub replies: Mutex<Vec<u8>>,
    pub osc_pwd: Mutex<Option<String>>,
    pub cols: std::sync::atomic::AtomicU32,
    pub rows: std::sync::atomic::AtomicU32,
    pub cell_w: std::sync::atomic::AtomicU32,
    pub cell_h: std::sync::atomic::AtomicU32,
    pub at_prompt: std::sync::atomic::AtomicBool,
    pub command_running: std::sync::atomic::AtomicBool,
    pub shell_integration_engaged: std::sync::atomic::AtomicBool,
    pub semantic_prompt_active: std::sync::atomic::AtomicBool,
    pub pending_prompt_row_mark: std::sync::atomic::AtomicBool,
    pub prompt_row_ids: Mutex<Vec<u64>>,
    pub command_start: Mutex<Option<std::time::Instant>>,
    pub command_line: Mutex<Vec<u8>>,
    pub clipboard_write_allowed: std::sync::atomic::AtomicBool,
    pub clipboard_read_allowed: std::sync::atomic::AtomicBool,
    pub clipboard_text: Mutex<Vec<u8>>,
    pub enquiry: Mutex<EnquirySlot>,
    pub program_status: Mutex<ProgramStatusData>,
    pub color_scheme: std::sync::atomic::AtomicI32,
    pub xtversion: Mutex<EnquirySlot>,
    pub events: std::sync::Arc<EventHub>,
    pub gate: Arc<CallbackGate>,
}

impl CallbackBridge {
    pub fn set_enquiry(&self, bytes: Vec<u8>) {
        let mut slot = self.enquiry.lock().unwrap_or_else(|e| e.into_inner());
        let old = std::mem::replace(&mut slot.current, bytes);
        slot.retired.push(old);
    }

    pub fn set_xtversion(&self, bytes: Vec<u8>) {
        let mut slot = self.xtversion.lock().unwrap_or_else(|e| e.into_inner());
        let old = std::mem::replace(&mut slot.current, bytes);
        slot.retired.push(old);
    }

    pub fn new(
        events: std::sync::Arc<EventHub>,
        cols: u16,
        rows: u16,
        cell_w: u32,
        cell_h: u32,
        gate: Arc<CallbackGate>,
    ) -> Self {
        Self {
            replies: Mutex::new(Vec::new()),
            osc_pwd: Mutex::new(None),
            cols: std::sync::atomic::AtomicU32::new(cols as u32),
            rows: std::sync::atomic::AtomicU32::new(rows as u32),
            cell_w: std::sync::atomic::AtomicU32::new(cell_w),
            cell_h: std::sync::atomic::AtomicU32::new(cell_h),
            at_prompt: std::sync::atomic::AtomicBool::new(false),
            command_running: std::sync::atomic::AtomicBool::new(false),
            shell_integration_engaged: std::sync::atomic::AtomicBool::new(false),
            semantic_prompt_active: std::sync::atomic::AtomicBool::new(false),
            pending_prompt_row_mark: std::sync::atomic::AtomicBool::new(false),
            prompt_row_ids: Mutex::new(Vec::new()),
            command_start: Mutex::new(None),
            command_line: Mutex::new(Vec::new()),
            clipboard_write_allowed: std::sync::atomic::AtomicBool::new(true),
            clipboard_read_allowed: std::sync::atomic::AtomicBool::new(false),
            clipboard_text: Mutex::new(Vec::new()),
            enquiry: Mutex::new(EnquirySlot {
                current: Vec::new(),
                retired: Vec::new(),
            }),
            program_status: Mutex::new(ProgramStatusData::default()),
            color_scheme: std::sync::atomic::AtomicI32::new(1),
            xtversion: Mutex::new(EnquirySlot {
                current: Vec::new(),
                retired: Vec::new(),
            }),
            events,
            gate,
        }
    }

    pub fn take_replies(&self) -> Vec<u8> {
        let mut guard = self.replies.lock().unwrap_or_else(|e| e.into_inner());
        if guard.is_empty() {
            Vec::new()
        } else {
            std::mem::take(&mut *guard)
        }
    }

    pub fn set_geometry(&self, cols: u16, rows: u16, cell_w: u32, cell_h: u32) {
        use std::sync::atomic::Ordering;
        self.cols.store(cols as u32, Ordering::Relaxed);
        self.rows.store(rows as u32, Ordering::Relaxed);
        if cell_w > 0 {
            self.cell_w.store(cell_w, Ordering::Relaxed);
        }
        if cell_h > 0 {
            self.cell_h.store(cell_h, Ordering::Relaxed);
        }
    }
}

unsafe fn bridge<'a>(userdata: *mut c_void) -> Option<&'a CallbackBridge> {
    (userdata as *const CallbackBridge).as_ref()
}

fn read_terminal_string(term: *mut c_void, tag: c_int) -> Vec<u8> {
    unsafe {
        let mut value = RawString {
            ptr: ptr::null(),
            len: 0,
        };
        if ghostty_terminal_get(term, tag, &mut value as *mut RawString as *mut c_void) == 0
            && !value.ptr.is_null()
            && value.len > 0
        {
            std::slice::from_raw_parts(value.ptr, value.len).to_vec()
        } else {
            Vec::new()
        }
    }
}

fn decode_pwd(raw: &[u8]) -> String {
    let text = String::from_utf8_lossy(raw);
    let path = if let Some(rest) = text.strip_prefix("file://") {
        match rest.find('/') {
            Some(idx) => &rest[idx..],
            None => rest,
        }
    } else {
        text.as_ref()
    };
    let mut out = Vec::with_capacity(path.len());
    let bytes = path.as_bytes();
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' && i + 2 < bytes.len() {
            let h = (bytes[i + 1] as char).to_digit(16);
            let l = (bytes[i + 2] as char).to_digit(16);
            if let (Some(h), Some(l)) = (h, l) {
                out.push(((h << 4) | l) as u8);
                i += 3;
                continue;
            }
        }
        out.push(bytes[i]);
        i += 1;
    }
    let decoded = String::from_utf8_lossy(&out).into_owned();
    #[cfg(windows)]
    {
        let trimmed =
            if decoded.len() >= 3 && decoded.as_bytes()[0] == b'/' && decoded.as_bytes()[2] == b':'
            {
                &decoded[1..]
            } else {
                decoded.as_str()
            };
        trimmed.replace('/', "\\")
    }
    #[cfg(not(windows))]
    {
        decoded
    }
}

pub unsafe extern "C" fn on_write_pty(
    _term: *mut c_void,
    userdata: *mut c_void,
    data: *const u8,
    len: usize,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let Some(b) = bridge(userdata) {
            if !data.is_null() && len > 0 {
                let slice = std::slice::from_raw_parts(data, len);
                b.replies
                    .lock()
                    .unwrap_or_else(|e| e.into_inner())
                    .extend_from_slice(slice);
            }
        }
    }));
}

pub unsafe extern "C" fn on_title(term: *mut c_void, userdata: *mut c_void) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let Some(b) = bridge(userdata) {
            let title = read_terminal_string(term, TDATA_TITLE);
            b.events.push(EventRecord {
                kind: EVENT_TITLE_CHANGED,
                flags: 0,
                a: 0,
                b: 0,
                title: title.clone(),
                body: title,
            });
        }
    }));
}

pub unsafe extern "C" fn on_pwd(term: *mut c_void, userdata: *mut c_void) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let Some(b) = bridge(userdata) {
            let raw = read_terminal_string(term, TDATA_PWD);
            if !raw.is_empty() {
                let pwd = decode_pwd(&raw);
                *b.osc_pwd.lock().unwrap_or_else(|e| e.into_inner()) = Some(pwd.clone());
                b.events.push(EventRecord {
                    kind: EVENT_PWD_CHANGED,
                    flags: 0,
                    a: 0,
                    b: 0,
                    title: Vec::new(),
                    body: pwd.into_bytes(),
                });
            }
        }
    }));
}

pub unsafe extern "C" fn on_bell(_term: *mut c_void, userdata: *mut c_void) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let Some(b) = bridge(userdata) {
            b.events.push(EventRecord::simple(EVENT_BELL, 0, 0));
        }
    }));
}

pub unsafe extern "C" fn on_size(
    _term: *mut c_void,
    userdata: *mut c_void,
    out: *mut RawSizeReport,
) -> bool {
    catch_unwind(AssertUnwindSafe(|| unsafe {
        if out.is_null() {
            return false;
        }
        if let Some(b) = bridge(userdata) {
            use std::sync::atomic::Ordering;
            let rows = b.rows.load(Ordering::Relaxed) as u16;
            let columns = b.cols.load(Ordering::Relaxed) as u16;
            if rows == 0 || columns == 0 {
                return false;
            }
            (*out).rows = rows;
            (*out).columns = columns;
            (*out).cell_width = b.cell_w.load(Ordering::Relaxed);
            (*out).cell_height = b.cell_h.load(Ordering::Relaxed);
            true
        } else {
            false
        }
    }))
    .unwrap_or(false)
}

pub unsafe extern "C" fn on_semantic_prompt(
    _term: *mut c_void,
    userdata: *mut c_void,
    event: *const RawSemanticPrompt,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let (Some(b), Some(ev)) = (bridge(userdata), event.as_ref()) {
            use std::sync::atomic::Ordering;
            b.shell_integration_engaged.store(true, Ordering::Relaxed);
            match ev.kind {
                1 | 2 => {
                    b.at_prompt.store(true, Ordering::Relaxed);
                    b.command_running.store(false, Ordering::Relaxed);
                    b.semantic_prompt_active.store(true, Ordering::Relaxed);
                    b.pending_prompt_row_mark.store(true, Ordering::Relaxed);
                    if ev.kind == 1 {
                        let mut status = b.program_status.lock().unwrap_or_else(|e| e.into_inner());
                        if status.active && (status.state == 1 || status.state == 3) {
                            status.active = false;
                            status.state = 0;
                            status.progress = -1;
                        }
                    }
                }
                3 => {
                    b.at_prompt.store(false, Ordering::Relaxed);
                    b.command_running.store(true, Ordering::Relaxed);
                    b.semantic_prompt_active.store(false, Ordering::Relaxed);
                    *b.command_start.lock().unwrap_or_else(|e| e.into_inner()) =
                        Some(std::time::Instant::now());
                    *b.command_line.lock().unwrap_or_else(|e| e.into_inner()) =
                        copy_raw_string(ev.command);
                }
                4 => {
                    b.at_prompt.store(false, Ordering::Relaxed);
                    b.command_running.store(false, Ordering::Relaxed);
                    b.semantic_prompt_active.store(false, Ordering::Relaxed);
                }
                _ => {}
            }
            let code = if ev.has_exit_code { ev.exit_code } else { 0 };
            b.events.push(EventRecord {
                kind: EVENT_SEMANTIC_PROMPT,
                flags: (if ev.has_exit_code { 1 } else { 0 })
                    | ((ev.prompt_kind as u32 & 0x7FFF) << 1),
                a: ev.kind as i64,
                b: code as i64,
                title: copy_raw_string(ev.command),
                body: copy_raw_string(ev.error),
            });
            if ev.kind == 4 {
                let duration_ms = b
                    .command_start
                    .lock()
                    .unwrap_or_else(|e| e.into_inner())
                    .take()
                    .map(|start| start.elapsed().as_millis() as i64)
                    .unwrap_or(0);
                let command = std::mem::take(&mut *b.command_line.lock().unwrap_or_else(|e| e.into_inner()));
                b.events.push(EventRecord {
                    kind: EVENT_COMMAND_FINISHED,
                    flags: if ev.has_exit_code { 1 } else { 0 },
                    a: code as i64,
                    b: duration_ms,
                    title: command,
                    body: Vec::new(),
                });
            }
        }
    }));
}

pub unsafe extern "C" fn on_clipboard_write(
    _term: *mut c_void,
    userdata: *mut c_void,
    write: *const RawClipboardWrite,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        let Some(w) = write.as_ref() else { return };
        let Some(b) = bridge(userdata) else {
            (w.reply)(
                write,
                &RawClipboardWriteReply {
                    size: std::mem::size_of::<RawClipboardWriteReply>(),
                    result: 1,
                    remember: false,
                },
            );
            return;
        };
        let mut handled = false;
        b.gate.call(|cb| {
            if let Some(host_fn) = cb.clipboard_write {
                let req = GuiClipboardWriteReq {
                    location: w.location,
                    contents: w.contents as *const GuiClipboardContent,
                    contents_len: w.contents_len,
                    name: w.name,
                    granted: if w.granted { 1 } else { 0 },
                    can_remember: if w.can_remember { 1 } else { 0 },
                };
                let mut reply = GuiClipboardWriteReply {
                    result: 1,
                    remember: 0,
                };
                if host_fn(cb.userdata as *mut c_void, &req, &mut reply) != 0 {
                    // Consume the host reply while the gate still counts this
                    // callback in flight, so reply buffers cannot be released
                    // between host return and terminal consumption.
                    (w.reply)(
                        write,
                        &RawClipboardWriteReply {
                            size: std::mem::size_of::<RawClipboardWriteReply>(),
                            result: reply.result,
                            remember: reply.remember != 0,
                        },
                    );
                    b.events.push(EventRecord {
                        kind: EVENT_CLIPBOARD_WRITE,
                        flags: if reply.result == 0 { 1 } else { 0 },
                        a: w.location as i64,
                        b: 0,
                        title: Vec::new(),
                        body: Vec::new(),
                    });
                    handled = true;
                }
            }
        });
        if handled {
            return;
        }
        let allowed = b
            .clipboard_write_allowed
            .load(std::sync::atomic::Ordering::Relaxed);
        let mut text = Vec::new();
        if !w.contents.is_null() && w.contents_len > 0 {
            let slice = std::slice::from_raw_parts(w.contents, w.contents_len);
            let preferred = slice
                .iter()
                .position(|c| {
                    c.mime.len >= 5
                        && !c.mime.ptr.is_null()
                        && std::slice::from_raw_parts(c.mime.ptr, c.mime.len)
                            .starts_with(b"text/plain")
                })
                .or(if slice.is_empty() { None } else { Some(0) });
            if let Some(idx) = preferred {
                let data = slice[idx].data;
                if !data.ptr.is_null() && data.len > 0 {
                    text.extend_from_slice(std::slice::from_raw_parts(data.ptr, data.len));
                }
            }
        }
        let result = if allowed { 0 } else { 1 };
        (w.reply)(
            write,
            &RawClipboardWriteReply {
                size: std::mem::size_of::<RawClipboardWriteReply>(),
                result,
                remember: false,
            },
        );
        b.events.push(EventRecord {
            kind: EVENT_CLIPBOARD_WRITE,
            flags: if allowed { 1 } else { 0 },
            a: w.location as i64,
            b: text.len() as i64,
            title: Vec::new(),
            body: text,
        });
    }));
}

pub unsafe extern "C" fn on_clipboard_read(
    _term: *mut c_void,
    userdata: *mut c_void,
    read: *const RawClipboardRead,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        let Some(r) = read.as_ref() else { return };
        let Some(b) = bridge(userdata) else {
            (r.reply)(
                read,
                &RawClipboardReadReply {
                    size: std::mem::size_of::<RawClipboardReadReply>(),
                    result: 1,
                    contents: ptr::null(),
                    contents_len: 0,
                    available: ptr::null(),
                    available_len: 0,
                    remember: false,
                },
            );
            return;
        };
        let mut handled = false;
        b.gate.call(|cb| {
            if let Some(host_fn) = cb.clipboard_read {
                let req = GuiClipboardReadReq {
                    location: r.location,
                    mimes: r.mimes,
                    mimes_len: r.mimes_len,
                    list: if r.list { 1 } else { 0 },
                    name: r.name,
                    granted: if r.granted { 1 } else { 0 },
                    can_remember: if r.can_remember { 1 } else { 0 },
                };
                let mut reply = GuiClipboardReadReply {
                    result: 1,
                    contents: ptr::null(),
                    contents_len: 0,
                    available: ptr::null(),
                    available_len: 0,
                    remember: 0,
                };
                if host_fn(cb.userdata as *mut c_void, &req, &mut reply) != 0 {
                    // Consume reply buffers before leaving the callback barrier.
                    (r.reply)(
                        read,
                        &RawClipboardReadReply {
                            size: std::mem::size_of::<RawClipboardReadReply>(),
                            result: reply.result,
                            contents: reply.contents as *const RawClipboardContent,
                            contents_len: reply.contents_len,
                            available: reply.available,
                            available_len: reply.available_len,
                            remember: reply.remember != 0,
                        },
                    );
                    handled = true;
                }
            }
        });
        if handled {
            return;
        }
        if b.clipboard_read_allowed
            .load(std::sync::atomic::Ordering::Relaxed)
        {
            let text = b.clipboard_text.lock().unwrap_or_else(|e| e.into_inner());
            let mime = b"text/plain";
            let content = RawClipboardContent {
                mime: RawString {
                    ptr: mime.as_ptr(),
                    len: mime.len(),
                },
                data: RawString {
                    ptr: text.as_ptr(),
                    len: text.len(),
                },
            };
            (r.reply)(
                read,
                &RawClipboardReadReply {
                    size: std::mem::size_of::<RawClipboardReadReply>(),
                    result: 0,
                    contents: &content,
                    contents_len: 1,
                    available: ptr::null(),
                    available_len: 0,
                    remember: false,
                },
            );
            return;
        }
        (r.reply)(
            read,
            &RawClipboardReadReply {
                size: std::mem::size_of::<RawClipboardReadReply>(),
                result: 1,
                contents: ptr::null(),
                contents_len: 0,
                available: ptr::null(),
                available_len: 0,
                remember: false,
            },
        );
    }));
}

#[allow(dead_code)]
fn _c_char_marker(_: *const c_char) {}

unsafe fn copy_raw_string(value: RawString) -> Vec<u8> {
    if value.ptr.is_null() || value.len == 0 {
        Vec::new()
    } else {
        std::slice::from_raw_parts(value.ptr, value.len).to_vec()
    }
}

pub unsafe extern "C" fn on_enquiry(_term: *mut c_void, userdata: *mut c_void) -> RawString {
    catch_unwind(AssertUnwindSafe(|| unsafe {
        if let Some(b) = bridge(userdata) {
            let slot = b.enquiry.lock().unwrap_or_else(|e| e.into_inner());
            if !slot.current.is_empty() {
                return RawString {
                    ptr: slot.current.as_ptr(),
                    len: slot.current.len(),
                };
            }
        }
        RawString {
            ptr: ptr::null(),
            len: 0,
        }
    }))
    .unwrap_or(RawString {
        ptr: ptr::null(),
        len: 0,
    })
}

pub unsafe extern "C" fn on_program_status(
    _term: *mut c_void,
    userdata: *mut c_void,
    report: *const RawProgramStatus,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let (Some(b), Some(rep)) = (bridge(userdata), report.as_ref()) {
            let state = rep.state;
            let kind = rep.kind;
            let progress = if rep.progress < 0 {
                -1
            } else {
                rep.progress as i32
            };
            let title = copy_raw_string(rep.title);
            let message = copy_raw_string(rep.message);
            let active = state != 0 && state != 5;
            {
                let mut status = b.program_status.lock().unwrap_or_else(|e| e.into_inner());
                status.state = state;
                status.kind = kind;
                status.progress = progress;
                status.active = active;
                status.title = title.clone();
                status.message = message.clone();
                status.app = copy_raw_string(rep.app);
                status.id = copy_raw_string(rep.id);
            }
            b.events.push(EventRecord {
                kind: 11,
                flags: kind as u32 & EVENT_PROGRAM_STATUS_KIND_MASK,
                a: state as i64,
                b: progress as i64,
                title,
                body: message,
            });
        }
    }));
}

pub unsafe extern "C" fn on_desktop_notification(
    _term: *mut c_void,
    userdata: *mut c_void,
    notification: *const RawDesktopNotification,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let (Some(b), Some(n)) = (bridge(userdata), notification.as_ref()) {
            b.events.push(EventRecord {
                kind: 10,
                flags: 0,
                a: 0,
                b: 0,
                title: copy_raw_string(n.title),
                body: copy_raw_string(n.body),
            });
        }
    }));
}

pub unsafe extern "C" fn on_progress(
    _term: *mut c_void,
    userdata: *mut c_void,
    report: *const GhosttyTerminalProgressReport,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let (Some(b), Some(rep)) = (bridge(userdata), report.as_ref()) {
            b.events.push(EventRecord {
                kind: 9,
                flags: 0,
                a: rep.state as i64,
                b: rep.progress as i64,
                title: Vec::new(),
                body: Vec::new(),
            });
        }
    }));
}

pub unsafe extern "C" fn on_reset(_term: *mut c_void, userdata: *mut c_void) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let Some(b) = bridge(userdata) {
            use std::sync::atomic::Ordering;
            b.semantic_prompt_active.store(false, Ordering::Relaxed);
            b.pending_prompt_row_mark.store(false, Ordering::Relaxed);
            b.at_prompt.store(false, Ordering::Relaxed);
            b.command_running.store(false, Ordering::Relaxed);
            b.prompt_row_ids
                .lock()
                .unwrap_or_else(|e| e.into_inner())
                .clear();
            b.events.push(EventRecord::simple(EVENT_RESET, 0, 0));
        }
    }));
}

pub unsafe extern "C" fn on_resize_window(
    _term: *mut c_void,
    userdata: *mut c_void,
    request: *const RawResizeWindow,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let (Some(b), Some(req)) = (bridge(userdata), request.as_ref()) {
            let grid = req.value.grid;
            b.events.push(EventRecord {
                kind: 12,
                flags: req.tag as u32,
                a: grid.columns as i64,
                b: grid.rows as i64,
                title: Vec::new(),
                body: Vec::new(),
            });
        }
    }));
}

pub unsafe extern "C" fn on_color_scheme(
    _term: *mut c_void,
    userdata: *mut c_void,
    out: *mut GhosttyColorScheme,
) -> bool {
    catch_unwind(AssertUnwindSafe(|| unsafe {
        if out.is_null() {
            return false;
        }
        let scheme = bridge(userdata)
            .map(|b| b.color_scheme.load(std::sync::atomic::Ordering::Relaxed))
            .unwrap_or(1);
        *out = scheme;
        true
    }))
    .unwrap_or(false)
}

pub unsafe extern "C" fn on_device_attributes(
    _term: *mut c_void,
    _userdata: *mut c_void,
    out: *mut GhosttyDeviceAttributes,
) -> bool {
    catch_unwind(AssertUnwindSafe(|| unsafe {
        if out.is_null() {
            return false;
        }
        let attrs = &mut *out;
        attrs.primary.conformance_level = super::bindings::GHOSTTY_DA_CONFORMANCE_VT220 as u16;
        attrs.primary.features[0] = super::bindings::GHOSTTY_DA_FEATURE_ANSI_COLOR as u16;
        attrs.primary.features[1] = super::bindings::GHOSTTY_DA_FEATURE_CLIPBOARD as u16;
        attrs.primary.num_features = 2;
        attrs.secondary.device_type = super::bindings::GHOSTTY_DA_DEVICE_TYPE_VT220 as u16;
        attrs.secondary.firmware_version = 10;
        attrs.secondary.rom_cartridge = 0;
        attrs.tertiary.unit_id = 0;
        true
    }))
    .unwrap_or(false)
}

pub unsafe extern "C" fn on_xtversion(_term: *mut c_void, userdata: *mut c_void) -> RawString {
    catch_unwind(AssertUnwindSafe(|| unsafe {
        if let Some(b) = bridge(userdata) {
            let slot = b.xtversion.lock().unwrap_or_else(|e| e.into_inner());
            if !slot.current.is_empty() {
                return RawString {
                    ptr: slot.current.as_ptr(),
                    len: slot.current.len(),
                };
            }
        }
        RawString {
            ptr: ptr::null(),
            len: 0,
        }
    }))
    .unwrap_or(RawString {
        ptr: ptr::null(),
        len: 0,
    })
}

pub unsafe extern "C" fn on_render_hold(
    _term: *mut c_void,
    userdata: *mut c_void,
    held: bool,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        if let Some(b) = bridge(userdata) {
            b.events.push(EventRecord {
                kind: EVENT_RENDER_HOLD,
                flags: if held { 1 } else { 0 },
                a: 0,
                b: 0,
                title: Vec::new(),
                body: Vec::new(),
            });
        }
    }));
}
