use super::bridge::{self, CallbackBridge, EventHub};
use super::frame::{
    fnv1a64, pack_rgb, EventRecord, FrameSnapshot, GuiFrameCell, GuiFrameRow, GuiImagePlacement,
    GuiScrollbar, GuiTheme,
};
use super::raw as r;
use crate::theme::color::{self, Rgb};
use crate::terminal::pending_output::{PendingOutput, DEFAULT_CAP};
use crate::termio::pty::{self, PtyLaunch, PtyProcess};
use crate::termio::shell_plan::{self, ShellIntegrationFeatures};
use std::cell::RefCell;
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
const CELL_SEARCH_MATCH: u32 = 1 << 15;
const CELL_SEARCH_SELECTED: u32 = 1 << 16;
const CELL_HAS_LINK: u32 = 1 << 17;
const CELL_INVERSE_RESOLVED: u32 = 1 << 18;

const ROW_WRAP: u32 = 1 << 0;
const ROW_WRAP_CONTINUATION: u32 = 1 << 1;
const ROW_SELECTED: u32 = 1 << 2;
const ROW_PROMPT: u32 = 1 << 3;

const CURSOR_VISIBLE: u32 = 1 << 0;
const CURSOR_IN_VIEWPORT: u32 = 1 << 1;
const CURSOR_WIDE_TAIL: u32 = 1 << 2;
const CURSOR_BLINKING: u32 = 1 << 3;
const CURSOR_HAS_COLOR: u32 = 1 << 4;
const CURSOR_PASSWORD_INPUT: u32 = 1 << 5;

thread_local! {
    static CALLBACK_GATE_STACK: RefCell<Vec<u64>> = const { RefCell::new(Vec::new()) };
}

static NEXT_CALLBACK_GATE_ID: AtomicU64 = AtomicU64::new(1);

#[derive(Clone, Copy, Default)]
pub struct SessionCallbacks {
    pub userdata: usize,
    pub on_wake: Option<unsafe extern "C" fn(*mut c_void, u64)>,
    pub write_output: Option<unsafe extern "C" fn(*mut c_void, *const u8, usize)>,
    pub clipboard_read: Option<bridge::GuiClipboardReadHostFn>,
    pub clipboard_write: Option<bridge::GuiClipboardWriteHostFn>,
}

struct GateState {
    callbacks: SessionCallbacks,
    cleared: bool,
    in_flight: usize,
}

pub struct CallbackGate {
    id: u64,
    state: Mutex<GateState>,
    cv: Condvar,
}

struct CallbackScope {
    gate_id: u64,
}

impl CallbackScope {
    fn enter(gate_id: u64) -> Self {
        CALLBACK_GATE_STACK.with(|stack| stack.borrow_mut().push(gate_id));
        Self { gate_id }
    }
}

impl Drop for CallbackScope {
    fn drop(&mut self) {
        CALLBACK_GATE_STACK.with(|stack| {
            let mut stack = stack.borrow_mut();
            if let Some(pos) = stack.iter().rposition(|id| *id == self.gate_id) {
                stack.remove(pos);
            }
        });
    }
}

impl CallbackGate {
    fn new(callbacks: SessionCallbacks) -> Self {
        Self {
            id: NEXT_CALLBACK_GATE_ID.fetch_add(1, Ordering::Relaxed),
            state: Mutex::new(GateState {
                callbacks,
                cleared: false,
                in_flight: 0,
            }),
            cv: Condvar::new(),
        }
    }

    fn is_inside_this_gate(&self) -> bool {
        CALLBACK_GATE_STACK.with(|stack| stack.borrow().iter().any(|id| *id == self.id))
    }

    /// Enters a host callback if the gate is open. Returns the callback table copy
    /// captured while the in-flight count is incremented, so `clear` cannot race
    /// between admission and invocation.
    fn enter(&self) -> Option<SessionCallbacks> {
        let mut state = self.state.lock().unwrap_or_else(|e| e.into_inner());
        if state.cleared {
            return None;
        }
        state.in_flight += 1;
        Some(state.callbacks)
    }

    fn leave(&self) {
        let mut state = self.state.lock().unwrap_or_else(|e| e.into_inner());
        state.in_flight = state.in_flight.saturating_sub(1);
        if state.in_flight == 0 {
            if state.cleared {
                // Deferred clear requested from inside a callback: callbacks are
                // released only after the final in-flight invocation exits.
                state.callbacks = SessionCallbacks::default();
            }
            self.cv.notify_all();
        }
    }

    /// Runs `body` inside the unified callback barrier for wake, write-output and
    /// clipboard callbacks. Returns false when the gate is already cleared.
    pub(crate) fn call<F>(&self, body: F) -> bool
    where
        F: FnOnce(SessionCallbacks),
    {
        let Some(callbacks) = self.enter() else {
            return false;
        };
        let scope = CallbackScope::enter(self.id);
        let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
            body(callbacks);
        }));
        drop(scope);
        self.leave();
        true
    }

    pub fn wake(&self, revision: u64) {
        self.call(|cb| unsafe {
            if let Some(f) = cb.on_wake {
                f(cb.userdata as *mut c_void, revision);
            }
        });
    }

    pub fn write(&self, data: &[u8]) -> bool {
        let mut wrote = false;
        self.call(|cb| unsafe {
            if let Some(f) = cb.write_output {
                wrote = true;
                f(cb.userdata as *mut c_void, data.as_ptr(), data.len());
            }
        });
        wrote
    }

    /// Forbids new callbacks and waits for in-flight callbacks to exit. When
    /// invoked from a callback of this same gate, waits are deferred to the last
    /// callback exit so a callback-triggered close never waits on itself.
    pub fn clear(&self) -> bool {
        let mut state = self.state.lock().unwrap_or_else(|e| e.into_inner());
        state.cleared = true;
        if self.is_inside_this_gate() {
            return false;
        }
        while state.in_flight > 0 {
            state = self.cv.wait(state).unwrap_or_else(|e| e.into_inner());
        }
        state.callbacks = SessionCallbacks::default();
        self.cv.notify_all();
        true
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
    selection_gesture: usize,
    gesture_press: usize,
    gesture_release: usize,
    gesture_drag: usize,
    gesture_autoscroll: usize,
    gesture_deep_press: usize,
}

#[derive(Clone, Debug)]
pub struct PromptCellInfo {
    pub semantic: i32,
    pub wide: i32,
    pub has_text: bool,
}

#[derive(Clone, Debug)]
pub struct PromptRowInfo {
    pub wrap: bool,
    pub wrap_continuation: bool,
    pub semantic_prompt: i32,
    pub cells: Vec<PromptCellInfo>,
}

#[derive(Clone, Copy, Default, Debug)]
pub struct SelectionGestureOutcome {
    pub produced_selection: bool,
    pub cleared_selection: bool,
    pub click_count: i32,
    pub dragged: bool,
    pub autoscroll: i32,
    pub behavior: i32,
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
    pub gate: Arc<CallbackGate>,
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
    if r::ghostty_search_feed(search) != r::SUCCESS {
        return true;
    }
    for _ in 0..10000 {
        let mut status: c_int = 0;
        if r::ghostty_search_tick(search, &mut status) != r::SUCCESS {
            return true;
        }
        if status == r::SEARCH_STATUS_COMPLETE {
            return true;
        }
        if status == r::SEARCH_STATUS_FEED_REQUIRED {
            if r::ghostty_search_feed(search) != r::SUCCESS {
                return true;
            }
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
        config: Option<&crate::config::config_syntax::RawConfig>,
        snapshot: Option<&[u8]>,
        mut options: SessionOptions,
        callbacks: SessionCallbacks,
    ) -> Result<Arc<Self>, String> {
        let mut initial_enquiry = Vec::new();
        let mut initial_color_format = crate::theme::color_report::SIXTEEN_BIT.to_owned();
        if let Some(cfg) = config {
            if let Some(enq) = cfg.get("enquiry-response") {
                initial_enquiry = enq.as_bytes().to_vec();
            }
            if let Some(fmt) = cfg.get("osc-color-report-format") {
                initial_color_format = crate::theme::color_report::normalize(fmt);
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
            let gate = Arc::new(CallbackGate::new(callbacks));
            let bridge = Arc::new(CallbackBridge::new(
                Arc::new(EventHub::new()),
                options.cols,
                options.rows,
                options.cell_w_px,
                options.cell_h_px,
                Arc::clone(&gate),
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
            let mut gesture: r::GhosttySelectionGesture = ptr::null_mut();
            let mut gesture_press: r::GhosttySelectionGestureEvent = ptr::null_mut();
            let mut gesture_release: r::GhosttySelectionGestureEvent = ptr::null_mut();
            let mut gesture_drag: r::GhosttySelectionGestureEvent = ptr::null_mut();
            let mut gesture_autoscroll: r::GhosttySelectionGestureEvent = ptr::null_mut();
            let mut gesture_deep_press: r::GhosttySelectionGestureEvent = ptr::null_mut();

            let ok = r::ghostty_render_state_new(ptr::null(), &mut render_state) == r::SUCCESS
                && !render_state.is_null()
                && r::ghostty_render_state_row_iterator_new(ptr::null(), &mut row_iter)
                    == r::SUCCESS
                && r::ghostty_render_state_row_cells_new(ptr::null(), &mut cells) == r::SUCCESS
                && r::ghostty_render_state_image_iterator_new(ptr::null(), &mut image_iter)
                    == r::SUCCESS
                && r::ghostty_key_encoder_new(ptr::null(), &mut key_encoder) == r::SUCCESS
                && r::ghostty_mouse_encoder_new(ptr::null(), &mut mouse_encoder) == r::SUCCESS
                && r::ghostty_mouse_event_new(ptr::null(), &mut mouse_event) == r::SUCCESS
                && r::ghostty_selection_gesture_new(ptr::null(), &mut gesture) == r::SUCCESS
                && !gesture.is_null()
                && r::ghostty_selection_gesture_event_new(
                    ptr::null(),
                    &mut gesture_press,
                    r::GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_PRESS,
                ) == r::SUCCESS
                && r::ghostty_selection_gesture_event_new(
                    ptr::null(),
                    &mut gesture_release,
                    r::GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_RELEASE,
                ) == r::SUCCESS
                && r::ghostty_selection_gesture_event_new(
                    ptr::null(),
                    &mut gesture_drag,
                    r::GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DRAG,
                ) == r::SUCCESS
                && r::ghostty_selection_gesture_event_new(
                    ptr::null(),
                    &mut gesture_autoscroll,
                    r::GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_AUTOSCROLL_TICK,
                ) == r::SUCCESS
                && r::ghostty_selection_gesture_event_new(
                    ptr::null(),
                    &mut gesture_deep_press,
                    r::GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DEEP_PRESS,
                ) == r::SUCCESS;

            if !ok {
                if !gesture_deep_press.is_null() {
                    r::ghostty_selection_gesture_event_free(gesture_deep_press);
                }
                if !gesture_autoscroll.is_null() {
                    r::ghostty_selection_gesture_event_free(gesture_autoscroll);
                }
                if !gesture_drag.is_null() {
                    r::ghostty_selection_gesture_event_free(gesture_drag);
                }
                if !gesture_release.is_null() {
                    r::ghostty_selection_gesture_event_free(gesture_release);
                }
                if !gesture_press.is_null() {
                    r::ghostty_selection_gesture_event_free(gesture_press);
                }
                if !gesture.is_null() {
                    r::ghostty_selection_gesture_free(gesture, term);
                }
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
            set_fn(r::OPT_RESET, bridge::on_reset as *const c_void);
            set_fn(
                r::OPT_PROGRESS_REPORT,
                bridge::on_progress as *const c_void,
            );
            set_fn(r::OPT_COLOR_SCHEME, bridge::on_color_scheme as *const c_void);
            set_fn(
                r::OPT_DEVICE_ATTRIBUTES,
                bridge::on_device_attributes as *const c_void,
            );
            set_fn(r::OPT_XTVERSION, bridge::on_xtversion as *const c_void);
            set_fn(r::OPT_RENDER_HOLD, bridge::on_render_hold as *const c_void);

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
                selection_gesture: gesture as usize,
                gesture_press: gesture_press as usize,
                gesture_release: gesture_release as usize,
                gesture_drag: gesture_drag as usize,
                gesture_autoscroll: gesture_autoscroll as usize,
                gesture_deep_press: gesture_deep_press as usize,
            };
            set_mouse_size(&vt_handles, options.cols, options.rows);

            bridge.set_enquiry(initial_enquiry);
            let session = Arc::new(SessionCore {
                bridge,
                events,
                gate,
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
                crate::terminal::restore_text::without_dividers(&String::from_utf8_lossy(vt_text));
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

    pub fn clear_callbacks(&self) -> bool {
        self.gate.clear()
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
        let filtered = crate::theme::color_report::apply(&replies, &format);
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
            inherit_cursor: false,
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

    pub fn send_key_full(
        &self,
        key: i32,
        mods: u32,
        action: u32,
        utf8: &[u8],
        unshifted_codepoint: u32,
        consumed_mods: u32,
    ) -> Result<(), String> {
        let encoded = unsafe {
            let vt = lock_mutex(&self.vt);
            r::ghostty_key_encoder_set_from_terminal(
                vt.key_encoder as r::GhosttyKeyEncoder,
                vt.term as r::GhosttyTerminal,
            );
            let option_as_alt: c_int = r::OPTION_AS_ALT_TRUE as c_int;
            r::ghostty_key_encoder_set(
                vt.key_encoder as r::GhosttyKeyEncoder,
                r::OPT_MACOS_OPTION_AS_ALT,
                &option_as_alt as *const c_int as *const c_void,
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
            r::ghostty_key_event_set_consumed_mods(event, consumed_mods as u16);
            r::ghostty_key_event_set_composing(event, false);
            r::ghostty_key_event_set_unshifted_codepoint(event, unshifted_codepoint);
            if !utf8.is_empty() {
                let string = r::GhosttyString {
                    ptr: utf8.as_ptr(),
                    len: utf8.len() as u64,
                };
                r::ghostty_key_event_set_utf8(event, string);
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

    pub fn encode_mouse_pixels(
        &self,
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
        any_button_pressed: bool,
    ) -> Option<Vec<u8>> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let encoder = vt.mouse_encoder as r::GhosttyMouseEncoder;
            let event = vt.mouse_event as r::GhosttyMouseEvent;
            r::ghostty_mouse_encoder_set_from_terminal(encoder, vt.term as r::GhosttyTerminal);
            let size = r::GhosttyMouseEncoderSize {
                size: std::mem::size_of::<r::GhosttyMouseEncoderSize>() as u64,
                screen_width: screen_width.max(1),
                screen_height: screen_height.max(1),
                cell_width: cell_width.max(1),
                cell_height: cell_height.max(1),
                padding_top,
                padding_bottom,
                padding_right,
                padding_left,
            };
            r::ghostty_mouse_encoder_set(
                encoder,
                r::MOUSE_ENCODER_OPT_SIZE,
                &size as *const r::GhosttyMouseEncoderSize as *const c_void,
            );
            let any_button = any_button_pressed;
            r::ghostty_mouse_encoder_set(
                encoder,
                r::MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED,
                &any_button as *const bool as *const c_void,
            );
            let track_last = true;
            r::ghostty_mouse_encoder_set(
                encoder,
                r::MOUSE_ENCODER_OPT_TRACK_LAST_CELL,
                &track_last as *const bool as *const c_void,
            );
            r::ghostty_mouse_event_set_action(event, action);
            if button > 0 {
                r::ghostty_mouse_event_set_button(event, button);
            } else {
                r::ghostty_mouse_event_clear_button(event);
            }
            r::ghostty_mouse_event_set_mods(event, mods as u16);
            r::ghostty_mouse_event_set_position(
                event,
                r::GhosttyMousePosition {
                    x: position_x,
                    y: position_y,
                },
            );
            let mut buf = [0u8; 64];
            let mut written = 0usize;
            let result = r::ghostty_mouse_encoder_encode(
                encoder,
                event,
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

    fn commit_selection_locked(&self, term: r::GhosttyTerminal, selection: r::GhosttySelection) -> bool {
        let value = selection;
        let ok = unsafe {
            r::ghostty_terminal_set(
                term,
                r::OPT_SELECTION,
                &value as *const r::GhosttySelection as *const c_void,
            ) == r::SUCCESS
        };
        if ok {
            let rev = self.bump_revision(true);
            self.gate.wake(rev);
        }
        ok
    }

    fn viewport_grid_ref(term: r::GhosttyTerminal, col: u16, row: u32) -> Option<r::GhosttyGridRef> {
        let point = r::GhosttyPoint {
            tag: r::POINT_VIEWPORT,
            value: r::GhosttyPointValue {
                coordinate: r::GhosttyPointCoordinate { x: col, y: row },
            },
        };
        let mut grid_ref = r::GhosttyGridRef::default();
        if unsafe { r::ghostty_terminal_grid_ref(term, point, &mut grid_ref) } == r::SUCCESS {
            Some(grid_ref)
        } else {
            None
        }
    }

    fn screen_point_from_ref(term: r::GhosttyTerminal, grid_ref: r::GhosttyGridRef) -> Option<r::GhosttyPointCoordinate> {
        let mut value = grid_ref;
        let mut point = r::GhosttyPointCoordinate::default();
        if unsafe {
            r::ghostty_terminal_point_from_grid_ref(
                term,
                &mut value,
                r::POINT_SCREEN,
                &mut point,
            )
        } == r::SUCCESS
        {
            Some(point)
        } else {
            None
        }
    }

    fn select_word_between_locked(
        term: r::GhosttyTerminal,
        start: r::GhosttyGridRef,
        end: r::GhosttyGridRef,
        boundaries: &[u32],
    ) -> Option<r::GhosttySelection> {
        let opts = r::GhosttyTerminalSelectWordBetweenOptions {
            size: std::mem::size_of::<r::GhosttyTerminalSelectWordBetweenOptions>() as u64,
            start,
            end,
            boundary_codepoints: if boundaries.is_empty() {
                ptr::null()
            } else {
                boundaries.as_ptr()
            },
            boundary_codepoints_len: boundaries.len() as u64,
        };
        let mut selection = r::GhosttySelection::default();
        let result = unsafe {
            r::ghostty_terminal_select_word_between(term, &opts, &mut selection)
        };
        if result == r::SUCCESS {
            Some(selection)
        } else {
            None
        }
    }

    pub fn set_selection_rect(
        &self,
        sx: u16,
        sy: u16,
        ex: u16,
        ey: u16,
        rectangle: bool,
    ) -> bool {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let Some(start) = Self::viewport_grid_ref(term, sx, sy as u32) else {
            return false;
        };
        let Some(end) = Self::viewport_grid_ref(term, ex, ey as u32) else {
            return false;
        };
        self.commit_selection_locked(
            term,
            r::GhosttySelection {
                start,
                end,
                rectangle,
            },
        )
    }

    pub fn set_selection_screen_rect(
        &self,
        sx: u16,
        sy: u32,
        ex: u16,
        ey: u32,
        rectangle: bool,
    ) -> bool {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let make_point = |x: u16, y: u32| r::GhosttyPoint {
            tag: r::POINT_SCREEN,
            value: r::GhosttyPointValue {
                coordinate: r::GhosttyPointCoordinate { x, y },
            },
        };
        let mut start = r::GhosttyGridRef::default();
        let mut end = r::GhosttyGridRef::default();
        if unsafe {
            r::ghostty_terminal_grid_ref(term, make_point(sx, sy), &mut start) != r::SUCCESS
                || r::ghostty_terminal_grid_ref(term, make_point(ex, ey), &mut end) != r::SUCCESS
        } {
            return false;
        }
        self.commit_selection_locked(
            term,
            r::GhosttySelection {
                start,
                end,
                rectangle,
            },
        )
    }

    pub fn select_word(&self, col: u16, row: u32, boundaries: &[u32]) -> bool {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let Some(grid_ref) = Self::viewport_grid_ref(term, col, row) else {
            return false;
        };
        let opts = r::GhosttyTerminalSelectWordOptions {
            size: std::mem::size_of::<r::GhosttyTerminalSelectWordOptions>() as u64,
            ref_: grid_ref,
            boundary_codepoints: if boundaries.is_empty() {
                ptr::null()
            } else {
                boundaries.as_ptr()
            },
            boundary_codepoints_len: boundaries.len() as u64,
        };
        let mut selection = r::GhosttySelection::default();
        if unsafe { r::ghostty_terminal_select_word(term, &opts, &mut selection) } != r::SUCCESS {
            return false;
        }
        self.commit_selection_locked(term, selection)
    }

    pub fn select_word_between(
        &self,
        start_col: u16,
        start_row: u32,
        end_col: u16,
        end_row: u32,
        boundaries: &[u32],
    ) -> bool {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let Some(start) = Self::viewport_grid_ref(term, start_col, start_row) else {
            return false;
        };
        let Some(end) = Self::viewport_grid_ref(term, end_col, end_row) else {
            return false;
        };
        let Some(selection) = Self::select_word_between_locked(term, start, end, boundaries) else {
            return false;
        };
        self.commit_selection_locked(term, selection)
    }

    pub fn select_words_between(
        &self,
        start_col: u16,
        start_row: u32,
        end_col: u16,
        end_row: u32,
        boundaries: &[u32],
    ) -> bool {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let Some(start_ref) = Self::viewport_grid_ref(term, start_col, start_row) else {
            return false;
        };
        let Some(end_ref) = Self::viewport_grid_ref(term, end_col, end_row) else {
            return false;
        };
        let Some(start_pt) = Self::screen_point_from_ref(term, start_ref) else {
            return false;
        };
        let Some(end_pt) = Self::screen_point_from_ref(term, end_ref) else {
            return false;
        };
        let Some(word_start) = Self::select_word_between_locked(term, start_ref, end_ref, boundaries)
        else {
            return false;
        };
        let Some(word_current) = Self::select_word_between_locked(term, end_ref, start_ref, boundaries)
        else {
            return false;
        };
        let drag_before_start =
            end_pt.y < start_pt.y || (end_pt.y == start_pt.y && end_pt.x < start_pt.x);
        let selection = if drag_before_start {
            r::GhosttySelection {
                start: word_current.start,
                end: word_start.end,
                rectangle: false,
            }
        } else {
            r::GhosttySelection {
                start: word_start.start,
                end: word_current.end,
                rectangle: false,
            }
        };
        self.commit_selection_locked(term, selection)
    }

    pub fn select_line(&self, row: u16, col: u16, semantic_prompt_boundary: bool) -> bool {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let Some(grid_ref) = Self::viewport_grid_ref(term, col, row as u32) else {
            return false;
        };
        let opts = r::GhosttyTerminalSelectLineOptions {
            size: std::mem::size_of::<r::GhosttyTerminalSelectLineOptions>() as u64,
            ref_: grid_ref,
            whitespace: ptr::null(),
            whitespace_len: 0,
            semantic_prompt_boundary,
        };
        let mut selection = r::GhosttySelection::default();
        if unsafe { r::ghostty_terminal_select_line(term, &opts, &mut selection) } != r::SUCCESS {
            return false;
        }
        self.commit_selection_locked(term, selection)
    }

    pub fn select_all(&self) -> bool {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let mut selection = r::GhosttySelection::default();
        if unsafe { r::ghostty_terminal_select_all(term, &mut selection) } != r::SUCCESS {
            return false;
        }
        self.commit_selection_locked(term, selection)
    }

    pub fn select_output(&self, col: u16, row: u32) -> bool {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let Some(mut grid_ref) = Self::viewport_grid_ref(term, col, row) else {
            return false;
        };
        let mut selection = r::GhosttySelection::default();
        if unsafe { r::ghostty_terminal_select_output(term, &mut grid_ref, &mut selection) }
            != r::SUCCESS
        {
            return false;
        }
        self.commit_selection_locked(term, selection)
    }

    pub fn adjust_selection(&self, adjustment: i32) -> bool {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let mut selection = r::GhosttySelection::default();
            let has = r::ghostty_terminal_get(
                term,
                r::TDATA_SELECTION,
                &mut selection as *mut r::RawSelection as *mut c_void,
            ) == r::SUCCESS;
            if !has {
                let mut cursor_x: u16 = 0;
                let mut cursor_y: u16 = 0;
                let _ = r::ghostty_terminal_get(term, r::TDATA_CURSOR_X, &mut cursor_x as *mut u16 as *mut c_void);
                let _ = r::ghostty_terminal_get(term, r::TDATA_CURSOR_Y, &mut cursor_y as *mut u16 as *mut c_void);
                let Some(grid_ref) = Self::viewport_grid_ref(term, cursor_x, cursor_y as u32)
                else {
                    return false;
                };
                let fresh = r::GhosttySelection {
                    start: grid_ref,
                    end: grid_ref,
                    rectangle: false,
                };
                if r::ghostty_terminal_set(
                    term,
                    r::OPT_SELECTION,
                    &fresh as *const r::GhosttySelection as *const c_void,
                ) != r::SUCCESS
                {
                    return false;
                }
                if r::ghostty_terminal_get(
                    term,
                    r::TDATA_SELECTION,
                    &mut selection as *mut r::RawSelection as *mut c_void,
                ) != r::SUCCESS
                {
                    return false;
                }
            }
            if r::ghostty_terminal_selection_adjust(term, &mut selection, adjustment)
                != r::SUCCESS
            {
                return false;
            }
            self.commit_selection_locked(term, selection)
        }
    }

    pub fn selection_viewport_range(&self, cols: u16, rows: u16) -> (u32, u32) {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let mut selection = r::GhosttySelection::default();
            if r::ghostty_terminal_get(
                term,
                r::TDATA_SELECTION,
                &mut selection as *mut r::RawSelection as *mut c_void,
            ) != r::SUCCESS
            {
                return (0, 0);
            }
            let mut ordered = r::GhosttySelection::default();
            if r::ghostty_terminal_selection_ordered(
                term,
                &selection,
                r::GHOSTTY_SELECTION_ORDER_FORWARD,
                &mut ordered,
            ) != r::SUCCESS
            {
                return (0, 0);
            }
            let cols_i = cols as i64;
            let rows_i = rows as i64;
            if cols == 0 || rows == 0 {
                return (0, 0);
            }
            let max_index = (rows_i * cols_i - 1).max(0);
            let mut start_pt = r::GhosttyPointCoordinate::default();
            let mut end_pt = r::GhosttyPointCoordinate::default();
            let start_ok = r::ghostty_terminal_point_from_grid_ref(
                term,
                &mut ordered.start,
                r::POINT_VIEWPORT,
                &mut start_pt,
            ) == r::SUCCESS;
            let end_ok = r::ghostty_terminal_point_from_grid_ref(
                term,
                &mut ordered.end,
                r::POINT_VIEWPORT,
                &mut end_pt,
            ) == r::SUCCESS;
            let linear = |x: u16, y: u32| -> i64 {
                (y as i64 * cols_i + x as i64).clamp(0, max_index)
            };
            if start_ok && end_ok {
                let start = linear(start_pt.x, start_pt.y);
                let end = linear(end_pt.x, end_pt.y);
                if end < start {
                    (start.max(0) as u32, 0)
                } else {
                    (start.max(0) as u32, (end - start + 1) as u32)
                }
            } else if start_ok {
                let start = linear(start_pt.x, start_pt.y);
                if max_index < start {
                    (start as u32, 0)
                } else {
                    (start as u32, (max_index - start + 1) as u32)
                }
            } else if end_ok {
                let end = linear(end_pt.x, end_pt.y);
                (0, (end + 1).max(0) as u32)
            } else {
                let corners = [(0u16, 0u32), ((cols - 1) as u16, (rows - 1) as u32)];
                for (x, y) in corners {
                    let pt = r::GhosttyPoint {
                        tag: r::POINT_VIEWPORT,
                        value: r::GhosttyPointValue {
                            coordinate: r::GhosttyPointCoordinate { x, y },
                        },
                    };
                    let mut inside = false;
                    if r::ghostty_terminal_selection_contains(term, &selection, pt, &mut inside)
                        == r::SUCCESS
                        && inside
                    {
                        return (0, rows as u32 * cols as u32);
                    }
                }
                (0, 0)
            }
        }
    }

    pub fn selection_top_left_viewport_cell(&self) -> Option<(u16, u32)> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let mut selection = r::GhosttySelection::default();
            if r::ghostty_terminal_get(
                term,
                r::TDATA_SELECTION,
                &mut selection as *mut r::RawSelection as *mut c_void,
            ) != r::SUCCESS
            {
                return None;
            }
            let mut ordered = r::GhosttySelection::default();
            if r::ghostty_terminal_selection_ordered(
                term,
                &selection,
                r::GHOSTTY_SELECTION_ORDER_FORWARD,
                &mut ordered,
            ) != r::SUCCESS
            {
                return None;
            }
            let mut point = r::GhosttyPointCoordinate::default();
            if r::ghostty_terminal_point_from_grid_ref(
                term,
                &mut ordered.start,
                r::POINT_VIEWPORT,
                &mut point,
            ) == r::SUCCESS
            {
                return Some((point.x, point.y));
            }
            let origin = r::GhosttyPoint {
                tag: r::POINT_VIEWPORT,
                value: r::GhosttyPointValue {
                    coordinate: r::GhosttyPointCoordinate { x: 0, y: 0 },
                },
            };
            let mut inside = false;
            if r::ghostty_terminal_selection_contains(term, &selection, origin, &mut inside)
                == r::SUCCESS
                && inside
            {
                return Some((0, 0));
            }
            Some((0, 0))
        }
    }

    pub fn scroll_to_selection(&self) {
        let row = unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let mut selection = r::GhosttySelection::default();
            if r::ghostty_terminal_get(
                term,
                r::TDATA_SELECTION,
                &mut selection as *mut r::RawSelection as *mut c_void,
            ) != r::SUCCESS
            {
                return;
            }
            let mut ordered = r::GhosttySelection::default();
            if r::ghostty_terminal_selection_ordered(
                term,
                &selection,
                r::GHOSTTY_SELECTION_ORDER_FORWARD,
                &mut ordered,
            ) != r::SUCCESS
            {
                return;
            }
            let mut point = r::GhosttyPointCoordinate::default();
            if r::ghostty_terminal_point_from_grid_ref(
                term,
                &mut ordered.start,
                r::POINT_SCREEN,
                &mut point,
            ) != r::SUCCESS
            {
                return;
            }
            point.y
        };
        self.scroll_to(row as u64);
    }

    fn clear_selection_locked(&self, term: r::GhosttyTerminal) {
        unsafe {
            r::ghostty_terminal_set(term, r::OPT_SELECTION, ptr::null());
        }
        let rev = self.bump_revision(true);
        self.gate.wake(rev);
    }

    fn has_selection_locked(term: r::GhosttyTerminal) -> bool {
        let mut selection = r::GhosttySelection::default();
        unsafe {
            r::ghostty_terminal_get(
                term,
                r::TDATA_SELECTION,
                &mut selection as *mut r::RawSelection as *mut c_void,
            ) == r::SUCCESS
        }
    }

    fn gesture_outcome_locked(
        term: r::GhosttyTerminal,
        gesture: r::GhosttySelectionGesture,
    ) -> SelectionGestureOutcome {
        let mut outcome = SelectionGestureOutcome::default();
        unsafe {
            let mut click_count: u8 = 0;
            if r::ghostty_selection_gesture_get(
                gesture,
                term,
                r::GHOSTTY_SELECTION_GESTURE_DATA_CLICK_COUNT,
                &mut click_count as *mut u8 as *mut c_void,
            ) == r::SUCCESS
            {
                outcome.click_count = click_count as i32;
            }
            let mut dragged = false;
            if r::ghostty_selection_gesture_get(
                gesture,
                term,
                r::GHOSTTY_SELECTION_GESTURE_DATA_DRAGGED,
                &mut dragged as *mut bool as *mut c_void,
            ) == r::SUCCESS
            {
                outcome.dragged = dragged;
            }
            let mut autoscroll: c_int = r::GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE;
            if r::ghostty_selection_gesture_get(
                gesture,
                term,
                r::GHOSTTY_SELECTION_GESTURE_DATA_AUTOSCROLL,
                &mut autoscroll as *mut c_int as *mut c_void,
            ) == r::SUCCESS
            {
                outcome.autoscroll = autoscroll;
            }
            let mut behavior: c_int = r::GHOSTTY_SELECTION_GESTURE_BEHAVIOR_CELL;
            if r::ghostty_selection_gesture_get(
                gesture,
                term,
                r::GHOSTTY_SELECTION_GESTURE_DATA_BEHAVIOR,
                &mut behavior as *mut c_int as *mut c_void,
            ) == r::SUCCESS
            {
                outcome.behavior = behavior;
            }
        }
        outcome
    }

    fn gesture_set_word_boundaries(
        event: r::GhosttySelectionGestureEvent,
        boundaries: &[u32],
    ) -> c_int {
        if boundaries.is_empty() {
            unsafe {
                r::ghostty_selection_gesture_event_set(
                    event,
                    r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_WORD_BOUNDARY_CODEPOINTS,
                    ptr::null(),
                )
            }
        } else {
            let codepoints = r::GhosttyCodepoints {
                ptr: boundaries.as_ptr(),
                len: boundaries.len() as u64,
            };
            unsafe {
                r::ghostty_selection_gesture_event_set(
                    event,
                    r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_WORD_BOUNDARY_CODEPOINTS,
                    &codepoints as *const r::GhosttyCodepoints as *const c_void,
                )
            }
        }
    }

    fn gesture_geometry(
        columns: u32,
        cell_width: u32,
        padding_left: u32,
        screen_height: u32,
    ) -> r::GhosttySelectionGestureGeometry {
        r::GhosttySelectionGestureGeometry {
            columns,
            cell_width: cell_width.max(1),
            padding_left,
            screen_height: screen_height.max(1),
        }
    }

    #[allow(clippy::too_many_arguments)]
    fn gesture_viewport_cell(
        x: f64,
        y: f64,
        columns: u32,
        rows: u32,
        cell_width: u32,
        cell_height: u32,
        padding_left: u32,
        padding_top: u32,
    ) -> (u16, u32) {
        let safe_x = if x.is_finite() { x } else { 0.0 };
        let safe_y = if y.is_finite() { y } else { 0.0 };
        let cell_w = cell_width.max(1) as f64;
        let cell_h = cell_height.max(1) as f64;
        let grid_x = (safe_x - padding_left as f64).max(0.0) / cell_w;
        let grid_y = (safe_y - padding_top as f64).max(0.0) / cell_h;
        let max_col = columns.saturating_sub(1) as f64;
        let max_row = rows.saturating_sub(1) as f64;
        (
            grid_x.floor().min(max_col).max(0.0) as u16,
            grid_y.floor().min(max_row).max(0.0) as u32,
        )
    }

    #[allow(clippy::too_many_arguments)]
    pub fn selection_gesture_press(
        &self,
        position_x: f64,
        position_y: f64,
        time_ns: u64,
        ctrl_or_super: bool,
        columns: u32,
        rows: u32,
        cell_width: u32,
        cell_height: u32,
        padding_left: u32,
        padding_top: u32,
        screen_height: u32,
        repeat_interval_ns: u64,
        boundaries: &[u32],
    ) -> SelectionGestureOutcome {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let gesture = vt.selection_gesture as r::GhosttySelectionGesture;
        let event = vt.gesture_press as r::GhosttySelectionGestureEvent;
        if gesture.is_null() || event.is_null() {
            return SelectionGestureOutcome::default();
        }
        let (col, row) = Self::gesture_viewport_cell(
            position_x,
            position_y,
            columns,
            rows,
            cell_width,
            cell_height,
            padding_left,
            padding_top,
        );
        let Some(mut grid_ref) = Self::viewport_grid_ref(term, col, row) else {
            return Self::gesture_outcome_locked(term, gesture);
        };
        unsafe {
            if r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF,
                &mut grid_ref as *mut r::GhosttyGridRef as *const c_void,
            ) != r::SUCCESS
            {
                return Self::gesture_outcome_locked(term, gesture);
            }
            let position = r::GhosttySurfacePosition {
                x: position_x,
                y: position_y,
            };
            r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION,
                &position as *const r::GhosttySurfacePosition as *const c_void,
            );
            let time = time_ns;
            r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_TIME_NS,
                &time as *const u64 as *const c_void,
            );
            let interval = repeat_interval_ns;
            r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_INTERVAL_NS,
                &interval as *const u64 as *const c_void,
            );
            let distance = cell_width.max(1) as f64;
            r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_DISTANCE,
                &distance as *const f64 as *const c_void,
            );
            Self::gesture_set_word_boundaries(event, boundaries);
            let behaviors = r::GhosttySelectionGestureBehaviors {
                single_click: r::GHOSTTY_SELECTION_GESTURE_BEHAVIOR_CELL,
                double_click: r::GHOSTTY_SELECTION_GESTURE_BEHAVIOR_WORD,
                triple_click: if ctrl_or_super {
                    r::GHOSTTY_SELECTION_GESTURE_BEHAVIOR_OUTPUT
                } else {
                    r::GHOSTTY_SELECTION_GESTURE_BEHAVIOR_LINE
                },
            };
            r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_BEHAVIORS,
                &behaviors as *const r::GhosttySelectionGestureBehaviors as *const c_void,
            );
            let mut selection = r::GhosttySelection::default();
            let result =
                r::ghostty_selection_gesture_event(gesture, term, event, &mut selection);
            let mut outcome = Self::gesture_outcome_locked(term, gesture);
            if result == r::SUCCESS {
                outcome.produced_selection = self.commit_selection_locked(term, selection);
            } else if result == r::NO_VALUE {
                if outcome.click_count == 1 && Self::has_selection_locked(term) {
                    self.clear_selection_locked(term);
                    outcome.cleared_selection = true;
                }
            }
            outcome
        }
    }

    #[allow(clippy::too_many_arguments)]
    pub fn selection_gesture_drag(
        &self,
        position_x: f64,
        position_y: f64,
        rectangle: bool,
        columns: u32,
        rows: u32,
        cell_width: u32,
        cell_height: u32,
        padding_left: u32,
        padding_top: u32,
        screen_height: u32,
        boundaries: &[u32],
    ) -> SelectionGestureOutcome {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let gesture = vt.selection_gesture as r::GhosttySelectionGesture;
        let event = vt.gesture_drag as r::GhosttySelectionGestureEvent;
        if gesture.is_null() || event.is_null() {
            return SelectionGestureOutcome::default();
        }
        let mut outcome = Self::gesture_outcome_locked(term, gesture);
        if outcome.click_count <= 0 {
            return outcome;
        }
        let (col, row) = Self::gesture_viewport_cell(
            position_x,
            position_y,
            columns,
            rows,
            cell_width,
            cell_height,
            padding_left,
            padding_top,
        );
        let Some(mut grid_ref) = Self::viewport_grid_ref(term, col, row) else {
            return outcome;
        };
        let geometry = Self::gesture_geometry(columns, cell_width, padding_left, screen_height);
        unsafe {
            if r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF,
                &mut grid_ref as *mut r::GhosttyGridRef as *const c_void,
            ) != r::SUCCESS
            {
                return outcome;
            }
            let position = r::GhosttySurfacePosition {
                x: position_x,
                y: position_y,
            };
            r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION,
                &position as *const r::GhosttySurfacePosition as *const c_void,
            );
            let is_rectangle = rectangle;
            r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_RECTANGLE,
                &is_rectangle as *const bool as *const c_void,
            );
            Self::gesture_set_word_boundaries(event, boundaries);
            if r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY,
                &geometry as *const r::GhosttySelectionGestureGeometry as *const c_void,
            ) != r::SUCCESS
            {
                return outcome;
            }
            let mut selection = r::GhosttySelection::default();
            let result =
                r::ghostty_selection_gesture_event(gesture, term, event, &mut selection);
            outcome = Self::gesture_outcome_locked(term, gesture);
            if result == r::SUCCESS {
                outcome.produced_selection = self.commit_selection_locked(term, selection);
            } else if result == r::NO_VALUE && outcome.click_count > 0 {
                self.clear_selection_locked(term);
                outcome.cleared_selection = true;
            }
            outcome
        }
    }

    #[allow(clippy::too_many_arguments)]
    pub fn selection_gesture_autoscroll_tick(
        &self,
        position_x: f64,
        position_y: f64,
        rectangle: bool,
        columns: u32,
        rows: u32,
        cell_width: u32,
        cell_height: u32,
        padding_left: u32,
        padding_top: u32,
        screen_height: u32,
        boundaries: &[u32],
    ) -> SelectionGestureOutcome {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let gesture = vt.selection_gesture as r::GhosttySelectionGesture;
        let event = vt.gesture_autoscroll as r::GhosttySelectionGestureEvent;
        if gesture.is_null() || event.is_null() {
            return SelectionGestureOutcome::default();
        }
        let mut outcome = Self::gesture_outcome_locked(term, gesture);
        if outcome.click_count <= 0 {
            outcome.autoscroll = r::GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE;
            return outcome;
        }
        let (col, row) = Self::gesture_viewport_cell(
            position_x,
            position_y,
            columns,
            rows,
            cell_width,
            cell_height,
            padding_left,
            padding_top,
        );
        let viewport = r::GhosttyPointCoordinate { x: col, y: row };
        let geometry = Self::gesture_geometry(columns, cell_width, padding_left, screen_height);
        unsafe {
            if r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_VIEWPORT,
                &viewport as *const r::GhosttyPointCoordinate as *const c_void,
            ) != r::SUCCESS
            {
                return outcome;
            }
            let position = r::GhosttySurfacePosition {
                x: position_x,
                y: position_y,
            };
            r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION,
                &position as *const r::GhosttySurfacePosition as *const c_void,
            );
            let is_rectangle = rectangle;
            r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_RECTANGLE,
                &is_rectangle as *const bool as *const c_void,
            );
            Self::gesture_set_word_boundaries(event, boundaries);
            if r::ghostty_selection_gesture_event_set(
                event,
                r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY,
                &geometry as *const r::GhosttySelectionGestureGeometry as *const c_void,
            ) != r::SUCCESS
            {
                return outcome;
            }
            let mut selection = r::GhosttySelection::default();
            let result =
                r::ghostty_selection_gesture_event(gesture, term, event, &mut selection);
            outcome = Self::gesture_outcome_locked(term, gesture);
            if result == r::SUCCESS {
                outcome.produced_selection = self.commit_selection_locked(term, selection);
            } else if result == r::NO_VALUE {
                if outcome.click_count == 0 {
                    outcome.autoscroll = r::GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE;
                } else if outcome.autoscroll != r::GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE {
                    self.clear_selection_locked(term);
                    outcome.cleared_selection = true;
                }
            }
            outcome
        }
    }

    #[allow(clippy::too_many_arguments)]
    pub fn selection_gesture_release(
        &self,
        has_position: bool,
        position_x: f64,
        position_y: f64,
        columns: u32,
        rows: u32,
        cell_width: u32,
        cell_height: u32,
        padding_left: u32,
        padding_top: u32,
        screen_height: u32,
    ) -> SelectionGestureOutcome {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let gesture = vt.selection_gesture as r::GhosttySelectionGesture;
        let event = vt.gesture_release as r::GhosttySelectionGestureEvent;
        if gesture.is_null() || event.is_null() {
            return SelectionGestureOutcome::default();
        }
        unsafe {
            if has_position {
                let (col, row) = Self::gesture_viewport_cell(
                    position_x,
                    position_y,
                    columns,
                    rows,
                    cell_width,
                    cell_height,
                    padding_left,
                    padding_top,
                );
                if let Some(mut grid_ref) = Self::viewport_grid_ref(term, col, row) {
                    r::ghostty_selection_gesture_event_set(
                        event,
                        r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF,
                        &mut grid_ref as *mut r::GhosttyGridRef as *const c_void,
                    );
                } else {
                    r::ghostty_selection_gesture_event_set(
                        event,
                        r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF,
                        ptr::null(),
                    );
                }
            } else {
                r::ghostty_selection_gesture_event_set(
                    event,
                    r::GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF,
                    ptr::null(),
                );
            }
            r::ghostty_selection_gesture_event(gesture, term, event, ptr::null_mut());
            Self::gesture_outcome_locked(term, gesture)
        }
    }

    pub fn selection_gesture_deep_press(
        &self,
        boundaries: &[u32],
    ) -> SelectionGestureOutcome {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let gesture = vt.selection_gesture as r::GhosttySelectionGesture;
        let event = vt.gesture_deep_press as r::GhosttySelectionGestureEvent;
        if gesture.is_null() || event.is_null() {
            return SelectionGestureOutcome::default();
        }
        Self::gesture_set_word_boundaries(event, boundaries);
        unsafe {
            let mut selection = r::GhosttySelection::default();
            let result =
                r::ghostty_selection_gesture_event(gesture, term, event, &mut selection);
            let mut outcome = Self::gesture_outcome_locked(term, gesture);
            if result == r::SUCCESS {
                outcome.produced_selection = self.commit_selection_locked(term, selection);
            }
            outcome
        }
    }

    pub fn selection_gesture_reset(&self) {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let gesture = vt.selection_gesture as r::GhosttySelectionGesture;
        if !gesture.is_null() {
            unsafe { r::ghostty_selection_gesture_reset(gesture, term) };
        }
    }

    pub fn selection_gesture_state(&self) -> SelectionGestureOutcome {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let gesture = vt.selection_gesture as r::GhosttySelectionGesture;
        if gesture.is_null() {
            SelectionGestureOutcome::default()
        } else {
            Self::gesture_outcome_locked(term, gesture)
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

    pub fn format_full(
        &self,
        emit_kind: u32,
        selection_only: bool,
        history_only: bool,
        trim: bool,
        unwrap: bool,
    ) -> Result<Vec<u8>, String> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let mut selection = r::GhosttySelection::default();
            let mut use_selection = false;
            if history_only {
                let mut active_screen: c_int = r::GHOSTTY_TERMINAL_SCREEN_PRIMARY;
                if r::ghostty_terminal_get(
                    term,
                    r::TDATA_ACTIVE_SCREEN,
                    &mut active_screen as *mut c_int as *mut c_void,
                ) == r::SUCCESS
                    && active_screen == r::GHOSTTY_TERMINAL_SCREEN_ALTERNATE
                {
                    return Ok(Vec::new());
                }
                let mut history_rows: usize = 0;
                if r::ghostty_terminal_get(
                    term,
                    r::TDATA_SCROLLBACK_ROWS,
                    &mut history_rows as *mut usize as *mut c_void,
                ) != r::SUCCESS
                    || history_rows == 0
                {
                    return Ok(Vec::new());
                }
                let cols = self
                    .bridge
                    .cols
                    .load(Ordering::Relaxed)
                    .max(1) as u16;
                let p1 = r::GhosttyPoint {
                    tag: r::POINT_HISTORY,
                    value: r::GhosttyPointValue {
                        coordinate: r::GhosttyPointCoordinate { x: 0, y: 0 },
                    },
                };
                let p2 = r::GhosttyPoint {
                    tag: r::POINT_HISTORY,
                    value: r::GhosttyPointValue {
                        coordinate: r::GhosttyPointCoordinate {
                            x: cols.saturating_sub(1),
                            y: (history_rows.saturating_sub(1)) as u32,
                        },
                    },
                };
                if r::ghostty_terminal_grid_ref(term, p1, &mut selection.start) != r::SUCCESS
                    || r::ghostty_terminal_grid_ref(term, p2, &mut selection.end) != r::SUCCESS
                {
                    return Ok(Vec::new());
                }
                selection.rectangle = false;
                use_selection = true;
            } else if selection_only {
                if r::ghostty_terminal_get(
                    term,
                    r::TDATA_SELECTION,
                    &mut selection as *mut r::RawSelection as *mut c_void,
                ) != r::SUCCESS
                {
                    return Ok(Vec::new());
                }
                use_selection = true;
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
            let unwrap_value = unwrap;
            r::ghostty_formatter_set(
                formatter,
                r::FMT_OPT_UNWRAP,
                &unwrap_value as *const bool as *const c_void,
            );
            let trim_value = trim;
            r::ghostty_formatter_set(
                formatter,
                r::FMT_OPT_TRIM,
                &trim_value as *const bool as *const c_void,
            );
            if use_selection {
                r::ghostty_formatter_set(
                    formatter,
                    r::FMT_OPT_SELECTION,
                    &selection as *const r::RawSelection as *const c_void,
                );
            } else {
                r::ghostty_formatter_set(formatter, r::FMT_OPT_SELECTION, ptr::null());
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
            let mut vt = lock_mutex(&self.vt);
            if needle.is_empty() {
                let old = vt.search as r::GhosttySearch;
                if !old.is_null() {
                    r::ghostty_search_free(old);
                }
                vt.search = 0;
                self.search_active.store(false, Ordering::Relaxed);
                return true;
            }
            if (vt.search as r::GhosttySearch).is_null() {
                let mut search: r::GhosttySearch = ptr::null_mut();
                if r::ghostty_search_new(ptr::null(), &mut search, vt.term as r::GhosttyTerminal)
                    != r::SUCCESS
                    || search.is_null()
                {
                    self.search_active.store(false, Ordering::Relaxed);
                    return false;
                }
                vt.search = search as usize;
            }
            let search = vt.search as r::GhosttySearch;
            let string = r::GhosttyString {
                ptr: needle.as_ptr(),
                len: needle.len() as u64,
            };
            let result = r::ghostty_search_set(
                search,
                r::SEARCH_OPT_NEEDLE,
                &string as *const r::GhosttyString as *const c_void,
            );
            self.search_active
                .store(true, Ordering::Relaxed);
            if result == r::SUCCESS {
                run_search_budget(search, 12);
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
            self.bridge.color_scheme.store(
                if color::perceived_luminance(Rgb::new(bg.r, bg.g, bg.b)) > 0.5 {
                    0
                } else {
                    1
                },
                Ordering::Relaxed,
            );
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
            } else {
                r::ghostty_terminal_set(
                    vt.term as r::GhosttyTerminal,
                    r::OPT_SCROLLBACK_MAX_BYTES,
                    ptr::null(),
                );
            }
            if max_lines > 0 {
                r::ghostty_terminal_set(
                    vt.term as r::GhosttyTerminal,
                    r::OPT_SCROLLBACK_MAX_LINES,
                    &max_lines as *const usize as *const c_void,
                );
            } else {
                r::ghostty_terminal_set(
                    vt.term as r::GhosttyTerminal,
                    r::OPT_SCROLLBACK_MAX_LINES,
                    ptr::null(),
                );
            }
        }
    }

    pub fn set_kitty_image_limit(&self, bytes: usize) {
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

    pub fn set_kitty_image_options(
        &self,
        storage_limit: u64,
        file_enabled: bool,
        temp_file_directory: Option<&str>,
        shared_memory_enabled: bool,
    ) {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            r::ghostty_terminal_set(
                term,
                r::OPT_KITTY_IMAGE_STORAGE_LIMIT,
                &storage_limit as *const u64 as *const c_void,
            );
            if storage_limit == 0 {
                r::ghostty_terminal_set(term, r::OPT_APC_MAX_BYTES_KITTY, ptr::null());
            } else {
                let apc = (storage_limit.saturating_add(1_048_576)) as usize;
                r::ghostty_terminal_set(
                    term,
                    r::OPT_APC_MAX_BYTES_KITTY,
                    &apc as *const usize as *const c_void,
                );
            }
            let allow_file = file_enabled;
            r::ghostty_terminal_set(
                term,
                r::OPT_KITTY_IMAGE_MEDIUM_FILE,
                &allow_file as *const bool as *const c_void,
            );
            match temp_file_directory {
                Some(dir) if !dir.is_empty() => {
                    let string = r::GhosttyString {
                        ptr: dir.as_ptr(),
                        len: dir.len() as u64,
                    };
                    r::ghostty_terminal_set(
                        term,
                        r::OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE,
                        &string as *const r::GhosttyString as *const c_void,
                    );
                }
                _ => {
                    r::ghostty_terminal_set(
                        term,
                        r::OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE,
                        ptr::null(),
                    );
                }
            }
            let allow_shm = shared_memory_enabled;
            r::ghostty_terminal_set(
                term,
                r::OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM,
                &allow_shm as *const bool as *const c_void,
            );
        }
    }

    pub fn set_mode_default(&self, mode: u16, value: bool) {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let config = r::GhosttyTerminalModeConfig { mode, value };
            r::ghostty_terminal_set(
                vt.term as r::GhosttyTerminal,
                r::OPT_MODE_DEFAULT,
                &config as *const r::GhosttyTerminalModeConfig as *const c_void,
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

    fn compute_selection_state(&self, cols: u16, rows: u16) -> (u64, Vec<bool>) {
        let mut selected_rows = vec![false; rows as usize];
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let mut selection = r::GhosttySelection::default();
            if r::ghostty_terminal_get(
                term,
                r::TDATA_SELECTION,
                &mut selection as *mut r::RawSelection as *mut c_void,
            ) != r::SUCCESS
            {
                return (0, selected_rows);
            }
            let bytes = std::slice::from_raw_parts(
                &selection as *const r::GhosttySelection as *const u8,
                std::mem::size_of::<r::GhosttySelection>(),
            );
            let hash = fnv1a64(bytes);
            let mut ordered = r::GhosttySelection::default();
            if r::ghostty_terminal_selection_ordered(
                term,
                &selection,
                r::SELECTION_ORDER_FORWARD,
                &mut ordered,
            ) != r::SUCCESS
            {
                return (hash, selected_rows);
            }
            let mut p_start = r::GhosttyPointCoordinate::default();
            let mut p_end = r::GhosttyPointCoordinate::default();
            let start_ok = r::ghostty_terminal_point_from_grid_ref(
                term,
                &ordered.start,
                r::POINT_VIEWPORT,
                &mut p_start,
            ) == r::SUCCESS;
            let end_ok = r::ghostty_terminal_point_from_grid_ref(
                term,
                &ordered.end,
                r::POINT_VIEWPORT,
                &mut p_end,
            ) == r::SUCCESS;
            if start_ok && end_ok && rows > 0 {
                let lo = p_start.y.min(p_end.y) as usize;
                let hi = p_start.y.max(p_end.y) as usize;
                for y in lo..=hi.min(rows as usize - 1) {
                    selected_rows[y] = true;
                }
                return (hash, selected_rows);
            }
            if cols == 0 || rows == 0 {
                return (hash, selected_rows);
            }
            let max_x = cols as u32 - 1;
            let raw_x = [
                0u32,
                max_x,
                ordered.start.x as u32,
                ordered.end.x as u32,
            ];
            let mut candidates: Vec<u16> = Vec::with_capacity(4);
            for x in raw_x {
                let clamped = x.min(max_x) as u16;
                if !candidates.contains(&clamped) {
                    candidates.push(clamped);
                }
            }
            for y in 0..rows {
                for x in &candidates {
                    let pt = r::GhosttyPoint {
                        tag: r::POINT_VIEWPORT,
                        value: r::GhosttyPointValue {
                            coordinate: r::GhosttyPointCoordinate { x: *x, y: y as u32 },
                        },
                    };
                    let mut contains = false;
                    if r::ghostty_terminal_selection_contains(
                        term,
                        &selection,
                        pt,
                        &mut contains,
                    ) == r::SUCCESS
                        && contains
                    {
                        selected_rows[y as usize] = true;
                        break;
                    }
                }
            }
            (hash, selected_rows)
        }
    }

    fn compute_search_highlights(
        &self,
        cols: u16,
        rows: u16,
    ) -> (std::collections::HashSet<u32>, std::collections::HashSet<u32>) {
        let mut all = std::collections::HashSet::new();
        let mut active = std::collections::HashSet::new();
        if cols == 0 || rows == 0 || !self.search_active.load(Ordering::Relaxed) {
            return (all, active);
        }
        unsafe fn mark_selection(
            term: r::GhosttyTerminal,
            selection: &r::GhosttySelection,
            cols: u16,
            rows: u16,
            target: &mut std::collections::HashSet<u32>,
        ) {
            let mut ordered = r::GhosttySelection::default();
            if r::ghostty_terminal_selection_ordered(
                term,
                selection,
                r::SELECTION_ORDER_FORWARD,
                &mut ordered,
            ) != r::SUCCESS
            {
                return;
            }
            let mut p_start = r::GhosttyPointCoordinate::default();
            let mut p_end = r::GhosttyPointCoordinate::default();
            if r::ghostty_terminal_point_from_grid_ref(
                term,
                &ordered.start,
                r::POINT_VIEWPORT,
                &mut p_start,
            ) != r::SUCCESS
                || r::ghostty_terminal_point_from_grid_ref(
                    term,
                    &ordered.end,
                    r::POINT_VIEWPORT,
                    &mut p_end,
                ) != r::SUCCESS
            {
                return;
            }
            let y0 = p_start.y as i64;
            let x0 = p_start.x as i64;
            let y1 = p_end.y as i64;
            let x1 = p_end.x as i64;
            let lo = y0.max(0);
            let hi = y1.min(rows as i64 - 1);
            if lo > hi {
                return;
            }
            for y in lo..=hi {
                let c_start = if y == y0 { x0 } else { 0 };
                let c_end = if y == y1 { x1 } else { cols as i64 - 1 };
                if c_start <= c_end {
                    for x in c_start..=c_end {
                        target.insert((y as u32) * 65536 + x as u32);
                    }
                }
            }
        }
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let search = vt.search as r::GhosttySearch;
            let mut query = r::GhosttySelectionBuffer {
                ptr: ptr::null_mut(),
                cap: 0,
                len: 0,
            };
            let qstatus = r::ghostty_search_get(
                search,
                r::SEARCH_DATA_VIEWPORT_MATCHES,
                &mut query as *mut r::GhosttySelectionBuffer as *mut c_void,
            );
            if (qstatus == r::SUCCESS || qstatus == r::OUT_OF_SPACE) && query.len > 0 {
                let count = query.len as usize;
                let mut storage = vec![r::GhosttySelection::default(); count];
                let mut fill = r::GhosttySelectionBuffer {
                    ptr: storage.as_mut_ptr(),
                    cap: storage.len() as u64,
                    len: 0,
                };
                if r::ghostty_search_get(
                    search,
                    r::SEARCH_DATA_VIEWPORT_MATCHES,
                    &mut fill as *mut r::GhosttySelectionBuffer as *mut c_void,
                ) == r::SUCCESS
                {
                    let n = (fill.len as usize).min(storage.len());
                    for sel in &storage[..n] {
                        mark_selection(term, sel, cols, rows, &mut all);
                    }
                }
            }
            let mut selected = r::GhosttySelection::default();
            if r::ghostty_search_get(
                search,
                r::SEARCH_DATA_SELECTED_MATCH,
                &mut selected as *mut r::GhosttySelection as *mut c_void,
            ) == r::SUCCESS
            {
                mark_selection(term, &selected, cols, rows, &mut active);
            }
        }
        (all, active)
    }

    pub fn set_selection_screen(&self, sx: u16, sy: u32, ex: u16, ey: u32) -> bool {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let a = r::GhosttyPoint {
                tag: r::POINT_SCREEN,
                value: r::GhosttyPointValue {
                    coordinate: r::GhosttyPointCoordinate { x: sx, y: sy },
                },
            };
            let b = r::GhosttyPoint {
                tag: r::POINT_SCREEN,
                value: r::GhosttyPointValue {
                    coordinate: r::GhosttyPointCoordinate { x: ex, y: ey },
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

    pub fn selection_screen_cells(&self) -> Option<(u16, u32, u16, u32)> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let mut selection = r::GhosttySelection::default();
            if r::ghostty_terminal_get(
                term,
                r::TDATA_SELECTION,
                &mut selection as *mut r::RawSelection as *mut c_void,
            ) != r::SUCCESS
            {
                return None;
            }
            let mut start = r::GhosttyPointCoordinate::default();
            let mut end = r::GhosttyPointCoordinate::default();
            if r::ghostty_terminal_point_from_grid_ref(
                term,
                &selection.start,
                r::POINT_SCREEN,
                &mut start,
            ) != r::SUCCESS
                || r::ghostty_terminal_point_from_grid_ref(
                    term,
                    &selection.end,
                    r::POINT_SCREEN,
                    &mut end,
                ) != r::SUCCESS
            {
                return None;
            }
            Some((start.x, start.y, end.x, end.y))
        }
    }

    pub fn cursor_cell(&self) -> Option<(u16, u16)> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let mut cx: u16 = 0;
            let mut cy: u16 = 0;
            if r::ghostty_terminal_get(
                term,
                r::TDATA_CURSOR_X,
                &mut cx as *mut u16 as *mut c_void,
            ) != r::SUCCESS
                || r::ghostty_terminal_get(
                    term,
                    r::TDATA_CURSOR_Y,
                    &mut cy as *mut u16 as *mut c_void,
                ) != r::SUCCESS
            {
                return None;
            }
            Some((cx, cy))
        }
    }

    pub fn kitty_keyboard_flags(&self) -> u32 {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut flags: u8 = 0;
            if r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                r::TDATA_KITTY_KEYBOARD_FLAGS,
                &mut flags as *mut u8 as *mut c_void,
            ) == r::SUCCESS
            {
                flags as u32
            } else {
                0
            }
        }
    }

    pub fn mouse_tracking_active(&self) -> bool {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let mut active = false;
            r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                r::TDATA_MOUSE_TRACKING,
                &mut active as *mut bool as *mut c_void,
            ) == r::SUCCESS
                && active
        }
    }

    pub fn search_tick(&self, budget_ms: i64) -> bool {
        unsafe {
            let vt = lock_mutex(&self.vt);
            run_search_budget(vt.search as r::GhosttySearch, budget_ms)
        }
    }

    pub fn set_xt_checksum(&self, report: bool, extension: u8) {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let value: u8 = if report { 1 } else { 0 };
            r::ghostty_terminal_set(
                vt.term as r::GhosttyTerminal,
                r::OPT_XT_CHECKSUM_REPORT,
                &value as *const u8 as *const c_void,
            );
            r::ghostty_terminal_set(
                vt.term as r::GhosttyTerminal,
                r::OPT_XT_CHECKSUM_EXTENSION,
                &extension as *const u8 as *const c_void,
            );
        }
    }

    pub fn set_clipboard_policies(&self, read_allowed: bool, write_allowed: bool, write_limit_bytes: u64) {
        self.bridge
            .clipboard_read_allowed
            .store(read_allowed, Ordering::Relaxed);
        self.bridge
            .clipboard_write_allowed
            .store(write_allowed, Ordering::Relaxed);
        unsafe {
            let vt = lock_mutex(&self.vt);
            r::ghostty_terminal_set(
                vt.term as r::GhosttyTerminal,
                r::OPT_CLIPBOARD_WRITE_MAX_BYTES,
                &write_limit_bytes as *const u64 as *const c_void,
            );
        }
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
            let cursor_style = if (0..=3).contains(&cursor_style_raw) {
                cursor_style_raw as u32
            } else {
                0
            };

            let (selection_hash, selected_rows) = self.compute_selection_state(cols, rows);
            let (search_all, search_active) = self.compute_search_highlights(cols, rows);
            let semantic_active = self
                .bridge
                .semantic_prompt_active
                .load(Ordering::Relaxed);
            let pending_prompt_mark = self
                .bridge
                .pending_prompt_row_mark
                .swap(false, Ordering::Relaxed);
            let cursor_prompt_row = if cursor_has_viewport {
                Some(cursor_y as i32)
            } else {
                None
            };
            let mut new_prompt_row_ids: Vec<u64> = Vec::new();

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
                let mut row_id_raw = r::GhosttyRenderStateRowId::default();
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
                    &mut row_id_raw as *mut r::GhosttyRenderStateRowId as *mut c_void,
                );
                let row_id = row_id_raw.bits[0]
                    .wrapping_mul(0x9E37_79B9_7F4A_7C15)
                    .wrapping_add(row_id_raw.bits[1]);
                let mut row_flags = 0u32;
                let mut raw_row: r::GhosttyRow = 0;
                if r::ghostty_render_state_row_get(
                    row_iter_ptr,
                    r::ROW_DATA_RAW,
                    &mut raw_row as *mut r::GhosttyRow as *mut c_void,
                ) == r::SUCCESS
                    && raw_row != 0
                {
                    let mut wrap = false;
                    let mut continuation = false;
                    r::ghostty_row_get(
                        raw_row,
                        r::ROW_GET_WRAP,
                        &mut wrap as *mut bool as *mut c_void,
                    );
                    r::ghostty_row_get(
                        raw_row,
                        r::ROW_GET_WRAP_CONTINUATION,
                        &mut continuation as *mut bool as *mut c_void,
                    );
                    if wrap {
                        row_flags |= ROW_WRAP;
                    }
                    if continuation {
                        row_flags |= ROW_WRAP_CONTINUATION;
                    }
                }
                if viewport_y >= 0
                    && (viewport_y as usize) < selected_rows.len()
                    && selected_rows[viewport_y as usize]
                {
                    row_flags |= ROW_SELECTED;
                }
                let cursor_marked = cursor_prompt_row == Some(viewport_y)
                    && (semantic_active
                        || (pending_prompt_mark && Some(viewport_y) == cursor_prompt_row));
                let known_prompt = {
                    let guard = self
                        .bridge
                        .prompt_row_ids
                        .lock()
                        .unwrap_or_else(|e| e.into_inner());
                    guard.contains(&row_id)
                };
                if known_prompt || cursor_marked {
                    row_flags |= ROW_PROMPT;
                    if !known_prompt {
                        new_prompt_row_ids.push(row_id);
                    }
                }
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
                        flags: row_flags,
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
                    let cell_key = (viewport_y.max(0) as u32) * 65536 + x as u32;
                    if search_all.contains(&cell_key) {
                        flags |= CELL_SEARCH_MATCH;
                    }
                    if search_active.contains(&cell_key) {
                        flags |= CELL_SEARCH_SELECTED;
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
                                r::CELL_WIDE_SPACER_HEAD => cell_width = 3,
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
                    flags: row_flags,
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
                    let mut placement_id = 0u32;
                    let mut kitty_kind: c_int = 0;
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
                        r::IMAGE_DATA_KITTY_PLACEMENT_ID,
                        &mut placement_id as *mut u32 as *mut c_void,
                    );
                    get(
                        r::IMAGE_DATA_KITTY_KIND,
                        &mut kitty_kind as *mut c_int as *mut c_void,
                    );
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
                        placement_id,
                        kitty_kind,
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
            let default_bg_u32 = pack_rgb(default_bg.r, default_bg.g, default_bg.b);
            let default_fg_u32 = pack_rgb(default_fg.r, default_fg.g, default_fg.b);
            let cursor_color_u32 = if cursor_has_color {
                pack_rgb(cursor_color.r, cursor_color.g, cursor_color.b)
            } else {
                default_fg_u32
            };

            if !new_prompt_row_ids.is_empty() {
                let mut guard = self
                    .bridge
                    .prompt_row_ids
                    .lock()
                    .unwrap_or_else(|e| e.into_inner());
                if guard.len() + new_prompt_row_ids.len() > 8192 {
                    guard.clear();
                }
                guard.extend(new_prompt_row_ids);
            }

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

    pub fn set_terminfo_name(&self, name: &str) {
        let vt = lock_mutex(&self.vt);
        let bytes = name.as_bytes();
        let value = r::GhosttyString {
            ptr: bytes.as_ptr(),
            len: bytes.len() as u64,
        };
        unsafe {
            r::ghostty_terminal_set(
                vt.term as r::GhosttyTerminal,
                r::OPT_TERMINFO_NAME,
                &value as *const r::GhosttyString as *const c_void,
            );
        }
    }

    pub fn set_xtversion(&self, bytes: &[u8]) {
        self.bridge.set_xtversion(bytes.to_vec());
    }

    fn query_size(&self, data: i32) -> Option<usize> {
        let vt = lock_mutex(&self.vt);
        let mut value: usize = 0;
        let ok = unsafe {
            r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                data as c_int,
                &mut value as *mut usize as *mut c_void,
            ) == r::SUCCESS
        };
        if ok { Some(value) } else { None }
    }

    fn query_bool(&self, data: i32) -> Option<bool> {
        let vt = lock_mutex(&self.vt);
        let mut value = false;
        let ok = unsafe {
            r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                data as c_int,
                &mut value as *mut bool as *mut c_void,
            ) == r::SUCCESS
        };
        if ok { Some(value) } else { None }
    }

    fn query_i32(&self, data: i32) -> Option<i32> {
        let vt = lock_mutex(&self.vt);
        let mut value: c_int = 0;
        let ok = unsafe {
            r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                data as c_int,
                &mut value as *mut c_int as *mut c_void,
            ) == r::SUCCESS
        };
        if ok { Some(value) } else { None }
    }

    pub fn scrollback_rows(&self) -> Option<usize> {
        self.query_size(r::TDATA_SCROLLBACK_ROWS as i32)
    }

    pub fn total_rows(&self) -> Option<usize> {
        self.query_size(r::TDATA_TOTAL_ROWS as i32)
    }

    pub fn scrollback_max_bytes(&self) -> Option<u64> {
        let value = self.query_size(r::TDATA_SCROLLBACK_MAX_BYTES as i32)?;
        if value == usize::MAX { None } else { Some(value as u64) }
    }

    pub fn scrollback_max_lines(&self) -> Option<u64> {
        let value = self.query_size(r::TDATA_SCROLLBACK_MAX_LINES as i32)?;
        if value == usize::MAX { None } else { Some(value as u64) }
    }

    pub fn clipboard_write_limit(&self) -> Option<u64> {
        let value = self.query_size(r::TDATA_CLIPBOARD_WRITE_MAX_BYTES as i32)?;
        Some(value as u64)
    }

    pub fn mouse_shape(&self) -> Option<i32> {
        self.query_i32(r::TDATA_MOUSE_SHAPE as i32)
    }

    pub fn active_screen(&self) -> Option<i32> {
        self.query_i32(r::TDATA_ACTIVE_SCREEN as i32)
    }

    pub fn cursor_at_prompt(&self) -> bool {
        self.query_bool(r::TDATA_CURSOR_AT_PROMPT as i32).unwrap_or(false)
    }

    pub fn memory_usage(&self) -> Option<r::GhosttyTerminalMemoryUsage> {
        let vt = lock_mutex(&self.vt);
        let mut usage = r::GhosttyTerminalMemoryUsage::default();
        usage.size = std::mem::size_of::<r::GhosttyTerminalMemoryUsage>() as u64;
        let ok = unsafe {
            r::ghostty_terminal_get(
                vt.term as r::GhosttyTerminal,
                r::TDATA_MEMORY_USAGE as c_int,
                &mut usage as *mut r::GhosttyTerminalMemoryUsage as *mut c_void,
            ) == r::SUCCESS
        };
        if ok { Some(usage) } else { None }
    }

    pub fn compression_activity_token(&self) -> Option<u64> {
        let vt = lock_mutex(&self.vt);
        let mut token: u64 = 0;
        let ok = unsafe {
            r::ghostty_terminal_compression_activity(
                vt.term as r::GhosttyTerminal,
                &mut token,
            ) == r::SUCCESS
        };
        if ok { Some(token) } else { None }
    }

    pub fn compress_scrollback(&self, mode: i32) -> (i32, i32) {
        let vt = lock_mutex(&self.vt);
        let mut result: c_int = r::GHOSTTY_TERMINAL_COMPRESSION_RESULT_UNSUPPORTED;
        let status = unsafe {
            r::ghostty_terminal_compress(vt.term as r::GhosttyTerminal, mode, &mut result)
        };
        (status, result)
    }

    pub fn kitty_image_options(&self) -> Option<(u64, bool, Vec<u8>, bool)> {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let mut storage_limit: u64 = 0;
        let mut file_enabled = false;
        let mut temp_dir = r::GhosttyString { ptr: ptr::null(), len: 0 };
        let mut shared = false;
        let ok = unsafe {
            r::ghostty_terminal_get(
                term,
                r::TDATA_KITTY_IMAGE_STORAGE_LIMIT as c_int,
                &mut storage_limit as *mut u64 as *mut c_void,
            ) == r::SUCCESS
                && r::ghostty_terminal_get(
                    term,
                    r::TDATA_KITTY_IMAGE_MEDIUM_FILE as c_int,
                    &mut file_enabled as *mut bool as *mut c_void,
                ) == r::SUCCESS
                && r::ghostty_terminal_get(
                    term,
                    r::TDATA_KITTY_IMAGE_MEDIUM_TEMP_FILE as c_int,
                    &mut temp_dir as *mut r::GhosttyString as *mut c_void,
                ) == r::SUCCESS
                && r::ghostty_terminal_get(
                    term,
                    r::TDATA_KITTY_IMAGE_MEDIUM_SHARED_MEM as c_int,
                    &mut shared as *mut bool as *mut c_void,
                ) == r::SUCCESS
        };
        if !ok {
            return None;
        }
        let dir = if !temp_dir.ptr.is_null() && temp_dir.len > 0 {
            unsafe { std::slice::from_raw_parts(temp_dir.ptr, temp_dir.len as usize) }.to_vec()
        } else {
            Vec::new()
        };
        Some((storage_limit, file_enabled, dir, shared))
    }

    pub fn cursor_screen_cell(&self) -> Option<(u16, u32)> {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let mut cursor_x: u16 = 0;
        let mut cursor_y: u16 = 0;
        unsafe {
            if r::ghostty_terminal_get(
                term,
                r::TDATA_CURSOR_X,
                &mut cursor_x as *mut u16 as *mut c_void,
            ) != r::SUCCESS
                || r::ghostty_terminal_get(
                    term,
                    r::TDATA_CURSOR_Y,
                    &mut cursor_y as *mut u16 as *mut c_void,
                ) != r::SUCCESS
            {
                return None;
            }
            let point = r::GhosttyPoint {
                tag: r::POINT_ACTIVE,
                value: r::GhosttyPointValue {
                    coordinate: r::GhosttyPointCoordinate {
                        x: cursor_x,
                        y: cursor_y as u32,
                    },
                },
            };
            let mut grid_ref = r::GhosttyGridRef::default();
            if r::ghostty_terminal_grid_ref(term, point, &mut grid_ref) != r::SUCCESS {
                return None;
            }
            let mut screen = r::GhosttyPointCoordinate::default();
            if r::ghostty_terminal_point_from_grid_ref(
                term,
                &mut grid_ref,
                r::POINT_SCREEN,
                &mut screen,
            ) != r::SUCCESS
            {
                return None;
            }
            Some((screen.x, screen.y))
        }
    }

    pub fn viewport_to_screen(&self, col: u16, row: u32) -> Option<(u16, u32)> {
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let grid_ref = Self::viewport_grid_ref(term, col, row)?;
        let screen = Self::screen_point_from_ref(term, grid_ref)?;
        Some((screen.x, screen.y))
    }

    pub fn output_bottom_pin(&self, cols: u16, rows: u16) -> Option<(u64, u32, u32)> {
        if cols == 0 || rows == 0 {
            return None;
        }
        let vt = lock_mutex(&self.vt);
        let term = vt.term as r::GhosttyTerminal;
        let point = r::GhosttyPoint {
            tag: r::POINT_ACTIVE,
            value: r::GhosttyPointValue {
                coordinate: r::GhosttyPointCoordinate {
                    x: cols - 1,
                    y: (rows - 1) as u32,
                },
            },
        };
        let mut grid_ref = r::GhosttyGridRef::default();
        if unsafe { r::ghostty_terminal_grid_ref(term, point, &mut grid_ref) } != r::SUCCESS {
            return None;
        }
        Some((
            grid_ref.node as usize as u64,
            grid_ref.x as u32,
            grid_ref.y as u32,
        ))
    }

    pub fn prompt_row_info(&self, screen_y: u32, cols: u16) -> Option<PromptRowInfo> {
        unsafe {
            let vt = lock_mutex(&self.vt);
            let term = vt.term as r::GhosttyTerminal;
            let row_point = r::GhosttyPoint {
                tag: r::POINT_SCREEN,
                value: r::GhosttyPointValue {
                    coordinate: r::GhosttyPointCoordinate {
                        x: 0,
                        y: screen_y,
                    },
                },
            };
            let mut row_ref = r::GhosttyGridRef::default();
            if r::ghostty_terminal_grid_ref(term, row_point, &mut row_ref) != r::SUCCESS {
                return None;
            }
            let mut row: r::GhosttyRow = 0;
            if r::ghostty_grid_ref_row(&row_ref, &mut row) != r::SUCCESS {
                return None;
            }
            let mut wrap = false;
            let mut wrap_continuation = false;
            let mut semantic_prompt: c_int = r::GHOSTTY_ROW_SEMANTIC_NONE;
            if r::ghostty_row_get(
                row,
                r::ROW_GET_WRAP as c_int,
                &mut wrap as *mut bool as *mut c_void,
            ) != r::SUCCESS
                || r::ghostty_row_get(
                    row,
                    r::ROW_GET_WRAP_CONTINUATION as c_int,
                    &mut wrap_continuation as *mut bool as *mut c_void,
                ) != r::SUCCESS
                || r::ghostty_row_get(
                    row,
                    r::ROW_GET_SEMANTIC_PROMPT as c_int,
                    &mut semantic_prompt as *mut c_int as *mut c_void,
                ) != r::SUCCESS
            {
                return None;
            }
            let mut cells = Vec::with_capacity(cols as usize);
            for x in 0..cols {
                let point = r::GhosttyPoint {
                    tag: r::POINT_SCREEN,
                    value: r::GhosttyPointValue {
                        coordinate: r::GhosttyPointCoordinate { x, y: screen_y },
                    },
                };
                let mut grid_ref = r::GhosttyGridRef::default();
                if r::ghostty_terminal_grid_ref(term, point, &mut grid_ref) != r::SUCCESS {
                    return None;
                }
                let mut cell: r::GhosttyCell = 0;
                if r::ghostty_grid_ref_cell(&grid_ref, &mut cell) != r::SUCCESS {
                    return None;
                }
                let mut semantic: c_int = r::CELL_SEMANTIC_OUTPUT;
                let mut wide: c_int = r::CELL_WIDE_NARROW;
                let mut has_text = false;
                if r::ghostty_cell_get(
                    cell,
                    r::CELL_DATA_SEMANTIC_CONTENT,
                    &mut semantic as *mut c_int as *mut c_void,
                ) != r::SUCCESS
                    || r::ghostty_cell_get(
                        cell,
                        r::CELL_DATA_WIDE,
                        &mut wide as *mut c_int as *mut c_void,
                    ) != r::SUCCESS
                    || r::ghostty_cell_get(
                        cell,
                        r::GHOSTTY_CELL_DATA_HAS_TEXT as c_int,
                        &mut has_text as *mut bool as *mut c_void,
                    ) != r::SUCCESS
                {
                    return None;
                }
                cells.push(PromptCellInfo {
                    semantic,
                    wide,
                    has_text,
                });
            }
            Some(PromptRowInfo {
                wrap,
                wrap_continuation,
                semantic_prompt,
                cells,
            })
        }
    }

    pub fn color_scheme_report(&self, light: bool) -> Vec<u8> {
        let scheme: r::GhosttyColorScheme = if light { 0 } else { 1 };
        unsafe {
            let mut needed = 0usize;
            let _ = r::ghostty_color_scheme_report_encode(
                scheme,
                ptr::null_mut(),
                0,
                &mut needed,
            );
            if needed == 0 {
                return Vec::new();
            }
            let mut out = vec![0u8; needed];
            let mut written = 0usize;
            let status = r::ghostty_color_scheme_report_encode(
                scheme,
                out.as_mut_ptr(),
                out.len(),
                &mut written,
            );
            if status != r::SUCCESS || written == 0 {
                Vec::new()
            } else {
                out.truncate(written);
                out
            }
        }
    }

    pub fn set_enquiry_response(&self, bytes: &[u8]) {
        self.bridge.set_enquiry(bytes.to_vec());
    }

    pub fn set_osc_color_report_format(&self, format: &str) {
        *lock_mutex(&self.osc_color_format) = crate::theme::color_report::normalize(format);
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
        // Forbid new callbacks and drain any remaining in-flight callback before
        // tearing down terminal resources. Drop only runs once no SessionCore
        // method is in flight, so this wait cannot deadlock on the terminal lock.
        let _ = self.gate.clear();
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
            if vt.selection_gesture != 0 {
                r::ghostty_selection_gesture_free(
                    vt.selection_gesture as r::GhosttySelectionGesture,
                    vt.term as r::GhosttyTerminal,
                );
                vt.selection_gesture = 0;
            }
            if vt.gesture_deep_press != 0 {
                r::ghostty_selection_gesture_event_free(
                    vt.gesture_deep_press as r::GhosttySelectionGestureEvent,
                );
                vt.gesture_deep_press = 0;
            }
            if vt.gesture_autoscroll != 0 {
                r::ghostty_selection_gesture_event_free(
                    vt.gesture_autoscroll as r::GhosttySelectionGestureEvent,
                );
                vt.gesture_autoscroll = 0;
            }
            if vt.gesture_drag != 0 {
                r::ghostty_selection_gesture_event_free(
                    vt.gesture_drag as r::GhosttySelectionGestureEvent,
                );
                vt.gesture_drag = 0;
            }
            if vt.gesture_release != 0 {
                r::ghostty_selection_gesture_event_free(
                    vt.gesture_release as r::GhosttySelectionGestureEvent,
                );
                vt.gesture_release = 0;
            }
            if vt.gesture_press != 0 {
                r::ghostty_selection_gesture_event_free(
                    vt.gesture_press as r::GhosttySelectionGestureEvent,
                );
                vt.gesture_press = 0;
            }
            if vt.term != 0 {
                r::ghostty_terminal_free(vt.term as r::GhosttyTerminal);
                vt.term = 0;
            }
        }
    }
}
