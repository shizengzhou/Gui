use super::bridge::{self, CallbackBridge, EventHub};
use super::frame::{
    fnv1a64, pack_rgb, EventRecord, FrameSnapshot, GuiFrameCell, GuiFrameRow, GuiImagePlacement,
    GuiScrollbar, GuiTheme,
};
use super::raw as r;
use crate::color::{self, Rgb};
use crate::pending_output::{PendingOutput, DEFAULT_CAP};
use crate::pty::{self, PtyLaunch, PtyProcess};
use crate::shell_plan::{self, ShellIntegrationFeatures};
use std::cell::Cell;
use std::ffi::{c_int, c_void};
use std::path::{Path, PathBuf};
use std::ptr;
use std::sync::atomic::{AtomicBool, AtomicU32, AtomicU64, Ordering};
use std::sync::{Arc, Condvar, Mutex};
use std::time::Duration;

const CELL_BOLD: u32 = 1 << 0;
const CELL_ITALIC: u32 = 1 << 1;
const CELL_FAINT: u32 = 1 << 2;
const CELL_BLINK: u32 = 1 << 3;
const CELL_INVISIBLE: u32 = 1 << 4;
const CELL_STRIKETHROUGH: u32 = 1 << 5;
const CELL_OVERLINE: u32 = 1 << 6;
const CELL_UNDERLINE_MASK: u32 = 7 << 8;
const CELL_HAS_BG: u32 = 1 << 11;
const CELL_HAS_FG: u32 = 1 << 12;
const CELL_HAS_UNDERLINE_COLOR: u32 = 1 << 13;
const CELL_SELECTED: u32 = 1 << 14;
const CELL_HAS_LINK: u32 = 1 << 17;
const CELL_INVERSE_RESOLVED: u32 = 1 << 18;

const CURSOR_VISIBLE: u32 = 1 << 0;
const CURSOR_IN_VIEWPORT: u32 = 1 << 1;
const CURSOR_WIDE_TAIL: u32 = 1 << 2;
const CURSOR_BLINKING: u32 = 1 << 3;
const CURSOR_HAS_COLOR: u32 = 1 << 4;
const CURSOR_PASSWORD_INPUT: u32 = 1 << 5;

thread_local! {
    static IN_HOST_CALLBACK: Cell<bool> = const { Cell::new(false) };
}

#[derive(Clone, Copy, Default)]
pub struct SessionCallbacks {
    pub userdata: usize,
    pub on_wake: Option<unsafe extern "C" fn(*mut c_void, u64)>,
    pub write_output: Option<unsafe extern "C" fn(*mut c_void, *const u8, usize)>,
}

struct GateState {
    callbacks: SessionCallbacks,
    cleared: bool,
    in_flight: usize,
}

pub struct CallbackGate {
    state: Mutex<GateState>,
    cv: Condvar,
}

impl CallbackGate {
    fn new(callbacks: SessionCallbacks) -> Self {
        Self {
            state: Mutex::new(GateState {
                callbacks,
                cleared: false,
                in_flight: 0,
            }),
            cv: Condvar::new(),
        }
    }

    fn call<F>(&self, body: F)
    where
        F: FnOnce(SessionCallbacks),
    {
        {
            let mut state = self.state.lock().unwrap_or_else(|e| e.into_inner());
            if state.cleared {
                return;
            }
            state.in_flight += 1;
        }
        IN_HOST_CALLBACK.with(|flag| {
            let prev = flag.replace(true);
            let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
                let callbacks = {
                    let state = self.state.lock().unwrap_or_else(|e| e.into_inner());
                    if state.cleared {
                        None
                    } else {
                        Some(state.callbacks)
                    }
                };
                if let Some(cb) = callbacks {
                    body(cb);
                }
            }));
            flag.set(prev);
        });
        let mut state = self.state.lock().unwrap_or_else(|e| e.into_inner());
        state.in_flight = state.in_flight.saturating_sub(1);
        if state.in_flight == 0 {
            self.cv.notify_all();
        }
    }

    pub fn wake(&self, revision: u64) {
        let has_wake = {
            let state = self.state.lock().unwrap_or_else(|e| e.into_inner());
            !state.cleared && state.callbacks.on_wake.is_some()
        };
        if has_wake {
            self.call(|cb| unsafe {
                if let Some(f) = cb.on_wake {
                    f(cb.userdata as *mut c_void, revision);
                }
            });
        }
    }

    pub fn write(&self, data: &[u8]) -> bool {
        let has_writer = {
            let state = self.state.lock().unwrap_or_else(|e| e.into_inner());
            !state.cleared && state.callbacks.write_output.is_some()
        };
        if !has_writer {
            return false;
        }
        self.call(|cb| unsafe {
            if let Some(f) = cb.write_output {
                f(cb.userdata as *mut c_void, data.as_ptr(), data.len());
            }
        });
        true
    }

    pub fn clear(&self) {
        let mut state = self.state.lock().unwrap_or_else(|e| e.into_inner());
        state.cleared = true;
        let already_inside = IN_HOST_CALLBACK.with(|flag| flag.get());
        if !already_inside {
            while state.in_flight > 0 {
                state = self.cv.wait(state).unwrap_or_else(|e| e.into_inner());
            }
        }
        state.callbacks = SessionCallbacks::default();
        self.cv.notify_all();
    }
}

#[derive(Clone, Debug)]
pub struct SessionOptions {
    pub cols: u16,
    pub rows: u16,
    pub cell_w_px: u32,
    pub cell_h_px: u32,
    pub minimum_contrast: f32,
    pub scrollback_max_bytes: usize,
    pub scrollback_max_lines: usize,
    pub kitty_image_limit: usize,
}

impl Default for SessionOptions {
    fn default() -> Self {
        Self {
            cols: 80,
            rows: 24,
            cell_w_px: 8,
            cell_h_px: 16,
            minimum_contrast: 1.0,
            scrollback_max_bytes: 0,
            scrollback_max_lines: 0,
            kitty_image_limit: 0,
        }
    }
}

struct VtHandles {
    term: usize,
    search: usize,
    key_encoder: usize,
    mouse_encoder: usize,
    mouse_event: usize,
}

struct RenderHandles {
    render_state: usize,
    row_iter: usize,
    cells: usize,
    image_iter: usize,
}

pub struct SessionCore {
    bridge: Arc<CallbackBridge>,
    pub events: Arc<EventHub>,
    pub gate: CallbackGate,
    vt: Mutex<VtHandles>,
    render: Mutex<RenderHandles>,
    pty: Mutex<Option<Arc<dyn PtyProcess>>>,
    pending: Mutex<PendingOutput>,
    pump_lock: Mutex<()>,
    local_output: Mutex<Vec<u8>>,
    exit_code: Mutex<Option<i32>>,
    exit_emitted: AtomicBool,
    running: AtomicBool,
    pid: AtomicU32,
    revision: AtomicU64,
    minimum_contrast: AtomicU32,
    search_active: AtomicBool,
    started_at: std::time::Instant,
    osc_color_format: Mutex<String>,
    owner: Arc<OwnerShared>,
}

struct OwnerState {
    attached: bool,
    generation: u64,
}

pub struct OwnerShared {
    state: Mutex<OwnerState>,
    cv: Condvar,
}

pub const DEFAULT_ORPHAN_GRACE: Duration = Duration::from_secs(10);

pub fn snapshot_to_vt(snapshot: &[u8]) -> Result<Vec<u8>, String> {
    if snapshot.is_empty() {
        return Err("snapshot is empty".to_owned());
    }
    struct Guards {
        formatter: usize,
        term: usize,
        decoder: usize,
    }
    impl Drop for Guards {
        fn drop(&mut self) {
            unsafe {
                if self.formatter != 0 {
                    r::ghostty_formatter_free(self.formatter as r::GhosttyFormatter);
                }
                if self.term != 0 {
                    r::ghostty_terminal_free(self.term as r::GhosttyTerminal);
                }
                if self.decoder != 0 {
                    r::ghostty_snapshot_decoder_free(self.decoder as r::GhosttySnapshotDecoder);
                }
            }
        }
    }

    unsafe {
        let mut decoder: r::GhosttySnapshotDecoder = ptr::null_mut();
        if r::ghostty_snapshot_decoder_new_buf(
            ptr::null(),
            &mut decoder,
            snapshot.as_ptr(),
            snapshot.len(),
        ) != r::SUCCESS
            || decoder.is_null()
        {
            return Err("snapshot decoder creation failed".into());
        }
        let mut term: r::GhosttyTerminal = ptr::null_mut();
        if r::ghostty_snapshot_decoder_decode(decoder, &mut term) != r::SUCCESS || term.is_null() {
            r::ghostty_snapshot_decoder_free(decoder);
            return Err("snapshot decode failed".into());
        }
        let mut formatter: r::GhosttyFormatter = ptr::null_mut();
        if r::ghostty_formatter_terminal_new(ptr::null(), &mut formatter, term) != r::SUCCESS
            || formatter.is_null()
        {
            r::ghostty_terminal_free(term);
            r::ghostty_snapshot_decoder_free(decoder);
            return Err("snapshot formatter creation failed".into());
        }
        let mut guards = Guards {
            formatter: formatter as usize,
            term: term as usize,
            decoder: decoder as usize,
        };
        let _ = &mut guards;

        let emit: c_int = r::FORMAT_VT;
        let extras: u32 = r::FMT_EXTRAS_RESTORE;
        let unwrap: u8 = 1;
        r::ghostty_formatter_set(
            formatter,
            r::FMT_OPT_EMIT,
            &emit as *const c_int as *const c_void,
        );
        r::ghostty_formatter_set(
            formatter,
            r::FMT_OPT_EXTRAS,
            &extras as *const u32 as *const c_void,
        );
        r::ghostty_formatter_set(
            formatter,
            r::FMT_OPT_UNWRAP,
            &unwrap as *const u8 as *const c_void,
        );

        let mut needed = 0usize;
        let first = r::ghostty_formatter_format_buf(formatter, ptr::null_mut(), 0, &mut needed);
        if (first != r::SUCCESS && first != r::OUT_OF_SPACE) || needed == 0 {
            return Err(format!("snapshot format failed result={first}"));
        }
        let mut out = vec![0u8; needed];
        let mut written = 0usize;
        let second =
            r::ghostty_formatter_format_buf(formatter, out.as_mut_ptr(), out.len(), &mut written);
        if second != r::SUCCESS {
            return Err(format!("snapshot format write failed result={second}"));
        }
        out.truncate(written);
        Ok(out)
    }
}

fn lock_mutex<'a, T>(mutex: &'a Mutex<T>) -> std::sync::MutexGuard<'a, T> {
    mutex.lock().unwrap_or_else(|e| e.into_inner())
}

unsafe fn set_mouse_size(vt: &VtHandles, cols: u16, rows: u16) {
    if vt.mouse_encoder == 0 {
        return;
    }
    let size = r::GhosttyMouseEncoderSize {
        size: std::mem::size_of::<r::GhosttyMouseEncoderSize>() as u64,
        screen_width: cols as u32,
        screen_height: rows as u32,
        cell_width: 1,
        cell_height: 1,
        padding_top: 0,
        padding_bottom: 0,
        padding_right: 0,
        padding_left: 0,
    };
    r::ghostty_mouse_encoder_set(
        vt.mouse_encoder as r::GhosttyMouseEncoder,
        r::MOUSE_ENCODER_OPT_SIZE,
        &size as *const r::GhosttyMouseEncoderSize as *const c_void,
    );
}

unsafe fn run_search_budget(search: r::GhosttySearch, budget_ms: i64) -> bool {
    if search.is_null() {
        return true;
    }
    let start = std::time::Instant::now();
    for _ in 0..10000 {
        let mut status: c_int = 0;
        if r::ghostty_search_tick(search, &mut status) != r::SUCCESS {
            return true;
        }
        if status == r::SEARCH_STATUS_COMPLETE {
            return true;
        }
        if status == r::SEARCH_STATUS_FEED_REQUIRED {
            r::ghostty_search_feed(search);
        } else if status == r::SEARCH_STATUS_RUNNING {
            std::thread::sleep(Duration::from_micros(100));
        }
        if start.elapsed().as_millis() as i64 >= budget_ms {
            return false;
        }
    }
    true
}

impl SessionCore {
    pub fn create(
        config: Option<&crate::config_syntax::RawConfig>,
        snapshot: Option<&[u8]>,
        mut options: SessionOptions,
        callbacks: SessionCallbacks,
    ) -> Result<Arc<Self>, String> {
        let mut initial_enquiry = Vec::new();
        let mut initial_color_format = crate::color_report::SIXTEEN_BIT.to_owned();
        if let Some(cfg) = config {
            if let Some(enq) = cfg.get("enquiry-response") {
                initial_enquiry = enq.as_bytes().to_vec();
            }
            if let Some(fmt) = cfg.get("osc-color-report-format") {
                initial_color_format = crate::color_report::normalize(fmt);
            }
            if let Some(mc) = cfg
                .get("minimum-contrast")
                .and_then(|v| v.parse::<f32>().ok())
            {
                options.minimum_contrast = mc;
            }
            for key in ["scrollback-max-bytes", "scrollback-limit"] {
                if let Some(bytes) = cfg.get(key).and_then(|v| v.parse::<usize>().ok()) {
                    if bytes > 0 {
                        options.scrollback_max_bytes = bytes;
                    }
                }
            }
        }
        if options.cols == 0 {
            options.cols = 80;
        }
        if options.rows == 0 {
            options.rows = 24;
        }
        if options.cell_w_px == 0 {
            options.cell_w_px = 8;
        }
        if options.cell_h_px == 0 {
            options.cell_h_px = 16;
        }

        unsafe {
            let mut term: r::GhosttyTerminal = ptr::null_mut();
            if r::ghostty_terminal_new(ptr::null(), &mut term, options.cols, options.rows)
                != r::SUCCESS
                || term.is_null()
            {
                return Err("ghostty_terminal_new failed".into());
            }
            let bridge = Arc::new(CallbackBridge::new(
                Arc::new(EventHub::new()),
                options.cols,
                options.rows,
                options.cell_w_px,
                options.cell_h_px,
            ));
            let events = Arc::clone(&bridge.events);
            let bridge_ptr = Arc::as_ptr(&bridge) as *mut c_void;

            let mut render_state: r::GhosttyRenderState = ptr::null_mut();
            let mut row_iter: r::GhosttyRenderStateRowIterator = ptr::null_mut();
            let mut cells: r::GhosttyRenderStateRowCells = ptr::null_mut();
            let mut image_iter: r::GhosttyRenderStateImageIterator = ptr::null_mut();
            let mut search: r::GhosttySearch = ptr::null_mut();
            let mut key_encoder: r::GhosttyKeyEncoder = ptr::null_mut();
            let mut mouse_encoder: r::GhosttyMouseEncoder = ptr::null_mut();
            let mut mouse_event: r::GhosttyMouseEvent = ptr::null_mut();

            let ok = r::ghostty_render_state_new(ptr::null(), &mut render_state) == r::SUCCESS
                && !render_state.is_null()
                && r::ghostty_render_state_row_iterator_new(ptr::null(), &mut row_iter)
                    == r::SUCCESS
                && r::ghostty_render_state_row_cells_new(ptr::null(), &mut cells) == r::SUCCESS
                && r::ghostty_render_state_image_iterator_new(ptr::null(), &mut image_iter)
                    == r::SUCCESS
                && r::ghostty_search_new(ptr::null(), &mut search, term) == r::SUCCESS
                && r::ghostty_key_encoder_new(ptr::null(), &mut key_encoder) == r::SUCCESS
                && r::ghostty_mouse_encoder_new(ptr::null(), &mut mouse_encoder) == r::SUCCESS
                && r::ghostty_mouse_event_new(ptr::null(), &mut mouse_event) == r::SUCCESS;

            if !ok {
                if !cells.is_null() {
                    r::ghostty_render_state_row_cells_free(cells);
                }
                if !row_iter.is_null() {
                    r::ghostty_render_state_row_iterator_free(row_iter);
                }
                if !image_iter.is_null() {
                    r::ghostty_render_state_image_iterator_free(image_iter);
                }
                if !render_state.is_null() {
                    r::ghostty_render_state_free(render_state);
                }
                if !mouse_event.is_null() {
                    r::ghostty_mouse_event_free(mouse_event);
                }
                if !mouse_encoder.is_null() {
                    r::ghostty_mouse_encoder_free(mouse_encoder);
                }
                if !key_encoder.is_null() {
                    r::ghostty_key_encoder_free(key_encoder);
                }
                if !search.is_null() {
                    r::ghostty_search_free(search);
                }
                r::ghostty_terminal_free(term);
                return Err("terminal sub-resource creation failed".into());
            }

            let set_fn = |opt: c_int, fp: *const c_void| {
                r::set_callback(term, opt, fp);
            };
            r::ghostty_terminal_set(term, r::OPT_USERDATA, bridge_ptr as *const c_void);
            set_fn(r::OPT_WRITE_PTY, bridge::on_write_pty as *const c_void);
            set_fn(r::OPT_TITLE_CHANGED, bridge::on_title as *const c_void);
            set_fn(r::OPT_PWD_CHANGED, bridge::on_pwd as *const c_void);
            set_fn(r::OPT_BELL, bridge::on_bell as *const c_void);
            set_fn(r::OPT_SIZE, bridge::on_size as *const c_void);
            set_fn(
                r::OPT_SEMANTIC_PROMPT,
                bridge::on_semantic_prompt as *const c_void,
            );
            set_fn(
                r::OPT_CLIPBOARD_WRITE,
                bridge::on_clipboard_write as *const c_void,
            );
            set_fn(
                r::OPT_CLIPBOARD_READ,
                bridge::on_clipboard_read as *const c_void,
            );
            set_fn(r::OPT_ENQUIRY, bridge::on_enquiry as *const c_void);
            set_fn(
                r::OPT_DESKTOP_NOTIFICATION,
                bridge::on_desktop_notification as *const c_void,
            );
            set_fn(
                r::OPT_PROGRAM_STATUS,
                bridge::on_program_status as *const c_void,
            );
            set_fn(
                r::OPT_RESIZE_WINDOW,
                bridge::on_resize_window as *const c_void,
            );

            if options.scrollback_max_bytes > 0 {
                let value: usize = options.scrollback_max_bytes;
                r::ghostty_terminal_set(
                    term,
                    r::OPT_SCROLLBACK_MAX_BYTES,
                    &value as *const usize as *const c_void,
                );
            }
            if options.scrollback_max_lines > 0 {
                let value: usize = options.scrollback_max_lines;
                r::ghostty_terminal_set(
                    term,
                    r::OPT_SCROLLBACK_MAX_LINES,
                    &value as *const usize as *const c_void,
                );
            }
            let kitty_limit: u64 = if options.kitty_image_limit > 0 {
                options.kitty_image_limit as u64
            } else {
                320_000_000u64
            };
            r::ghostty_terminal_set(
                term,
                r::OPT_KITTY_IMAGE_STORAGE_LIMIT,
                &kitty_limit as *const u64 as *const c_void,
            );
            r::ghostty_terminal_resize(
                term,
                options.cols,
                options.rows,
                options.cell_w_px,
                options.cell_h_px,
            );

            let vt_handles = VtHandles {
                term: term as usize,
                search: search as usize,
                key_encoder: key_encoder as usize,
                mouse_encoder: mouse_encoder as usize,
                mouse_event: mouse_event as usize,
            };
            set_mouse_size(&vt_handles, options.cols, options.rows);

            bridge.set_enquiry(initial_enquiry);
            let session = Arc::new(SessionCore {
                bridge,
                events,
                gate: CallbackGate::new(callbacks),
                vt: Mutex::new(vt_handles),
                render: Mutex::new(RenderHandles {
                    render_state: render_state as usize,
                    row_iter: row_iter as usize,
                    cells: cells as usize,
                    image_iter: image_iter as usize,
                }),
                pty: Mutex::new(None),
                pending: Mutex::new(PendingOutput::new(DEFAULT_CAP)),
                pump_lock: Mutex::new(()),
                local_output: Mutex::new(Vec::new()),
                exit_code: Mutex::new(None),
                exit_emitted: AtomicBool::new(false),
                running: AtomicBool::new(false),
                pid: AtomicU32::new(0),
                revision: AtomicU64::new(1),
                minimum_contrast: AtomicU32::new(options.minimum_contrast.to_bits()),
                search_active: AtomicBool::new(false),
                started_at: std::time::Instant::now(),
                osc_color_format: Mutex::new(initial_color_format),
                owner: Arc::new(OwnerShared {
                    state: Mutex::new(OwnerState {
                        attached: true,
                        generation: 0,
                    }),
                    cv: Condvar::new(),
                }),
            });

            if let Some(snap) = snapshot.filter(|s| !s.is_empty()) {
                let vt_text = snapshot_to_vt(snap)?;
                session.apply_restored(&vt_text, &options)?;
            }
            Ok(session)
        }
    }

    fn apply_restored(&self, vt_text: &[u8], options: &SessionOptions) -> Result<(), String> {
        const RESET: &[u8] = b"\x1b[?1049l\x1b[?1000l\x1b[?1002l\x1b[?1003l\x1b[?1006l\x1b[?2004l\x1b[?25h\x1b[?7h\x1b[0m";
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            r::ghostty_terminal_vt_write(term, RESET.as_ptr(), RESET.len());
            r::ghostty_terminal_resize(
                term,
                options.cols,
                options.rows,
                options.cell_w_px,
                options.cell_h_px,
            );
            self.bridge.set_geometry(
                options.cols,
                options.rows,
                options.cell_w_px,
                options.cell_h_px,
            );
            set_mouse_size(&vt, options.cols, options.rows);
            let restored_text =
                crate::restore_text::without_dividers(&String::from_utf8_lossy(vt_text));
            let clean_bytes = restored_text.as_bytes();
            let mut end = clean_bytes.len();
            while end > 0 && (clean_bytes[end - 1] == b'\r' || clean_bytes[end - 1] == b'\n') {
                end -= 1;
            }
            if end > 0 {
                r::ghostty_terminal_vt_write(term, clean_bytes.as_ptr(), end);
            }
            let scroll = r::GhosttyTerminalScrollViewport {
                tag: r::SCROLL_BOTTOM,
                value: r::GhosttyTerminalScrollViewportValue { row: 0 },
            };
            r::ghostty_terminal_scroll_viewport(term, scroll);
            drop(vt);
        }
        self.flush_replies();
        self.bump_revision(true);
        Ok(())
    }

    pub fn retain_arc(self: &Arc<Self>) -> Arc<Self> {
        Arc::clone(self)
    }

    pub fn clear_callbacks(&self) {
        self.gate.clear();
    }

    pub fn is_running(&self) -> bool {
        self.running.load(Ordering::Relaxed)
    }

    pub fn exit_code(&self) -> Option<i32> {
        *lock_mutex(&self.exit_code)
    }

    pub fn pid(&self) -> u32 {
        self.pid.load(Ordering::Relaxed)
    }

    pub fn revision(&self) -> u64 {
        self.revision.load(Ordering::Relaxed)
    }

    fn bump_revision(&self, emit_dirty: bool) -> u64 {
        let rev = self.revision.fetch_add(1, Ordering::Relaxed) + 1;
        if emit_dirty {
            self.events.push(EventRecord::simple(
                bridge::EVENT_OUTPUT_DIRTY,
                rev as i64,
                0,
            ));
        } else {
            self.events.bump_generation();
        }
        rev
    }

    fn flush_replies(&self) {
        let replies = self.bridge.take_replies();
        if replies.is_empty() {
            return;
        }
        let format = lock_mutex(&self.osc_color_format).clone();
        let filtered = crate::color_report::apply(&replies, &format);
        if let Some(bytes) = filtered {
            self.send_outbound(&bytes);
        }
    }

    fn send_outbound(&self, data: &[u8]) {
        if data.is_empty() {
            return;
        }
        let pty = lock_mutex(&self.pty).clone();
        if let Some(pty) = pty {
            let _ = pty.write(data);
            return;
        }
        if self.gate.write(data) {
            return;
        }
        lock_mutex(&self.local_output).extend_from_slice(data);
    }

    pub fn drain_output_bytes(&self) -> Vec<u8> {
        let mut guard = lock_mutex(&self.local_output);
        if guard.is_empty() {
            Vec::new()
        } else {
            std::mem::take(&mut *guard)
        }
    }

    pub fn feed_pty_output(&self, data: &[u8]) -> Result<usize, String> {
        if !data.is_empty() {
            if self.exit_code().is_none() {
                self.running.store(true, Ordering::Relaxed);
            }
            lock_mutex(&self.pending).append(data);
        }
        self.pump_pending()
    }

    pub fn pump_pending(&self) -> Result<usize, String> {
        let mut processed = 0usize;
        {
            let _pump_guard = lock_mutex(&self.pump_lock);
            loop {
                let batch = {
                    let mut pending = lock_mutex(&self.pending);
                    pending.take()
                };
                let Some(bytes) = batch else { break };
                if bytes.is_empty() {
                    continue;
                }
                unsafe {
                    let vt = lock_mutex(&self.vt);
                    for chunk in bytes.chunks(64 * 1024) {
                        r::ghostty_terminal_vt_write(
                            vt.term as r::GhosttyTerminal,
                            chunk.as_ptr(),
                            chunk.len(),
                        );
                    }
                    if self.search_active.load(Ordering::Relaxed) {
                        run_search_budget(vt.search as r::GhosttySearch, 2);
                    }
                }
                processed += bytes.len();
            }
        }
        self.flush_replies();
        if processed > 0 {
            let rev = self.bump_revision(true);
            self.gate.wake(rev);
        }
        Ok(processed)
    }

    pub fn feed_vt(&self, data: &[u8]) -> Result<(), String> {
        if data.is_empty() {
            return Ok(());
        }
        {
            let _pump_guard = lock_mutex(&self.pump_lock);
            unsafe {
                let vt = lock_mutex(&self.vt);
                for chunk in data.chunks(64 * 1024) {
                    r::ghostty_terminal_vt_write(
                        vt.term as r::GhosttyTerminal,
                        chunk.as_ptr(),
                        chunk.len(),
                    );
                }
                if self.search_active.load(Ordering::Relaxed) {
                    run_search_budget(vt.search as r::GhosttySearch, 4);
                }
            }
        }
        self.flush_replies();
        let rev = self.bump_revision(true);
        self.gate.wake(rev);
        Ok(())
    }

    pub fn start_pty(
        self: &Arc<Self>,
        command: &str,
        cwd: Option<PathBuf>,
        term: Option<&str>,
        cols: u16,
        rows: u16,
        cell_w_px: u32,
        cell_h_px: u32,
        integration_mode: i32,
        integration_features: &str,
    ) -> Result<(), String> {
        let mut tokens = shell_plan::split_command(command);
        if tokens.is_empty() {
            let shell = std::env::var("SHELL")
                .ok()
                .filter(|s| !s.is_empty())
                .unwrap_or_else(|| {
                    if cfg!(windows) {
                        "cmd.exe".to_owned()
                    } else {
                        "/bin/zsh".to_owned()
                    }
                });
            tokens.push(shell);
        }
        let raw_program = tokens.remove(0);
        let program = resolve_executable(&raw_program);
        let mode_str = match integration_mode {
            GUI_SHELL_INTEGRATION_NONE_CONST => "none",
            _ => "detect",
        };
        let features = ShellIntegrationFeatures::parse_opt(
            Some(integration_features).filter(|s| !s.is_empty()),
        );
        let env_pairs: Vec<(String, String)> = Vec::new();
        let plan = shell_plan::prepare_launch(
            &program,
            &tokens,
            mode_str,
            &features,
            &env_pairs,
            &shell_plan::default_cache_dir(),
        )
        .map_err(|e| format!("shell integration launch plan failed: {e}"))?;

        let cols = if cols == 0 { 80 } else { cols };
        let rows = if rows == 0 { 24 } else { rows };
        let cell_h_px = if cell_h_px == 0 { 16 } else { cell_h_px };
        let cell_w_px = if cell_w_px == 0 { 8 } else { cell_w_px };
        self.resize(cols, rows, cell_w_px, cell_h_px)?;

        let launch = PtyLaunch {
            program: plan.executable,
            args: plan.arguments,
            argv0: Some(plan.argv0),
            cwd,
            env: plan.environment,
            term: term.unwrap_or("xterm-256color").to_owned(),
            cols,
            rows,
            cell_width_px: cell_w_px,
            cell_height_px: cell_h_px,
        };

        let weak = Arc::downgrade(self);
        let on_output = Arc::new(move |bytes: &[u8]| {
            if let Some(session) = weak.upgrade() {
                let _ = session.feed_pty_output(bytes);
            }
        });
        let weak_exit = Arc::downgrade(self);
        let on_exit = Arc::new(move |code: i32| {
            if let Some(session) = weak_exit.upgrade() {
                session.handle_exit(code);
            }
        });

        let handle = pty::spawn_pty(launch, on_output, on_exit)
            .map_err(|e| format!("spawn_pty failed: {e}"))?;
        self.pid.store(handle.pid(), Ordering::Relaxed);
        *lock_mutex(&self.exit_code) = None;
        self.exit_emitted.store(false, Ordering::SeqCst);
        *lock_mutex(&self.pty) = Some(handle.clone());
        if let Some(code) = handle.exit_code() {
            self.handle_exit(code);
        } else {
            self.running.store(true, Ordering::Relaxed);
        }
        let rev = self.bump_revision(true);
        self.gate.wake(rev);
        Ok(())
    }

    pub fn write_input(&self, data: &[u8]) -> Result<(), String> {
        self.send_outbound(data);
        Ok(())
    }

    pub fn handle_exit(&self, code: i32) {
        {
            let mut guard = lock_mutex(&self.exit_code);
            if guard.is_none() {
                *guard = Some(code);
            }
        }
        self.running.store(false, Ordering::Relaxed);
        let _ = self.pump_pending();
        if !self.exit_emitted.swap(true, Ordering::SeqCst) {
            let final_code = self.exit_code().unwrap_or(code);
            let runtime_ms = self.started_at.elapsed().as_millis() as i64;
            self.events.push(EventRecord {
                kind: bridge::EVENT_EXITED,
                flags: 0,
                a: final_code as i64,
                b: runtime_ms,
                title: Vec::new(),
                body: Vec::new(),
            });
        }
        let rev = self.bump_revision(false);
        self.gate.wake(rev);
    }

    pub fn notify_host_exit(&self, code: i32) {
        self.handle_exit(code);
    }

    pub fn stop(&self) {
        self.running.store(false, Ordering::Relaxed);
        let pty = { lock_mutex(&self.pty).take() };
        if let Some(pty) = pty {
            pty.stop();
        }
        let _ = self.pump_pending();
        self.gate.wake(self.revision());
    }

    pub fn resize(
        &self,
        cols: u16,
        rows: u16,
        cell_w_px: u32,
        cell_h_px: u32,
    ) -> Result<(), String> {
        if cols == 0 || rows == 0 {
            return Err("terminal dimensions must be non-zero".into());
        }
        let cw = if cell_w_px == 0 { 8 } else { cell_w_px };
        let ch = if cell_h_px == 0 { 16 } else { cell_h_px };
        unsafe {
            let vt = lock_mutex(&self.vt);
            self.bridge.set_geometry(cols, rows, cw, ch);
            let status =
                r::ghostty_terminal_resize(vt.term as r::GhosttyTerminal, cols, rows, cw, ch);
            if status != r::SUCCESS {
                return Err(format!("ghostty_terminal_resize failed result={status}"));
            }
            set_mouse_size(&vt, cols, rows);
        }
        let pty = lock_mutex(&self.pty).clone();
        if let Some(pty) = pty {
            pty.resize(cols, rows, cw, ch)
                .map_err(|e| format!("pty resize failed: {e}"))?;
        }
        let rev = self.bump_revision(true);
        self.gate.wake(rev);
        Ok(())
    }

    pub fn mode(&self, mode: u16) -> bool {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut config = r::GhosttyTerminalModeConfig { mode, value: false };
            r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                r::TDATA_MODE,
                &mut config as *mut r::RawModeConfig as *mut c_void,
            ) == r::SUCCESS
                && config.value
        }
    }

    pub fn has_child_process(&self) -> bool {
        let pty = lock_mutex(&self.pty).clone();
        pty.map(|p| p.has_foreground_child()).unwrap_or(false)
    }

    pub fn command_running(&self) -> bool {
        if self
            .bridge
            .shell_integration_engaged
            .load(Ordering::Relaxed)
        {
            self.bridge.command_running.load(Ordering::Relaxed)
        } else {
            self.has_child_process()
        }
    }

    pub fn at_prompt(&self) -> bool {
        self.bridge.at_prompt.load(Ordering::Relaxed)
    }

    pub fn shell_integration_engaged(&self) -> bool {
        self.bridge
            .shell_integration_engaged
            .load(Ordering::Relaxed)
    }

    pub fn working_directory(&self) -> Option<String> {
        if let Some(pwd) = lock_mutex(&self.bridge.osc_pwd).clone() {
            if !pwd.is_empty() {
                return Some(pwd);
            }
        }
        let pty = lock_mutex(&self.pty).clone();
        pty.and_then(|p| p.current_working_directory())
            .map(|p| p.to_string_lossy().into_owned())
    }

    pub fn send_key(
        &self,
        key: i32,
        mods: u32,
        action: u32,
        utf8: &[u8],
        unshifted_codepoint: u32,
    ) -> Result<(), String> {
        let encoded = unsafe {
            let vt = lock_mutex(&self.vt);
            r::ghostty_key_encoder_set_from_terminal(
                vt.key_encoder as r::GhosttyKeyEncoder,
                vt.term as r::GhosttyTerminal,
            );
            let mut event: r::GhosttyKeyEvent = ptr::null_mut();
            if r::ghostty_key_event_new(ptr::null(), &mut event) != r::SUCCESS || event.is_null() {
                return Err("key event allocation failed".into());
            }
            let mut out = [0u8; 256];
            let mut written = 0usize;
            r::ghostty_key_event_set_action(event, action as c_int);
            r::ghostty_key_event_set_key(event, key);
            r::ghostty_key_event_set_mods(event, mods as u16);
            if unshifted_codepoint != 0 {
                r::ghostty_key_event_set_unshifted_codepoint(event, unshifted_codepoint);
            }
            if !utf8.is_empty() {
                let string = r::GhosttyString {
                    ptr: utf8.as_ptr(),
                    len: utf8.len() as u64,
                };
                r::ghostty_key_event_set_utf8(event, string);
                if unshifted_codepoint == 0 && utf8.len() == 1 && utf8[0].is_ascii() {
                    r::ghostty_key_event_set_unshifted_codepoint(event, utf8[0] as u32);
                }
            }
            let result = r::ghostty_key_encoder_encode(
                vt.key_encoder as r::GhosttyKeyEncoder,
                event,
                out.as_mut_ptr(),
                out.len(),
                &mut written,
            );
            r::ghostty_key_event_free(event);
            if result != r::SUCCESS || written == 0 {
                Vec::new()
            } else {
                out[..written].to_vec()
            }
        };
        self.send_outbound(&encoded);
        Ok(())
    }

    pub fn encode_mouse(
        &self,
        action: i32,
        button: i32,
        mods: u32,
        cell_x: f32,
        cell_y: f32,
    ) -> Option<Vec<u8>> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            r::ghostty_mouse_encoder_set_from_terminal(
                vt.mouse_encoder as r::GhosttyMouseEncoder,
                vt.term as r::GhosttyTerminal,
            );
            r::ghostty_mouse_event_set_action(vt.mouse_event as r::GhosttyMouseEvent, action);
            if button > 0 {
                r::ghostty_mouse_event_set_button(vt.mouse_event as r::GhosttyMouseEvent, button);
            } else {
                r::ghostty_mouse_event_clear_button(vt.mouse_event as r::GhosttyMouseEvent);
            }
            r::ghostty_mouse_event_set_mods(vt.mouse_event as r::GhosttyMouseEvent, mods as u16);
            r::ghostty_mouse_event_set_position(
                vt.mouse_event as r::GhosttyMouseEvent,
                r::GhosttyMousePosition {
                    x: cell_x,
                    y: cell_y,
                },
            );
            let mut buf = [0u8; 256];
            let mut written = 0usize;
            let result = r::ghostty_mouse_encoder_encode(
                vt.mouse_encoder as r::GhosttyMouseEncoder,
                vt.mouse_event as r::GhosttyMouseEvent,
                buf.as_mut_ptr(),
                buf.len(),
                &mut written,
            );
            if result != r::SUCCESS || written == 0 {
                None
            } else {
                Some(buf[..written].to_vec())
            }
        }
    }

    pub fn paste_text(&self, text: &[u8]) -> Result<(), String> {
        if text.is_empty() {
            return Ok(());
        }
        let mut mutable_copy = text.to_vec();
        let bracketed = self.mode(2004);
        let encoded = unsafe {
            let mut needed = 0usize;
            let first = r::ghostty_paste_encode(
                mutable_copy.as_mut_ptr() as *mut std::ffi::c_char,
                mutable_copy.len(),
                bracketed,
                ptr::null_mut(),
                0,
                &mut needed,
            );
            if first != r::SUCCESS && first != r::OUT_OF_SPACE {
                return Err(format!("paste encode failed result={first}"));
            }
            if needed == 0 {
                return Ok(());
            }
            let mut out = vec![0u8; needed];
            let mut written = 0usize;
            let second = r::ghostty_paste_encode(
                mutable_copy.as_mut_ptr() as *mut std::ffi::c_char,
                mutable_copy.len(),
                bracketed,
                out.as_mut_ptr(),
                out.len(),
                &mut written,
            );
            if second != r::SUCCESS {
                return Err(format!("paste encode write failed result={second}"));
            }
            out.truncate(written);
            out
        };
        self.send_outbound(&encoded);
        Ok(())
    }

    pub fn set_selection(&self, sx: u16, sy: u16, ex: u16, ey: u16) -> bool {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let a = r::GhosttyPoint {
                tag: r::POINT_VIEWPORT,
                value: r::GhosttyPointValue {
                    coordinate: r::GhosttyPointCoordinate {
                        x: sx,
                        y: sy as u32,
                    },
                },
            };
            let b = r::GhosttyPoint {
                tag: r::POINT_VIEWPORT,
                value: r::GhosttyPointValue {
                    coordinate: r::GhosttyPointCoordinate {
                        x: ex,
                        y: ey as u32,
                    },
                },
            };
            let mut start = r::GhosttyGridRef::default();
            let mut end = r::GhosttyGridRef::default();
            if r::ghostty_terminal_grid_ref(term, a, &mut start) != r::SUCCESS
                || r::ghostty_terminal_grid_ref(term, b, &mut end) != r::SUCCESS
            {
                return false;
            }
            let selection = r::GhosttySelection {
                start,
                end,
                rectangle: false,
            };
            r::ghostty_terminal_set(
                term,
                r::OPT_SELECTION,
                &selection as *const r::RawSelection as *const c_void,
            ) == r::SUCCESS
        }
    }

    pub fn clear_selection(&self) {
        unsafe {
            let vt = lock_mutex(&self.vt);
            r::ghostty_terminal_set(vt.term as r::GhosttyTerminal, r::OPT_SELECTION, ptr::null());
        }
        let rev = self.bump_revision(true);
        self.gate.wake(rev);
    }

    pub fn has_selection(&self) -> bool {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut selection = r::GhosttySelection::default();
            r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                r::TDATA_SELECTION,
                &mut selection as *mut r::RawSelection as *mut c_void,
            ) == r::SUCCESS
        }
    }

    pub fn format(&self, emit_kind: u32, selection_only: bool) -> Result<Vec<u8>, String> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let mut selection = r::GhosttySelection::default();
            if selection_only {
                let has = r::ghostty_terminal_get(
                    term,
                    r::TDATA_SELECTION,
                    &mut selection as *mut r::RawSelection as *mut c_void,
                ) == r::SUCCESS;
                if !has {
                    return Ok(Vec::new());
                }
            }
            let mut formatter: r::GhosttyFormatter = ptr::null_mut();
            if r::ghostty_formatter_terminal_new(ptr::null(), &mut formatter, term) != r::SUCCESS
                || formatter.is_null()
            {
                return Err("formatter creation failed".into());
            }
            struct FmtGuard(r::GhosttyFormatter);
            impl Drop for FmtGuard {
                fn drop(&mut self) {
                    unsafe { r::ghostty_formatter_free(self.0) };
                }
            }
            let guard = FmtGuard(formatter);
            let emit = emit_kind as c_int;
            r::ghostty_formatter_set(
                formatter,
                r::FMT_OPT_EMIT,
                &emit as *const c_int as *const c_void,
            );
            if selection_only {
                r::ghostty_formatter_set(
                    formatter,
                    r::FMT_OPT_SELECTION,
                    &selection as *const r::RawSelection as *const c_void,
                );
            }
            let mut needed = 0usize;
            let first = r::ghostty_formatter_format_buf(formatter, ptr::null_mut(), 0, &mut needed);
            if (first != r::SUCCESS && first != r::OUT_OF_SPACE) || needed == 0 {
                return Ok(Vec::new());
            }
            let mut out = vec![0u8; needed];
            let mut written = 0usize;
            let second = r::ghostty_formatter_format_buf(
                formatter,
                out.as_mut_ptr(),
                out.len(),
                &mut written,
            );
            drop(guard);
            if second != r::SUCCESS {
                return Err(format!("format failed result={second}"));
            }
            out.truncate(written);
            Ok(out)
        }
    }

    pub fn hyperlink_at(&self, col: u16, row: u16) -> Option<Vec<u8>> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let point = r::GhosttyPoint {
                tag: r::POINT_VIEWPORT,
                value: r::GhosttyPointValue {
                    coordinate: r::GhosttyPointCoordinate {
                        x: col,
                        y: row as u32,
                    },
                },
            };
            let mut grid_ref = r::GhosttyGridRef::default();
            if r::ghostty_terminal_grid_ref(vt.term as r::GhosttyTerminal, point, &mut grid_ref)
                != r::SUCCESS
            {
                return None;
            }
            let mut needed = 0usize;
            let first =
                r::ghostty_grid_ref_hyperlink_uri(&grid_ref, ptr::null_mut(), 0, &mut needed);
            if first != r::OUT_OF_SPACE && (first != r::SUCCESS || needed == 0) {
                return None;
            }
            if needed == 0 {
                return None;
            }
            let mut out = vec![0u8; needed];
            let mut written = 0usize;
            if r::ghostty_grid_ref_hyperlink_uri(
                &grid_ref,
                out.as_mut_ptr(),
                out.len(),
                &mut written,
            ) != r::SUCCESS
            {
                return None;
            }
            out.truncate(written);
            if out.is_empty() {
                None
            } else {
                Some(out)
            }
        }
    }

    fn scroll_behavior(&self, tag: c_int, value: r::GhosttyTerminalScrollViewportValue) {
        unsafe {
            let vt = lock_mutex(&self.vt);
            r::ghostty_terminal_scroll_viewport(
                vt.term as r::GhosttyTerminal,
                r::GhosttyTerminalScrollViewport { tag, value },
            );
        }
        let rev = self.bump_revision(true);
        self.gate.wake(rev);
    }

    pub fn scroll_delta(&self, rows: i64) {
        self.scroll_behavior(
            r::SCROLL_DELTA,
            r::GhosttyTerminalScrollViewportValue { delta: rows },
        );
    }

    pub fn scroll_to(&self, row: u64) {
        self.scroll_behavior(r::SCROLL_ROW, r::GhosttyTerminalScrollViewportValue { row });
    }

    pub fn scroll_prompt(&self, delta: i64) {
        self.scroll_behavior(
            r::SCROLL_DELTA_PROMPT,
            r::GhosttyTerminalScrollViewportValue {
                delta_prompt: delta,
            },
        );
    }

    pub fn scroll_top(&self) {
        self.scroll_behavior(
            r::SCROLL_TOP,
            r::GhosttyTerminalScrollViewportValue { row: 0 },
        );
    }

    pub fn scroll_bottom(&self) {
        self.scroll_behavior(
            r::SCROLL_BOTTOM,
            r::GhosttyTerminalScrollViewportValue { row: 0 },
        );
    }

    pub fn scrollbar(&self) -> GuiScrollbar {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut bar = GuiScrollbar::default();
            r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                r::TDATA_SCROLLBAR,
                &mut bar as *mut GuiScrollbar as *mut c_void,
            );
            bar
        }
    }

    pub fn search_set(&self, needle: &[u8]) -> bool {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let result = if needle.is_empty() {
                r::ghostty_search_set(
                    vt.search as r::GhosttySearch,
                    r::SEARCH_OPT_NEEDLE,
                    ptr::null(),
                )
            } else {
                let string = r::GhosttyString {
                    ptr: needle.as_ptr(),
                    len: needle.len() as u64,
                };
                r::ghostty_search_set(
                    vt.search as r::GhosttySearch,
                    r::SEARCH_OPT_NEEDLE,
                    &string as *const r::GhosttyString as *const c_void,
                )
            };
            self.search_active
                .store(!needle.is_empty(), Ordering::Relaxed);
            if !needle.is_empty() {
                run_search_budget(vt.search as r::GhosttySearch, 12);
            }
            result == r::SUCCESS
        }
    }

    pub fn search_step(&self, forward: i32) -> bool {
        unsafe {
            let vt = lock_mutex(&self.vt);
            run_search_budget(vt.search as r::GhosttySearch, 12);
            if forward != 0 {
                r::ghostty_search_select_next(vt.search as r::GhosttySearch) == r::SUCCESS
            } else {
                r::ghostty_search_select_prev(vt.search as r::GhosttySearch) == r::SUCCESS
            }
        }
    }

    pub fn search_stats(&self) -> (u64, u64) {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut total = 0u64;
            let mut selected = 0u64;
            r::ghostty_search_get(
                vt.search as r::GhosttySearch,
                r::SEARCH_DATA_TOTAL_MATCHES,
                &mut total as *mut u64 as *mut c_void,
            );
            let has_selected = r::ghostty_search_get(
                vt.search as r::GhosttySearch,
                r::SEARCH_DATA_SELECTED_INDEX,
                &mut selected as *mut u64 as *mut c_void,
            ) == r::SUCCESS;
            (total, if has_selected { selected } else { u64::MAX })
        }
    }

    pub fn apply_theme(&self, theme: &GuiTheme) {
        unsafe {
            let mut render = lock_mutex(&self.render);
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let unpack = |v: u32| r::GhosttyColorRgb {
                r: ((v >> 16) & 0xFF) as u8,
                g: ((v >> 8) & 0xFF) as u8,
                b: (v & 0xFF) as u8,
            };
            let bg = unpack(theme.bg);
            let fg = unpack(theme.fg);
            let cursor = unpack(theme.cursor);
            r::ghostty_terminal_set(
                term,
                r::OPT_COLOR_BACKGROUND,
                &bg as *const r::GhosttyColorRgb as *const c_void,
            );
            r::ghostty_terminal_set(
                term,
                r::OPT_COLOR_FOREGROUND,
                &fg as *const r::GhosttyColorRgb as *const c_void,
            );
            if theme.flags & 1 != 0 {
                r::ghostty_terminal_set(
                    term,
                    r::OPT_COLOR_CURSOR,
                    &cursor as *const r::GhosttyColorRgb as *const c_void,
                );
            } else {
                r::ghostty_terminal_set(term, r::OPT_COLOR_CURSOR, ptr::null());
            }
            if theme.flags & (1 << 3) != 0 || theme.palette.iter().any(|&c| c != 0) {
                let mut palette = [r::GhosttyColorRgb { r: 0, g: 0, b: 0 }; 256];
                for (i, &packed) in theme.palette.iter().enumerate() {
                    palette[i] = unpack(packed);
                }
                r::ghostty_terminal_set(
                    term,
                    r::OPT_COLOR_PALETTE,
                    palette.as_ptr() as *const c_void,
                );
            }

            if render.render_state != 0 {
                r::ghostty_render_state_free(render.render_state as r::GhosttyRenderState);
                render.render_state = 0;
            }
            let mut fresh: r::GhosttyRenderState = ptr::null_mut();
            if r::ghostty_render_state_new(ptr::null(), &mut fresh) == r::SUCCESS {
                render.render_state = fresh as usize;
            }
            drop(vt);
            drop(render);
        }
        let rev = self.bump_revision(true);
        self.gate.wake(rev);
    }

    pub fn set_minimum_contrast(&self, ratio: f32) {
        self.minimum_contrast
            .store(ratio.to_bits(), Ordering::Relaxed);
        let rev = self.bump_revision(true);
        self.gate.wake(rev);
    }

    pub fn set_scrollback_limits(&self, max_bytes: usize, max_lines: usize) {
        unsafe {
            let vt = lock_mutex(&self.vt);
            if max_bytes > 0 {
                r::ghostty_terminal_set(
                    vt.term as r::GhosttyTerminal,
                    r::OPT_SCROLLBACK_MAX_BYTES,
                    &max_bytes as *const usize as *const c_void,
                );
            }
            if max_lines > 0 {
                r::ghostty_terminal_set(
                    vt.term as r::GhosttyTerminal,
                    r::OPT_SCROLLBACK_MAX_LINES,
                    &max_lines as *const usize as *const c_void,
                );
            }
        }
    }

    pub fn set_kitty_image_limit(&self, bytes: usize) {
        if bytes == 0 {
            return;
        }
        unsafe {
            let vt = lock_mutex(&self.vt);
            let value = bytes as u64;
            r::ghostty_terminal_set(
                vt.term as r::GhosttyTerminal,
                r::OPT_KITTY_IMAGE_STORAGE_LIMIT,
                &value as *const u64 as *const c_void,
            );
        }
    }

    pub fn set_title_report(&self, enabled: bool) {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let value: u8 = if enabled { 1 } else { 0 };
            r::ghostty_terminal_set(
                vt.term as r::GhosttyTerminal,
                r::OPT_TITLE_REPORT,
                &value as *const u8 as *const c_void,
            );
        }
    }

    pub fn set_clipboard_text(&self, text: &[u8]) {
        *lock_mutex(&self.bridge.clipboard_text) = text.to_vec();
        self.bridge
            .clipboard_read_allowed
            .store(true, Ordering::Relaxed);
    }

    pub fn set_clipboard_write_allowed(&self, allowed: bool) {
        self.bridge
            .clipboard_write_allowed
            .store(allowed, Ordering::Relaxed);
    }

    pub fn acquire_frame(&self) -> Result<Arc<FrameSnapshot>, String> {
        let mut render = lock_mutex(&self.render);
        if render.render_state == 0 {
            return Err("render state is unavailable".into());
        }
        let rs = render.render_state as r::GhosttyRenderState;
        let cols: u16;
        let rows: u16;
        let dirty: c_int;
        let scrollbar: GuiScrollbar;
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            if r::ghostty_render_state_begin_update(rs, term) != r::SUCCESS {
                return Err("render state begin_update failed".into());
            }
            let mut c = 80u16;
            let mut r_rows = 24u16;
            r::ghostty_terminal_get(term, r::TDATA_COLS, &mut c as *mut u16 as *mut c_void);
            r::ghostty_terminal_get(term, r::TDATA_ROWS, &mut r_rows as *mut u16 as *mut c_void);
            cols = c;
            rows = r_rows;
            scrollbar = {
                let mut bar = GuiScrollbar::default();
                r::ghostty_terminal_get(
                    term,
                    r::TDATA_SCROLLBAR,
                    &mut bar as *mut GuiScrollbar as *mut c_void,
                );
                bar
            };
            drop(vt);

            let mut d: c_int = 0;
            r::ghostty_render_state_get(rs, r::RS_DIRTY, &mut d as *mut c_int as *mut c_void);
            dirty = d;
            r::ghostty_render_state_end_update(rs);

            let mut default_bg = r::GhosttyColorRgb { r: 0, g: 0, b: 0 };
            let mut default_fg = r::GhosttyColorRgb {
                r: 255,
                g: 255,
                b: 255,
            };
            let mut cursor_color = r::GhosttyColorRgb { r: 0, g: 0, b: 0 };
            r::ghostty_render_state_get(
                rs,
                r::RS_COLOR_BACKGROUND,
                &mut default_bg as *mut r::GhosttyColorRgb as *mut c_void,
            );
            r::ghostty_render_state_get(
                rs,
                r::RS_COLOR_FOREGROUND,
                &mut default_fg as *mut r::GhosttyColorRgb as *mut c_void,
            );
            let mut cursor_has_color = false;
            r::ghostty_render_state_get(
                rs,
                r::RS_COLOR_CURSOR_HAS_VALUE,
                &mut cursor_has_color as *mut bool as *mut c_void,
            );
            r::ghostty_render_state_get(
                rs,
                r::RS_COLOR_CURSOR,
                &mut cursor_color as *mut r::GhosttyColorRgb as *mut c_void,
            );
            let mut cursor_style_raw: c_int = 0;
            r::ghostty_render_state_get(
                rs,
                r::RS_CURSOR_VISUAL_STYLE,
                &mut cursor_style_raw as *mut c_int as *mut c_void,
            );
            let mut cursor_x = 0u16;
            let mut cursor_y = 0u16;
            let mut cursor_has_viewport = false;
            let mut cursor_visible = false;
            let mut cursor_blinking = false;
            let mut cursor_wide_tail = false;
            let mut cursor_password = false;
            r::ghostty_render_state_get(
                rs,
                r::RS_CURSOR_VIEWPORT_X,
                &mut cursor_x as *mut u16 as *mut c_void,
            );
            r::ghostty_render_state_get(
                rs,
                r::RS_CURSOR_VIEWPORT_Y,
                &mut cursor_y as *mut u16 as *mut c_void,
            );
            r::ghostty_render_state_get(
                rs,
                r::RS_CURSOR_VIEWPORT_HAS_VALUE,
                &mut cursor_has_viewport as *mut bool as *mut c_void,
            );
            r::ghostty_render_state_get(
                rs,
                r::RS_CURSOR_VISIBLE,
                &mut cursor_visible as *mut bool as *mut c_void,
            );
            r::ghostty_render_state_get(
                rs,
                r::RS_CURSOR_BLINKING,
                &mut cursor_blinking as *mut bool as *mut c_void,
            );
            r::ghostty_render_state_get(
                rs,
                r::RS_CURSOR_VIEWPORT_WIDE_TAIL,
                &mut cursor_wide_tail as *mut bool as *mut c_void,
            );
            r::ghostty_render_state_get(
                rs,
                r::RS_CURSOR_PASSWORD_INPUT,
                &mut cursor_password as *mut bool as *mut c_void,
            );

            let mut cursor_flags = 0u32;
            if cursor_visible {
                cursor_flags |= CURSOR_VISIBLE;
            }
            if cursor_has_viewport {
                cursor_flags |= CURSOR_IN_VIEWPORT;
            }
            if cursor_wide_tail {
                cursor_flags |= CURSOR_WIDE_TAIL;
            }
            if cursor_blinking {
                cursor_flags |= CURSOR_BLINKING;
            }
            if cursor_has_color {
                cursor_flags |= CURSOR_HAS_COLOR;
            }
            if cursor_password {
                cursor_flags |= CURSOR_PASSWORD_INPUT;
            }
            let cursor_style = match cursor_style_raw {
                0 => 1,
                1 => 2,
                2 => 3,
                3 => 4,
                _ => 0,
            };

            let mut row_iter_ptr = render.row_iter as r::GhosttyRenderStateRowIterator;
            if r::ghostty_render_state_get(
                rs,
                r::RS_ROW_ITERATOR,
                &mut row_iter_ptr as *mut r::GhosttyRenderStateRowIterator as *mut c_void,
            ) != r::SUCCESS
            {
                return Err("row iterator binding failed".into());
            }
            render.row_iter = row_iter_ptr as usize;
            let mut cells_ptr = render.cells as r::GhosttyRenderStateRowCells;
            let min_contrast = f32::from_bits(self.minimum_contrast.load(Ordering::Relaxed));

            let mut row_list: Vec<GuiFrameRow> = Vec::with_capacity(rows as usize);
            let mut cell_list: Vec<GuiFrameCell> =
                Vec::with_capacity((cols as usize) * (rows as usize));
            let mut strings: Vec<u8> = Vec::with_capacity((cols as usize) * (rows as usize) * 2);

            while r::ghostty_render_state_row_iterator_next(row_iter_ptr) {
                let slot = row_list.len() as u16;
                if slot >= rows {
                    break;
                }
                let mut viewport_y: i32 = slot as i32;
                let mut row_dirty = false;
                let mut row_id: u64 = 0;
                r::ghostty_render_state_row_get(
                    row_iter_ptr,
                    r::ROW_DATA_VIEWPORT_Y,
                    &mut viewport_y as *mut i32 as *mut c_void,
                );
                r::ghostty_render_state_row_get(
                    row_iter_ptr,
                    r::ROW_DATA_DIRTY,
                    &mut row_dirty as *mut bool as *mut c_void,
                );
                r::ghostty_render_state_row_get(
                    row_iter_ptr,
                    r::ROW_DATA_ID,
                    &mut row_id as *mut u64 as *mut c_void,
                );
                if r::ghostty_render_state_row_get(
                    row_iter_ptr,
                    r::ROW_DATA_CELLS,
                    &mut cells_ptr as *mut r::GhosttyRenderStateRowCells as *mut c_void,
                ) != r::SUCCESS
                {
                    cell_list.resize(cell_list.len() + cols as usize, GuiFrameCell::default());
                    row_list.push(GuiFrameRow {
                        viewport_y,
                        dirty: if row_dirty { 1 } else { 0 },
                        flags: 0,
                        reserved: slot as u32,
                        row_id,
                        hash: 0,
                    });
                    continue;
                }

                let mut row_hash: u64 = 0xcbf29ce484222325;
                for x in 0..cols {
                    if r::ghostty_render_state_row_cells_select(cells_ptr, x) != r::SUCCESS {
                        cell_list.push(GuiFrameCell::default());
                        continue;
                    }
                    let mut style = r::GhosttyStyle::default();
                    r::ghostty_render_state_row_cells_get(
                        cells_ptr,
                        r::CELL_STYLE,
                        &mut style as *mut r::GhosttyStyle as *mut c_void,
                    );

                    let mut bg = default_bg;
                    let mut fg = default_fg;
                    let has_bg = r::ghostty_render_state_row_cells_get(
                        cells_ptr,
                        r::CELL_BG_COLOR,
                        &mut bg as *mut r::GhosttyColorRgb as *mut c_void,
                    ) == r::SUCCESS;
                    let has_fg = r::ghostty_render_state_row_cells_get(
                        cells_ptr,
                        r::CELL_FG_COLOR,
                        &mut fg as *mut r::GhosttyColorRgb as *mut c_void,
                    ) == r::SUCCESS;

                    let mut packed_bg = pack_rgb(bg.r, bg.g, bg.b);
                    let mut packed_fg = pack_rgb(fg.r, fg.g, fg.b);
                    let mut flags = 0u32;
                    if has_bg {
                        flags |= CELL_HAS_BG;
                    }
                    if has_fg {
                        flags |= CELL_HAS_FG;
                    }

                    let sf = style.flags;
                    if sf & r::STYLE_FLAG_BOLD != 0 {
                        flags |= CELL_BOLD;
                    }
                    if sf & r::STYLE_FLAG_ITALIC != 0 {
                        flags |= CELL_ITALIC;
                    }
                    if sf & r::STYLE_FLAG_FAINT != 0 {
                        flags |= CELL_FAINT;
                    }
                    if sf & r::STYLE_FLAG_BLINK != 0 {
                        flags |= CELL_BLINK;
                    }
                    if sf & r::STYLE_FLAG_INVISIBLE != 0 {
                        flags |= CELL_INVISIBLE;
                    }
                    if sf & r::STYLE_FLAG_STRIKETHROUGH != 0 {
                        flags |= CELL_STRIKETHROUGH;
                    }
                    if sf & r::STYLE_FLAG_OVERLINE != 0 {
                        flags |= CELL_OVERLINE;
                    }
                    flags |= (sf as u32) & CELL_UNDERLINE_MASK;

                    let mut underline_rgb = packed_fg;
                    if style.underline_color.tag != 0 {
                        let u = style.underline_color.value.rgb;
                        underline_rgb = pack_rgb(u.r, u.g, u.b);
                        flags |= CELL_HAS_UNDERLINE_COLOR;
                    }
                    if sf & r::STYLE_FLAG_INVERSE != 0 {
                        std::mem::swap(&mut packed_fg, &mut packed_bg);
                        flags |= CELL_HAS_BG | CELL_HAS_FG | CELL_INVERSE_RESOLVED;
                    }
                    if min_contrast > 1.0 {
                        let adjusted = color::raise_contrast(
                            Rgb::new(
                                (packed_fg >> 16) as u8,
                                (packed_fg >> 8) as u8,
                                packed_fg as u8,
                            ),
                            Rgb::new(
                                (packed_bg >> 16) as u8,
                                (packed_bg >> 8) as u8,
                                packed_bg as u8,
                            ),
                            min_contrast,
                        );
                        packed_fg = pack_rgb(adjusted.r, adjusted.g, adjusted.b);
                    }

                    let mut selected = false;
                    r::ghostty_render_state_row_cells_get(
                        cells_ptr,
                        r::CELL_SELECTED,
                        &mut selected as *mut bool as *mut c_void,
                    );
                    if selected {
                        flags |= CELL_SELECTED;
                    }

                    let mut cell_width = 1u32;
                    let mut hyperlink_id = 0u32;
                    let mut raw_cell: r::GhosttyCell = 0;
                    if r::ghostty_render_state_row_cells_get(
                        cells_ptr,
                        r::CELL_RAW,
                        &mut raw_cell as *mut r::GhosttyCell as *mut c_void,
                    ) == r::SUCCESS
                    {
                        let mut wide: c_int = r::CELL_WIDE_NARROW;
                        if r::ghostty_cell_get(
                            raw_cell,
                            r::CELL_DATA_WIDE,
                            &mut wide as *mut c_int as *mut c_void,
                        ) == r::SUCCESS
                        {
                            match wide {
                                r::CELL_WIDE_WIDE => cell_width = 2,
                                r::CELL_WIDE_SPACER_TAIL => cell_width = 0,
                                _ => cell_width = 1,
                            }
                        }
                        let mut has_link = false;
                        if r::ghostty_cell_get(
                            raw_cell,
                            r::CELL_DATA_HAS_HYPERLINK,
                            &mut has_link as *mut bool as *mut c_void,
                        ) == r::SUCCESS
                            && has_link
                        {
                            flags |= CELL_HAS_LINK;
                            hyperlink_id = 1;
                        }
                    }

                    let mut small = [0u8; 64];
                    let mut buffer = r::GhosttyBuffer {
                        ptr: small.as_mut_ptr(),
                        cap: small.len() as u64,
                        len: 0,
                    };
                    let text_result = r::ghostty_render_state_row_cells_get(
                        cells_ptr,
                        r::CELL_GRAPHEMES_UTF8,
                        &mut buffer as *mut r::GhosttyBuffer as *mut c_void,
                    );
                    let string_offset = strings.len() as u32;
                    let string_len = if text_result == r::SUCCESS {
                        let n = buffer.len.min(small.len() as u64) as usize;
                        strings.extend_from_slice(&small[..n]);
                        n as u32
                    } else if text_result == r::OUT_OF_SPACE && buffer.len > 0 {
                        let mut heap = vec![0u8; buffer.len as usize];
                        let mut big_buf = r::GhosttyBuffer {
                            ptr: heap.as_mut_ptr(),
                            cap: heap.len() as u64,
                            len: 0,
                        };
                        if r::ghostty_render_state_row_cells_get(
                            cells_ptr,
                            r::CELL_GRAPHEMES_UTF8,
                            &mut big_buf as *mut r::GhosttyBuffer as *mut c_void,
                        ) == r::SUCCESS
                        {
                            let n = big_buf.len.min(heap.len() as u64) as usize;
                            strings.extend_from_slice(&heap[..n]);
                            n as u32
                        } else {
                            0
                        }
                    } else {
                        0
                    };

                    row_hash =
                        row_hash ^ (packed_fg as u64) ^ ((packed_bg as u64) << 32) ^ (flags as u64);
                    row_hash = row_hash.wrapping_mul(0x100000001b3);
                    cell_list.push(GuiFrameCell {
                        grapheme_offset: string_offset,
                        grapheme_len: string_len,
                        fg_rgb: packed_fg,
                        bg_rgb: packed_bg,
                        underline_rgb,
                        style_flags: flags,
                        cell_width,
                        hyperlink_id,
                    });
                }
                row_list.push(GuiFrameRow {
                    viewport_y,
                    dirty: if row_dirty { 1 } else { 0 },
                    flags: 0,
                    reserved: slot as u32,
                    row_id,
                    hash: row_hash,
                });
            }

            let mut image_iter_ptr = render.image_iter as r::GhosttyRenderStateImageIterator;
            let mut images: Vec<GuiImagePlacement> = Vec::new();
            if r::ghostty_render_state_get(
                rs,
                r::RS_IMAGE_ITERATOR,
                &mut image_iter_ptr as *mut r::GhosttyRenderStateImageIterator as *mut c_void,
            ) == r::SUCCESS
            {
                render.image_iter = image_iter_ptr as usize;
                while r::ghostty_render_state_image_iterator_next(image_iter_ptr) {
                    let mut protocol: c_int = 0;
                    let mut id: u32 = 0;
                    let mut generation: u64 = 0;
                    let mut layer: c_int = 0;
                    let mut z: i32 = 0;
                    let mut viewport_col: i32 = 0;
                    let mut viewport_row: i32 = 0;
                    let mut grid_cols = 0u32;
                    let mut grid_rows = 0u32;
                    let mut offset_x = 0u32;
                    let mut offset_y = 0u32;
                    let mut pixel_w = 0u32;
                    let mut pixel_h = 0u32;
                    let mut source_x = 0u32;
                    let mut source_y = 0u32;
                    let mut source_w = 0u32;
                    let mut source_h = 0u32;
                    let get = |tag: c_int, ptr_out: *mut c_void| {
                        r::ghostty_render_state_image_get(image_iter_ptr, tag, ptr_out);
                    };
                    get(
                        r::IMAGE_DATA_PROTOCOL,
                        &mut protocol as *mut c_int as *mut c_void,
                    );
                    get(r::IMAGE_DATA_IMAGE_ID, &mut id as *mut u32 as *mut c_void);
                    get(
                        r::IMAGE_DATA_IMAGE_GENERATION,
                        &mut generation as *mut u64 as *mut c_void,
                    );
                    get(r::IMAGE_DATA_LAYER, &mut layer as *mut c_int as *mut c_void);
                    get(r::IMAGE_DATA_Z, &mut z as *mut i32 as *mut c_void);
                    get(
                        r::IMAGE_DATA_VIEWPORT_COL,
                        &mut viewport_col as *mut i32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_VIEWPORT_ROW,
                        &mut viewport_row as *mut i32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_GRID_COLS,
                        &mut grid_cols as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_GRID_ROWS,
                        &mut grid_rows as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_CELL_OFFSET_X,
                        &mut offset_x as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_CELL_OFFSET_Y,
                        &mut offset_y as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_PIXEL_WIDTH,
                        &mut pixel_w as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_PIXEL_HEIGHT,
                        &mut pixel_h as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_SOURCE_X,
                        &mut source_x as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_SOURCE_Y,
                        &mut source_y as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_SOURCE_WIDTH,
                        &mut source_w as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_SOURCE_HEIGHT,
                        &mut source_h as *mut u32 as *mut c_void,
                    );
                    images.push(GuiImagePlacement {
                        image_id: id as u64,
                        generation,
                        protocol: protocol as u32,
                        layer: layer as u32,
                        z: z as u32,
                        reserved: 0,
                        viewport_col,
                        viewport_row,
                        grid_cols,
                        grid_rows,
                        offset_x,
                        offset_y,
                        pixel_w,
                        pixel_h,
                        source_x,
                        source_y,
                        source_w,
                        source_h,
                    });
                }
            }
            images.sort_by_key(|p| (p.layer, p.z));
            r::ghostty_render_state_clean(rs);

            let search_total = {
                let mut t = 0u64;
                let vt = lock_mutex(&self.vt);
                r::ghostty_search_get(
                    vt.search as r::GhosttySearch,
                    r::SEARCH_DATA_TOTAL_MATCHES,
                    &mut t as *mut u64 as *mut c_void,
                );
                t
            };
            let search_selected = {
                let vt = lock_mutex(&self.vt);
                let mut s = 0u64;
                if r::ghostty_search_get(
                    vt.search as r::GhosttySearch,
                    r::SEARCH_DATA_SELECTED_INDEX,
                    &mut s as *mut u64 as *mut c_void,
                ) == r::SUCCESS
                {
                    s
                } else {
                    u64::MAX
                }
            };
            let mut selection_hash = 0u64;
            {
                let vt = lock_mutex(&self.vt);
                let mut selection = r::GhosttySelection::default();
                if r::ghostty_terminal_get(
                    vt.term as r::GhosttyTerminal,
                    r::TDATA_SELECTION,
                    &mut selection as *mut r::RawSelection as *mut c_void,
                ) == r::SUCCESS
                {
                    let mut bytes = Vec::with_capacity(16);
                    bytes.extend_from_slice(&selection.start.x.to_le_bytes());
                    bytes.extend_from_slice(&selection.start.y.to_le_bytes());
                    bytes.extend_from_slice(&selection.end.x.to_le_bytes());
                    bytes.extend_from_slice(&selection.end.y.to_le_bytes());
                    selection_hash = fnv1a64(&bytes);
                }
            }

            let default_bg_u32 = pack_rgb(default_bg.r, default_bg.g, default_bg.b);
            let default_fg_u32 = pack_rgb(default_fg.r, default_fg.g, default_fg.b);
            let cursor_color_u32 = if cursor_has_color {
                pack_rgb(cursor_color.r, cursor_color.g, cursor_color.b)
            } else {
                default_fg_u32
            };

            Ok(Arc::new(FrameSnapshot {
                cols,
                rows,
                dirty: dirty as u32,
                flags: 0,
                cursor_x,
                cursor_y,
                cursor_style,
                cursor_flags,
                default_bg: default_bg_u32,
                default_fg: default_fg_u32,
                cursor_color: cursor_color_u32,
                scrollbar,
                revision: self.revision.load(Ordering::Relaxed),
                selection_hash,
                search_total,
                search_selected,
                row_items: row_list,
                cell_items: cell_list,
                strings,
                images,
            }))
        }
    }

    pub fn kitty_image_info(&self, image_id: u64) -> Result<(u32, u32, u32, u64, usize), String> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut graphics: r::GhosttyKittyGraphics = ptr::null_mut();
            if r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                r::TDATA_KITTY_GRAPHICS,
                &mut graphics as *mut r::GhosttyKittyGraphics as *mut c_void,
            ) != r::SUCCESS
                || graphics.is_null()
            {
                return Err("kitty graphics storage unavailable".into());
            }
            let image = r::ghostty_kitty_graphics_image(graphics, image_id as u32);
            if image.is_null() {
                return Err(format!("kitty image {image_id} not found"));
            }
            let mut w = 0u32;
            let mut h = 0u32;
            let mut fmt: c_int = 0;
            let mut generation = 0u64;
            let mut pixels = bridge::RawString {
                ptr: ptr::null(),
                len: 0,
            };
            r::ghostty_kitty_graphics_image_get(
                image,
                r::KITTY_IMAGE_DATA_WIDTH,
                &mut w as *mut u32 as *mut c_void,
            );
            r::ghostty_kitty_graphics_image_get(
                image,
                r::KITTY_IMAGE_DATA_HEIGHT,
                &mut h as *mut u32 as *mut c_void,
            );
            r::ghostty_kitty_graphics_image_get(
                image,
                r::KITTY_IMAGE_DATA_FORMAT,
                &mut fmt as *mut c_int as *mut c_void,
            );
            r::ghostty_kitty_graphics_image_get(
                image,
                r::KITTY_IMAGE_DATA_GENERATION,
                &mut generation as *mut u64 as *mut c_void,
            );
            let has_pixels = r::ghostty_kitty_graphics_image_get(
                image,
                r::KITTY_IMAGE_DATA_PIXELS,
                &mut pixels as *mut bridge::RawString as *mut c_void,
            ) == r::SUCCESS;
            let pixel_len = if has_pixels {
                pixels.len
            } else {
                (w as usize) * (h as usize) * 4
            };
            Ok((w, h, fmt as u32, generation, pixel_len))
        }
    }

    pub fn kitty_image_pixels(&self, image_id: u64) -> Result<Vec<u8>, String> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut graphics: r::GhosttyKittyGraphics = ptr::null_mut();
            if r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                r::TDATA_KITTY_GRAPHICS,
                &mut graphics as *mut r::GhosttyKittyGraphics as *mut c_void,
            ) != r::SUCCESS
                || graphics.is_null()
            {
                return Err("kitty graphics storage unavailable".into());
            }
            let image = r::ghostty_kitty_graphics_image(graphics, image_id as u32);
            if image.is_null() {
                return Err(format!("kitty image {image_id} not found"));
            }
            let mut pixels = bridge::RawString {
                ptr: ptr::null(),
                len: 0,
            };
            if r::ghostty_kitty_graphics_image_get(
                image,
                r::KITTY_IMAGE_DATA_PIXELS,
                &mut pixels as *mut bridge::RawString as *mut c_void,
            ) != r::SUCCESS
                || pixels.ptr.is_null()
                || pixels.len == 0
            {
                return Ok(Vec::new());
            }
            Ok(std::slice::from_raw_parts(pixels.ptr, pixels.len).to_vec())
        }
    }

    pub fn snapshot_encode(&self) -> Result<Vec<u8>, String> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut ptr_out: *mut u8 = ptr::null_mut();
            let mut len = 0usize;
            let status = r::ghostty_snapshot_encode_alloc(
                vt.term as r::GhosttyTerminal,
                ptr::null(),
                &mut ptr_out,
                &mut len,
            );
            if status != r::SUCCESS || ptr_out.is_null() || len == 0 || len > 128 * 1024 * 1024 {
                if !ptr_out.is_null() && len > 0 {
                    r::ghostty_free(ptr::null(), ptr_out, len);
                }
                return Err(format!("snapshot encode failed result={status}"));
            }
            let copy = std::slice::from_raw_parts(ptr_out, len).to_vec();
            r::ghostty_free(ptr::null(), ptr_out, len);
            Ok(copy)
        }
    }

    pub fn snapshot_encode_alloc(&self) -> Result<(usize, usize), String> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut ptr_out: *mut u8 = ptr::null_mut();
            let mut len = 0usize;
            let status = r::ghostty_snapshot_encode_alloc(
                vt.term as r::GhosttyTerminal,
                ptr::null(),
                &mut ptr_out,
                &mut len,
            );
            if status != r::SUCCESS || ptr_out.is_null() || len == 0 || len > 128 * 1024 * 1024 {
                if !ptr_out.is_null() && len > 0 {
                    r::ghostty_free(ptr::null(), ptr_out, len);
                }
                return Err(format!("snapshot encode failed result={status}"));
            }
            Ok((ptr_out as usize, len))
        }
    }

    pub fn free_native_bytes(ptr: usize, len: usize) {
        if ptr != 0 && len > 0 {
            unsafe {
                r::ghostty_free(ptr::null(), ptr as *mut u8, len);
            }
        }
    }

    pub fn set_enquiry_response(&self, bytes: &[u8]) {
        self.bridge.set_enquiry(bytes.to_vec());
    }

    pub fn set_osc_color_report_format(&self, format: &str) {
        *lock_mutex(&self.osc_color_format) = crate::color_report::normalize(format);
    }

    pub fn program_status(&self) -> bridge::ProgramStatusData {
        lock_mutex(&self.bridge.program_status).clone()
    }

    pub fn kitty_animation_tick(&self, now_ms: u64) -> Result<Option<u64>, String> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut graphics: r::GhosttyKittyGraphics = ptr::null_mut();
            if r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                r::TDATA_KITTY_GRAPHICS,
                &mut graphics as *mut r::GhosttyKittyGraphics as *mut c_void,
            ) != r::SUCCESS
                || graphics.is_null()
            {
                return Ok(None);
            }
            let mut next_ms = 0u64;
            let status = r::ghostty_kitty_graphics_animation_tick(graphics, now_ms, &mut next_ms);
            if status == r::SUCCESS {
                Ok(Some(next_ms))
            } else if status == r::NO_VALUE {
                Ok(None)
            } else {
                Err(format!("kitty animation tick failed result={status}"))
            }
        }
    }

    pub fn set_owner_attached(self: &Arc<Self>, attached: bool) {
        self.set_owner_attached_with_grace(attached, DEFAULT_ORPHAN_GRACE);
    }

    pub fn set_owner_attached_with_grace(self: &Arc<Self>, attached: bool, grace: Duration) {
        let generation = {
            let mut state = lock_mutex(&self.owner.state);
            state.attached = attached;
            state.generation = state.generation.wrapping_add(1);
            self.owner.cv.notify_all();
            state.generation
        };
        if attached {
            let rev = self.bump_revision(true);
            self.gate.wake(rev);
            return;
        }
        let weak = Arc::downgrade(self);
        let owner = Arc::clone(&self.owner);
        std::thread::spawn(move || {
            let guard = lock_mutex(&owner.state);
            let (guard, _timeout) = owner
                .cv
                .wait_timeout_while(guard, grace, |st| {
                    !st.attached && st.generation == generation
                })
                .unwrap_or_else(|e| e.into_inner());
            let still_detached = !guard.attached && guard.generation == generation;
            drop(guard);
            if still_detached {
                if let Some(session) = weak.upgrade() {
                    session.stop();
                }
            }
        });
    }

    pub fn poll_event_records(&self) -> (Vec<EventRecord>, u64) {
        self.events.drain()
    }

    pub fn wait_change(&self, timeout_ms: u32) -> u64 {
        let gen = self.events.generation();
        self.events.wait_generation(gen, timeout_ms)
    }
}

const GUI_SHELL_INTEGRATION_NONE_CONST: i32 = 0;

fn resolve_executable(program: &str) -> String {
    if program.contains('/') || program.contains('\\') {
        return program.to_owned();
    }
    if let Some(path) = find_on_path(program) {
        return path;
    }
    program.to_owned()
}

fn find_on_path(program: &str) -> Option<String> {
    let path_var = std::env::var("PATH").ok()?;
    for dir in std::env::split_paths(&path_var) {
        let candidate: PathBuf = Path::new(&dir).join(program);
        if candidate.is_file() {
            return Some(candidate.to_string_lossy().into_owned());
        }
    }
    None
}

impl Drop for SessionCore {
    fn drop(&mut self) {
        {
            let mut state = lock_mutex(&self.owner.state);
            state.generation = state.generation.wrapping_add(1);
        }
        self.owner.cv.notify_all();
        self.stop();
        let render = self.render.get_mut().unwrap_or_else(|e| e.into_inner());
        let vt = self.vt.get_mut().unwrap_or_else(|e| e.into_inner());
        unsafe {
            if render.cells != 0 {
                r::ghostty_render_state_row_cells_free(
                    render.cells as r::GhosttyRenderStateRowCells,
                );
                render.cells = 0;
            }
            if render.row_iter != 0 {
                r::ghostty_render_state_row_iterator_free(
                    render.row_iter as r::GhosttyRenderStateRowIterator,
                );
                render.row_iter = 0;
            }
            if render.image_iter != 0 {
                r::ghostty_render_state_image_iterator_free(
                    render.image_iter as r::GhosttyRenderStateImageIterator,
                );
                render.image_iter = 0;
            }
            if vt.mouse_event != 0 {
                r::ghostty_mouse_event_free(vt.mouse_event as r::GhosttyMouseEvent);
                vt.mouse_event = 0;
            }
            if vt.mouse_encoder != 0 {
                r::ghostty_mouse_encoder_free(vt.mouse_encoder as r::GhosttyMouseEncoder);
                vt.mouse_encoder = 0;
            }
            if vt.key_encoder != 0 {
                r::ghostty_key_encoder_free(vt.key_encoder as r::GhosttyKeyEncoder);
                vt.key_encoder = 0;
            }
            if vt.search != 0 {
                r::ghostty_search_free(vt.search as r::GhosttySearch);
                vt.search = 0;
            }
            if render.render_state != 0 {
                r::ghostty_render_state_free(render.render_state as r::GhosttyRenderState);
                render.render_state = 0;
            }
            if vt.term != 0 {
                r::ghostty_terminal_free(vt.term as r::GhosttyTerminal);
                vt.term = 0;
            }
        }
        self.gate.clear();
    }
}
