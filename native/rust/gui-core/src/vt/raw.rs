//! Re-exports of verified libghostty bindings used by SessionCore.
#![allow(dead_code)]
use std::ffi::{c_int, c_void};

pub use super::bindings::{
    ghostty_cell_get, ghostty_formatter_format_buf, ghostty_formatter_free, ghostty_formatter_set,
    ghostty_formatter_terminal_new, ghostty_free, ghostty_grid_ref_hyperlink_uri,
    ghostty_key_encoder_encode, ghostty_key_encoder_free, ghostty_key_encoder_new,
    ghostty_key_encoder_set_from_terminal, ghostty_key_event_free, ghostty_key_event_new,
    ghostty_key_event_set_action, ghostty_key_event_set_key, ghostty_key_event_set_mods,
    ghostty_key_event_set_unshifted_codepoint, ghostty_key_event_set_utf8,
    ghostty_kitty_graphics_image, ghostty_kitty_graphics_image_get, ghostty_mouse_encoder_encode,
    ghostty_mouse_encoder_free, ghostty_mouse_encoder_new, ghostty_mouse_encoder_set,
    ghostty_mouse_encoder_set_from_terminal, ghostty_mouse_event_clear_button,
    ghostty_mouse_event_free, ghostty_mouse_event_new, ghostty_mouse_event_set_action,
    ghostty_mouse_event_set_button, ghostty_mouse_event_set_mods, ghostty_mouse_event_set_position,
    ghostty_paste_encode, ghostty_render_state_begin_update, ghostty_render_state_clean,
    ghostty_render_state_end_update, ghostty_render_state_free, ghostty_render_state_get,
    ghostty_render_state_image_get, ghostty_render_state_image_iterator_free,
    ghostty_render_state_image_iterator_new, ghostty_render_state_image_iterator_next,
    ghostty_render_state_new, ghostty_render_state_row_cells_free,
    ghostty_render_state_row_cells_get, ghostty_render_state_row_cells_new,
    ghostty_render_state_row_cells_select, ghostty_render_state_row_get,
    ghostty_render_state_row_iterator_free, ghostty_render_state_row_iterator_new,
    ghostty_render_state_row_iterator_next, ghostty_search_feed, ghostty_search_free,
    ghostty_search_get, ghostty_search_new, ghostty_search_select_next, ghostty_search_select_prev,
    ghostty_search_set, ghostty_search_tick, ghostty_snapshot_decoder_decode,
    ghostty_snapshot_decoder_free, ghostty_snapshot_decoder_new_buf, ghostty_snapshot_encode_alloc,
    ghostty_terminal_free, ghostty_terminal_get, ghostty_terminal_grid_ref, ghostty_terminal_new,
    ghostty_terminal_resize, ghostty_terminal_scroll_viewport, ghostty_terminal_set,
    ghostty_terminal_vt_write,
};
pub use super::bindings::{
    GhosttyBuffer, GhosttyCell, GhosttyColorRgb, GhosttyFormatter, GhosttyGridRef,
    GhosttyKeyEncoder, GhosttyKeyEvent, GhosttyKittyGraphics, GhosttyMouseEncoder,
    GhosttyMouseEncoderSize, GhosttyMouseEvent, GhosttyMousePosition, GhosttyPoint,
    GhosttyPointCoordinate, GhosttyPointValue, GhosttyRenderState, GhosttyRenderStateImageIterator,
    GhosttyRenderStateRowCells, GhosttyRenderStateRowIterator, GhosttySearch, GhosttySelection,
    GhosttySnapshotDecoder, GhosttyString, GhosttyStyle, GhosttyTerminal,
    GhosttyTerminalModeConfig, GhosttyTerminalScrollViewport, GhosttyTerminalScrollViewportValue,
};
pub use super::bindings::{
    CELL_BG_COLOR, CELL_FG_COLOR, CELL_GRAPHEMES_UTF8, CELL_RAW, CELL_SELECTED, CELL_STYLE,
    FMT_EXTRAS_RESTORE, FMT_OPT_EMIT, FMT_OPT_EXTRAS, FMT_OPT_SELECTION, FMT_OPT_UNWRAP, FORMAT_VT,
    KITTY_IMAGE_DATA_FORMAT, KITTY_IMAGE_DATA_GENERATION, KITTY_IMAGE_DATA_HEIGHT,
    KITTY_IMAGE_DATA_PIXELS, KITTY_IMAGE_DATA_WIDTH, MOUSE_ENCODER_OPT_SIZE, OPT_BELL,
    OPT_CLIPBOARD_READ, OPT_CLIPBOARD_WRITE, OPT_COLOR_BACKGROUND, OPT_COLOR_CURSOR,
    OPT_COLOR_FOREGROUND, OPT_COLOR_PALETTE, OPT_KITTY_IMAGE_STORAGE_LIMIT, OPT_PWD_CHANGED,
    OPT_SCROLLBACK_MAX_BYTES, OPT_SCROLLBACK_MAX_LINES, OPT_SELECTION, OPT_SEMANTIC_PROMPT,
    OPT_SIZE, OPT_TITLE_CHANGED, OPT_TITLE_REPORT, OPT_USERDATA, OPT_WRITE_PTY, OUT_OF_SPACE,
    POINT_VIEWPORT, ROW_DATA_CELLS, ROW_DATA_DIRTY, ROW_DATA_ID, ROW_DATA_VIEWPORT_Y,
    RS_COLOR_BACKGROUND, RS_COLOR_CURSOR, RS_COLOR_CURSOR_HAS_VALUE, RS_COLOR_FOREGROUND,
    RS_CURSOR_BLINKING, RS_CURSOR_PASSWORD_INPUT, RS_CURSOR_VIEWPORT_HAS_VALUE,
    RS_CURSOR_VIEWPORT_WIDE_TAIL, RS_CURSOR_VIEWPORT_X, RS_CURSOR_VIEWPORT_Y, RS_CURSOR_VISIBLE,
    RS_CURSOR_VISUAL_STYLE, RS_DIRTY, RS_IMAGE_ITERATOR, RS_ROW_ITERATOR, SCROLL_BOTTOM,
    SCROLL_DELTA, SCROLL_DELTA_PROMPT, SCROLL_ROW, SCROLL_TOP, SEARCH_DATA_SELECTED_INDEX,
    SEARCH_DATA_TOTAL_MATCHES, SEARCH_OPT_NEEDLE, SEARCH_STATUS_COMPLETE,
    SEARCH_STATUS_FEED_REQUIRED, SEARCH_STATUS_RUNNING, STYLE_FLAG_BLINK, STYLE_FLAG_BOLD,
    STYLE_FLAG_FAINT, STYLE_FLAG_INVERSE, STYLE_FLAG_INVISIBLE, STYLE_FLAG_ITALIC,
    STYLE_FLAG_OVERLINE, STYLE_FLAG_STRIKETHROUGH, SUCCESS, TDATA_COLS, TDATA_KITTY_GRAPHICS,
    TDATA_MODE, TDATA_ROWS, TDATA_SCROLLBAR, TDATA_SELECTION,
};

pub type RawGridRef = GhosttyGridRef;
pub type RawModeConfig = GhosttyTerminalModeConfig;
pub type RawMousePosition = GhosttyMousePosition;
pub type RawMouseEncoderSize = GhosttyMouseEncoderSize;
pub type RawScrollViewport = GhosttyTerminalScrollViewport;
pub type RawSelection = GhosttySelection;

pub const CELL_DATA_WIDE: c_int = 3;
pub const CELL_DATA_HAS_HYPERLINK: c_int = 7;
pub const CELL_WIDE_NARROW: c_int = 0;
pub const CELL_WIDE_WIDE: c_int = 1;
pub const CELL_WIDE_SPACER_TAIL: c_int = 2;

pub unsafe fn set_callback(term: GhosttyTerminal, option: c_int, fn_ptr: *const c_void) -> c_int {
    ghostty_terminal_set(term, option, fn_ptr)
}
pub use super::bindings::{
    RENDER_IMAGE_CELL_OFFSET_X as IMAGE_DATA_CELL_OFFSET_X,
    RENDER_IMAGE_CELL_OFFSET_Y as IMAGE_DATA_CELL_OFFSET_Y,
    RENDER_IMAGE_GRID_COLS as IMAGE_DATA_GRID_COLS, RENDER_IMAGE_GRID_ROWS as IMAGE_DATA_GRID_ROWS,
    RENDER_IMAGE_IMAGE_GENERATION as IMAGE_DATA_IMAGE_GENERATION,
    RENDER_IMAGE_IMAGE_ID as IMAGE_DATA_IMAGE_ID, RENDER_IMAGE_LAYER as IMAGE_DATA_LAYER,
    RENDER_IMAGE_PIXEL_HEIGHT as IMAGE_DATA_PIXEL_HEIGHT,
    RENDER_IMAGE_PIXEL_WIDTH as IMAGE_DATA_PIXEL_WIDTH,
    RENDER_IMAGE_PROTOCOL as IMAGE_DATA_PROTOCOL,
    RENDER_IMAGE_SOURCE_HEIGHT as IMAGE_DATA_SOURCE_HEIGHT,
    RENDER_IMAGE_SOURCE_WIDTH as IMAGE_DATA_SOURCE_WIDTH,
    RENDER_IMAGE_SOURCE_X as IMAGE_DATA_SOURCE_X, RENDER_IMAGE_SOURCE_Y as IMAGE_DATA_SOURCE_Y,
    RENDER_IMAGE_VIEWPORT_COL as IMAGE_DATA_VIEWPORT_COL,
    RENDER_IMAGE_VIEWPORT_ROW as IMAGE_DATA_VIEWPORT_ROW, RENDER_IMAGE_Z as IMAGE_DATA_Z,
};

pub type RawPoint = GhosttyPoint;
pub type RawPointCoord = GhosttyPointCoordinate;
pub use super::bindings::{FORMAT_PLAIN, NO_VALUE};

pub use super::bindings::GhosttyStyleColor;

pub use super::bindings::{
    ghostty_kitty_graphics_animation_tick, OPT_DESKTOP_NOTIFICATION, OPT_ENQUIRY,
    OPT_PROGRAM_STATUS, OPT_RESIZE_WINDOW,
};
