//! Minimal hand-written bindings for the subset of libghostty-vt used by the spike.
//! Layouts mirror Gui/Gui/Term/GhosttyNative.cs, which is the ABI contract source.

use std::ffi::c_void;
use std::ptr;

type Handle = *mut c_void;

pub const RS_DIRTY: i32 = 3;
pub const OPT_SELECTION: i32 = 22;
pub const TDATA_SELECTION: i32 = 31;
const POINT_VIEWPORT: i32 = 1;
const SUCCESS: i32 = 0;
const OUT_OF_SPACE: i32 = -3;
const FMT_OPT_EMIT: i32 = 1;
const FMT_OPT_UNWRAP: i32 = 2;
const FMT_OPT_TRIM: i32 = 3;
const FMT_OPT_SELECTION: i32 = 4;
const FORMAT_PLAIN: i32 = 0;
pub const RS_ROW_ITERATOR: i32 = 4;
pub const RS_CURSOR: i32 = 18;
pub const ROW_DATA_CELLS: i32 = 3;
pub const ROW_VIEWPORT_Y: i32 = 6;
pub const CELL_STYLE: i32 = 2;
pub const CELL_GRAPHEMES_UTF8: i32 = 9;
const OPT_WRITE_PTY: i32 = 2;

#[repr(C)]
pub struct GhosttyBuffer {
    pub ptr: *mut u8,
    pub cap: usize,
    pub len: usize,
}

#[repr(C)]
#[derive(Clone, Copy, Default)]
pub struct GhosttyStyleColor {
    pub tag: u8,
    pub v0: u8,
    pub v1: u8,
    pub v2: u8,
}

#[repr(C)]
#[derive(Clone, Copy, Default)]
pub struct GhosttyStyle {
    pub fg: GhosttyStyleColor,
    pub bg: GhosttyStyleColor,
    pub underline: GhosttyStyleColor,
    pub flags: u16,
    pub reserved: u16,
}

#[repr(C)]
#[derive(Clone, Copy, Default)]
pub struct GhosttyGridRef {
    pub node: *mut c_void,
    pub x: u16,
    pub y: u16,
}

#[repr(C)]
#[derive(Clone, Copy)]
pub struct GhosttyPoint {
    pub tag: i32,
    pub _pad: u32,
    pub x: u16,
    pub _pad2: u16,
    pub y: u32,
}

#[repr(C)]
#[derive(Clone, Copy, Default)]
pub struct GhosttySelection {
    pub start: GhosttyGridRef,
    pub end: GhosttyGridRef,
    pub rectangle: u8,
}

#[repr(C)]
pub struct GhosttyCursor {
    pub size: usize,
    pub viewport_has_value: u8,
    pub viewport_x: u16,
    pub viewport_y: u16,
    pub wide_tail: u8,
    pub visible: u8,
    pub blinking: u8,
    pub password_input: u8,
    pub visual_style: i32,
}

#[link(name = "ghostty-vt", kind = "raw-dylib")]
unsafe extern "C" {
    fn ghostty_terminal_new(
        allocator: *mut c_void,
        terminal: *mut Handle,
        cols: u16,
        rows: u16,
    ) -> i32;
    fn ghostty_terminal_free(terminal: Handle);
    fn ghostty_terminal_resize(
        terminal: Handle,
        cols: u16,
        rows: u16,
        cell_width_px: u32,
        cell_height_px: u32,
    ) -> i32;
    fn ghostty_terminal_vt_write(terminal: Handle, data: *const u8, len: usize);
    fn ghostty_terminal_set(terminal: Handle, option: i32, value: *mut c_void) -> i32;
    fn ghostty_terminal_get(terminal: Handle, data: i32, output: *mut c_void) -> i32;
    fn ghostty_terminal_grid_ref(
        terminal: Handle,
        point: GhosttyPoint,
        output: *mut GhosttyGridRef,
    ) -> i32;

    fn ghostty_formatter_terminal_new(
        allocator: *mut c_void,
        formatter: *mut Handle,
        terminal: Handle,
    ) -> i32;
    fn ghostty_formatter_set(formatter: Handle, option: i32, value: *mut c_void);
    fn ghostty_formatter_format_buf(
        formatter: Handle,
        buffer: *mut u8,
        buffer_len: usize,
        written: *mut usize,
    ) -> i32;
    fn ghostty_formatter_free(formatter: Handle);

    fn ghostty_render_state_new(allocator: *mut c_void, state: *mut Handle) -> i32;
    fn ghostty_render_state_free(state: Handle);
    fn ghostty_render_state_update(state: Handle, terminal: Handle) -> i32;
    fn ghostty_render_state_get(state: Handle, data: i32, output: *mut c_void) -> i32;

    fn ghostty_render_state_row_iterator_new(
        allocator: *mut c_void,
        iterator: *mut Handle,
    ) -> i32;
    fn ghostty_render_state_row_iterator_free(iterator: Handle);
    fn ghostty_render_state_row_iterator_next(iterator: Handle) -> u8;
    fn ghostty_render_state_row_get(iterator: Handle, data: i32, output: *mut c_void) -> i32;

    fn ghostty_render_state_row_cells_new(allocator: *mut c_void, cells: *mut Handle) -> i32;
    fn ghostty_render_state_row_cells_free(cells: Handle);
    fn ghostty_render_state_row_cells_next(cells: Handle) -> u8;
    fn ghostty_render_state_row_cells_get(cells: Handle, data: i32, output: *mut c_void) -> i32;
}

pub struct Terminal {
    terminal: Handle,
    render: Handle,
    rows: Handle,
    cells: Handle,
    pub cols: u16,
    pub rows_count: u16,
}

/// Ghostty's answer to ConPTY's DSR/DA queries goes back to the child. Without this,
/// ConPTY (created with PSEUDOCONSOLE_INHERIT_CURSOR) waits for a cursor report before it
/// starts the shell, which reads as a terminal that never receives any output.
unsafe extern "system" fn write_pty(
    _terminal: Handle,
    _userdata: *mut c_void,
    data: *const u8,
    len: usize,
) {
    if data.is_null() || len == 0 {
        return;
    }
    let bytes = unsafe { std::slice::from_raw_parts(data, len) };
    if let Some(writer) = crate::pty::WRITER.get() {
        if let Ok(mut writer) = writer.lock() {
            let _ = std::io::Write::write_all(&mut *writer, bytes);
            let _ = std::io::Write::flush(&mut *writer);
        }
    }
}

impl Terminal {
    pub fn new(cols: u16, rows: u16) -> Result<Self, String> {
        unsafe {
            let mut terminal = ptr::null_mut();
            let rc = ghostty_terminal_new(ptr::null_mut(), &mut terminal, cols, rows);
            if rc != 0 {
                return Err(format!("ghostty_terminal_new failed ({rc})"));
            }
            let function = write_pty as *const () as *mut c_void;
            ghostty_terminal_set(terminal, OPT_WRITE_PTY, function);

            let mut render = ptr::null_mut();
            let rc = ghostty_render_state_new(ptr::null_mut(), &mut render);
            if rc != 0 {
                return Err(format!("ghostty_render_state_new failed ({rc})"));
            }

            let mut rows_it = ptr::null_mut();
            let rc = ghostty_render_state_row_iterator_new(ptr::null_mut(), &mut rows_it);
            if rc != 0 {
                return Err(format!(
                    "ghostty_render_state_row_iterator_new failed ({rc})"
                ));
            }

            let mut cells_it = ptr::null_mut();
            let rc = ghostty_render_state_row_cells_new(ptr::null_mut(), &mut cells_it);
            if rc != 0 {
                return Err(format!("ghostty_render_state_row_cells_new failed ({rc})"));
            }

            Ok(Self {
                terminal,
                render,
                rows: rows_it,
                cells: cells_it,
                cols,
                rows_count: rows,
            })
        }
    }

    pub fn write(&mut self, bytes: &[u8]) {
        if bytes.is_empty() {
            return;
        }
        unsafe { ghostty_terminal_vt_write(self.terminal, bytes.as_ptr(), bytes.len()) }
    }

    pub fn resize(&mut self, cols: u16, rows: u16, cell_w_px: u32, cell_h_px: u32) {
        if cols == 0 || rows == 0 {
            return;
        }
        let rc = unsafe { ghostty_terminal_resize(self.terminal, cols, rows, cell_w_px, cell_h_px) };
        if rc == 0 {
            self.cols = cols;
            self.rows_count = rows;
        }
    }

    /// Updates the incremental render state and returns true when the grid changed.
    pub fn update(&mut self) -> bool {
        unsafe {
            let rc = ghostty_render_state_update(self.render, self.terminal);
            if rc != 0 {
                // Matches GhosttyNative.cs: a failed update is not a dirty grid.
                return false;
            }
            let mut dirty: i32 = 0;
            let rc = ghostty_render_state_get(
                self.render,
                RS_DIRTY,
                &mut dirty as *mut i32 as *mut c_void,
            );
            rc != 0 || dirty != 0
        }
    }

    pub fn cursor(&self) -> Option<GhosttyCursor> {
        let mut cursor = GhosttyCursor {
            size: std::mem::size_of::<GhosttyCursor>(),
            viewport_has_value: 0,
            viewport_x: 0,
            viewport_y: 0,
            wide_tail: 0,
            visible: 0,
            blinking: 0,
            password_input: 0,
            visual_style: 0,
        };
        let rc = unsafe {
            ghostty_render_state_get(
                self.render,
                RS_CURSOR,
                &mut cursor as *mut GhosttyCursor as *mut c_void,
            )
        };
        if rc == 0 && cursor.viewport_has_value != 0 && cursor.visible != 0 {
            Some(cursor)
        } else {
            None
        }
    }

    /// Walks the viewport rows and hands (viewport row index, cell text) to the caller.
    pub fn for_each_row(&mut self, mut visit: impl FnMut(i32, &str)) {
        unsafe {
            let mut rows = self.rows;
            let rc = ghostty_render_state_get(
                self.render,
                RS_ROW_ITERATOR,
                &mut rows as *mut Handle as *mut c_void,
            );
            if rc != 0 {
                return;
            }
            self.rows = rows;

            while ghostty_render_state_row_iterator_next(rows) != 0 {
                let mut viewport_y: i32 = 0;
                if ghostty_render_state_row_get(
                    rows,
                    ROW_VIEWPORT_Y,
                    &mut viewport_y as *mut i32 as *mut c_void,
                ) != 0
                {
                    continue;
                }

                let mut cells = self.cells;
                if ghostty_render_state_row_get(
                    rows,
                    ROW_DATA_CELLS,
                    &mut cells as *mut Handle as *mut c_void,
                ) != 0
                {
                    continue;
                }
                self.cells = cells;

                let mut text = String::new();
                while ghostty_render_state_row_cells_next(cells) != 0 {
                    let mut style = GhosttyStyle::default();
                    let _ = ghostty_render_state_row_cells_get(
                        cells,
                        CELL_STYLE,
                        &mut style as *mut GhosttyStyle as *mut c_void,
                    );

                    let mut bytes = [0u8; 128];
                    let mut buffer = GhosttyBuffer {
                        ptr: ptr::null_mut(),
                        cap: 0,
                        len: 0,
                    };
                    let _ = ghostty_render_state_row_cells_get(
                        cells,
                        CELL_GRAPHEMES_UTF8,
                        &mut buffer as *mut GhosttyBuffer as *mut c_void,
                    );

                    if buffer.len == 0 || buffer.len > bytes.len() {
                        // Empty cell or a grapheme cluster larger than the stack buffer.
                        if buffer.len == 0 {
                            text.push(' ');
                        } else {
                            let mut heap = vec![0u8; buffer.len];
                            buffer.ptr = heap.as_mut_ptr();
                            buffer.cap = heap.len();
                            let rc = ghostty_render_state_row_cells_get(
                                cells,
                                CELL_GRAPHEMES_UTF8,
                                &mut buffer as *mut GhosttyBuffer as *mut c_void,
                            );
                            if rc == 0 && buffer.len != 0 {
                                text.push_str(&String::from_utf8_lossy(&heap[..buffer.len]));
                            } else {
                                text.push(' ');
                            }
                        }
                    } else {
                        buffer.ptr = bytes.as_mut_ptr();
                        buffer.cap = bytes.len();
                        let rc = ghostty_render_state_row_cells_get(
                            cells,
                            CELL_GRAPHEMES_UTF8,
                            &mut buffer as *mut GhosttyBuffer as *mut c_void,
                        );
                        if rc == 0 && buffer.len != 0 {
                            text.push_str(&String::from_utf8_lossy(&bytes[..buffer.len]));
                        } else {
                            text.push(' ');
                        }
                    }

                    // The spike only paints plain text; style flags arrive in `style`.
                    let _ = style;
                }

                if viewport_y >= 0 {
                    visit(viewport_y, &text);
                }
            }
        }
    }
}

impl Terminal {
    /// Sets the selection from two viewport-relative cells (x, y). The ghostty
    /// selection powers both the highlight semantics and the copied text.
    pub fn set_selection(&mut self, anchor: (u16, u16), cursor: (u16, u16)) -> bool {
        unsafe {
            let mut start = GhosttyGridRef::default();
            let mut end = GhosttyGridRef::default();
            let point = |p: (u16, u16)| GhosttyPoint {
                tag: POINT_VIEWPORT,
                _pad: 0,
                x: p.0,
                _pad2: 0,
                y: p.1 as u32,
            };
            if ghostty_terminal_grid_ref(self.terminal, point(anchor), &mut start) != SUCCESS {
                return false;
            }
            if ghostty_terminal_grid_ref(self.terminal, point(cursor), &mut end) != SUCCESS {
                return false;
            }
            let selection = GhosttySelection {
                start,
                end,
                rectangle: 0,
            };
            ghostty_terminal_set(
                self.terminal,
                OPT_SELECTION,
                &selection as *const GhosttySelection as *mut c_void,
            ) == SUCCESS
        }
    }

    pub fn clear_selection(&mut self) {
        unsafe {
            ghostty_terminal_set(self.terminal, OPT_SELECTION, ptr::null_mut());
        }
    }

    pub fn has_selection(&mut self) -> bool {
        let mut selection = GhosttySelection::default();
        unsafe {
            ghostty_terminal_get(
                self.terminal,
                TDATA_SELECTION,
                &mut selection as *mut GhosttySelection as *mut c_void,
            ) == SUCCESS
        }
    }

    /// UTF-8 text of the current selection, formatted the way Ghostty does for a plain copy
    /// (unwrapped, trailing whitespace trimmed).
    pub fn selection_text(&mut self) -> Vec<u8> {
        unsafe {
            let mut selection = GhosttySelection::default();
            if ghostty_terminal_get(
                self.terminal,
                TDATA_SELECTION,
                &mut selection as *mut GhosttySelection as *mut c_void,
            ) != SUCCESS
            {
                return Vec::new();
            }
            let mut formatter = ptr::null_mut();
            if ghostty_formatter_terminal_new(ptr::null_mut(), &mut formatter, self.terminal)
                != SUCCESS
            {
                return Vec::new();
            }
            let mut emit: i32 = FORMAT_PLAIN;
            ghostty_formatter_set(
                formatter,
                FMT_OPT_EMIT,
                &mut emit as *mut i32 as *mut c_void,
            );
            let mut one: u8 = 1;
            ghostty_formatter_set(
                formatter,
                FMT_OPT_UNWRAP,
                &mut one as *mut u8 as *mut c_void,
            );
            let mut one_trim: u8 = 1;
            ghostty_formatter_set(
                formatter,
                FMT_OPT_TRIM,
                &mut one_trim as *mut u8 as *mut c_void,
            );
            ghostty_formatter_set(
                formatter,
                FMT_OPT_SELECTION,
                &mut selection as *mut GhosttySelection as *mut c_void,
            );

            let mut buffer = vec![0u8; 1024];
            let mut written: usize = 0;
            let mut rc = ghostty_formatter_format_buf(
                formatter,
                buffer.as_mut_ptr(),
                buffer.len(),
                &mut written,
            );
            if rc == OUT_OF_SPACE {
                buffer = vec![0u8; written];
                rc = ghostty_formatter_format_buf(
                    formatter,
                    buffer.as_mut_ptr(),
                    buffer.len(),
                    &mut written,
                );
            }
            ghostty_formatter_free(formatter);
            if rc == SUCCESS && written <= buffer.len() {
                buffer.truncate(written);
                buffer
            } else {
                Vec::new()
            }
        }
    }
}

impl Drop for Terminal {
    fn drop(&mut self) {
        unsafe {
            if !self.cells.is_null() {
                ghostty_render_state_row_cells_free(self.cells);
            }
            if !self.rows.is_null() {
                ghostty_render_state_row_iterator_free(self.rows);
            }
            if !self.render.is_null() {
                ghostty_render_state_free(self.render);
            }
            if !self.terminal.is_null() {
                ghostty_terminal_free(self.terminal);
            }
        }
    }
}
