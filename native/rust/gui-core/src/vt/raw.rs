//! Re-exports of verified libghostty bindings used by SessionCore.
#![allow(dead_code)]
use std::ffi::{c_int, c_void};

pub use super::bindings::{
    ghostty_cell_get, ghostty_formatter_format_buf, ghostty_formatter_free, ghostty_formatter_set,
    ghostty_formatter_terminal_new, ghostty_free, ghostty_grid_ref_hyperlink_uri,
    ghostty_key_encoder_encode, ghostty_key_encoder_free, ghostty_key_encoder_new,
    ghostty_key_encoder_set, ghostty_key_encoder_set_from_terminal, ghostty_key_event_free,
    ghostty_key_event_new, ghostty_key_event_set_action, ghostty_key_event_set_composing,
    ghostty_key_event_set_consumed_mods, ghostty_key_event_set_key, ghostty_key_event_set_mods,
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
    ghostty_search_get, ghostty_search_new, ghostty_search_run, ghostty_search_select_next,
    ghostty_search_select_prev,
    ghostty_search_set, ghostty_search_tick, ghostty_snapshot_decoder_decode,
    ghostty_snapshot_decoder_free, ghostty_snapshot_decoder_new_buf, ghostty_snapshot_encode_alloc,
    ghostty_terminal_free, ghostty_terminal_get, ghostty_terminal_grid_ref, ghostty_terminal_new,
    ghostty_terminal_point_from_grid_ref, ghostty_terminal_resize,
    ghostty_terminal_scroll_viewport, ghostty_terminal_selection_contains,
    ghostty_terminal_selection_ordered, ghostty_terminal_set, ghostty_terminal_vt_write,
    ghostty_row_get, GhosttyRow,
};
pub use super::bindings::{
    GhosttyBuffer, GhosttyCell, GhosttyColorRgb, GhosttyFormatter, GhosttyGridRef,
    GhosttyKeyEncoder, GhosttyKeyEvent, GhosttyKittyGraphics, GhosttyMouseEncoder,
    GhosttyMouseEncoderSize, GhosttyMouseEvent, GhosttyMousePosition, GhosttyPoint,
    GhosttyPointCoordinate, GhosttyPointValue, GhosttyRenderState, GhosttyRenderStateImageIterator,
    GhosttyRenderStateRowCells, GhosttyRenderStateRowId, GhosttyRenderStateRowIterator,
    GhosttySearch, GhosttySelection, GhosttySelectionBuffer,
    GhosttySnapshotDecoder, GhosttyString, GhosttyStyle, GhosttyTerminal,
    GhosttyTerminalModeConfig, GhosttyTerminalScrollViewport, GhosttyTerminalScrollViewportValue,
};
pub use super::bindings::{
    CELL_BG_COLOR, CELL_FG_COLOR, CELL_GRAPHEMES_UTF8, CELL_RAW, CELL_SELECTED, CELL_STYLE,
    FMT_EXTRAS_RESTORE, FMT_OPT_EMIT, FMT_OPT_EXTRAS, FMT_OPT_SELECTION, FMT_OPT_TRIM, FMT_OPT_UNWRAP, FORMAT_VT,
    KITTY_IMAGE_DATA_FORMAT, KITTY_IMAGE_DATA_GENERATION, KITTY_IMAGE_DATA_HEIGHT,
    KITTY_IMAGE_DATA_PIXELS, KITTY_IMAGE_DATA_WIDTH, MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED,
    MOUSE_ENCODER_OPT_SIZE, MOUSE_ENCODER_OPT_TRACK_LAST_CELL, OPT_BELL,
    OPT_MACOS_OPTION_AS_ALT, OPTION_AS_ALT_TRUE,
    OPT_CLIPBOARD_READ, OPT_CLIPBOARD_WRITE, OPT_CLIPBOARD_WRITE_MAX_BYTES, OPT_COLOR_BACKGROUND, OPT_COLOR_CURSOR,
    OPT_KITTY_IMAGE_MEDIUM_FILE, OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM,
    OPT_APC_MAX_BYTES_KITTY, OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE, OPT_MODE_DEFAULT,
    OPT_PROGRESS_REPORT, OPT_XT_CHECKSUM_EXTENSION, OPT_XT_CHECKSUM_REPORT,
    OPT_COLOR_FOREGROUND, OPT_COLOR_PALETTE, OPT_KITTY_IMAGE_STORAGE_LIMIT, OPT_PWD_CHANGED,
    OPT_SCROLLBACK_MAX_BYTES, OPT_SCROLLBACK_MAX_LINES, OPT_SELECTION, OPT_SEMANTIC_PROMPT,
    OPT_SIZE, OPT_TITLE_CHANGED, OPT_TITLE_REPORT, OPT_USERDATA, OPT_WRITE_PTY, OUT_OF_SPACE,
    POINT_SCREEN, POINT_VIEWPORT, ROW_DATA_CELLS, ROW_DATA_DIRTY, ROW_DATA_ID, ROW_DATA_RAW,
    ROW_DATA_VIEWPORT_Y, ROW_GET_SEMANTIC_PROMPT, ROW_GET_WRAP, ROW_GET_WRAP_CONTINUATION,
    SELECTION_ORDER_FORWARD, SEARCH_DATA_SELECTED_MATCH,
    SEARCH_DATA_VIEWPORT_MATCHES,
    RS_COLOR_BACKGROUND, RS_COLOR_CURSOR, RS_COLOR_CURSOR_HAS_VALUE, RS_COLOR_FOREGROUND,
    RS_CURSOR_BLINKING, RS_CURSOR_PASSWORD_INPUT, RS_CURSOR_VIEWPORT_HAS_VALUE,
    RS_CURSOR_VIEWPORT_WIDE_TAIL, RS_CURSOR_VIEWPORT_X, RS_CURSOR_VIEWPORT_Y, RS_CURSOR_VISIBLE,
    RS_CURSOR_VISUAL_STYLE, RS_DIRTY, RS_IMAGE_ITERATOR, RS_ROW_ITERATOR, SCROLL_BOTTOM,
    SCROLL_DELTA, SCROLL_DELTA_PROMPT, SCROLL_ROW, SCROLL_TOP, SEARCH_DATA_SELECTED_INDEX,
    SEARCH_DATA_TOTAL_MATCHES, SEARCH_OPT_NEEDLE, SEARCH_STATUS_COMPLETE,
    SEARCH_STATUS_FEED_REQUIRED, SEARCH_STATUS_RUNNING, STYLE_FLAG_BLINK, STYLE_FLAG_BOLD,
    STYLE_FLAG_FAINT, STYLE_FLAG_INVERSE, STYLE_FLAG_INVISIBLE, STYLE_FLAG_ITALIC,
    STYLE_FLAG_OVERLINE, STYLE_FLAG_STRIKETHROUGH, SUCCESS, TDATA_COLS, TDATA_KITTY_GRAPHICS,
    TDATA_CURSOR_X, TDATA_CURSOR_Y, TDATA_KITTY_KEYBOARD_FLAGS, TDATA_MOUSE_TRACKING,
    TDATA_MODE, TDATA_ROWS, TDATA_SCROLLBAR, TDATA_SELECTION,
};

pub type RawGridRef = GhosttyGridRef;
pub type RawModeConfig = GhosttyTerminalModeConfig;
pub type RawMousePosition = GhosttyMousePosition;
pub type RawMouseEncoderSize = GhosttyMouseEncoderSize;
pub type RawScrollViewport = GhosttyTerminalScrollViewport;
pub type RawSelection = GhosttySelection;

pub const CELL_DATA_WIDE: c_int = 3;
pub const CELL_DATA_SEMANTIC_CONTENT: c_int = 9;
pub const CELL_DATA_HAS_HYPERLINK: c_int = 7;
pub const CELL_WIDE_NARROW: c_int = 0;
pub const CELL_WIDE_WIDE: c_int = 1;
pub const CELL_WIDE_SPACER_TAIL: c_int = 2;
pub const CELL_WIDE_SPACER_HEAD: c_int = 3;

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
    RENDER_IMAGE_KITTY_KIND as IMAGE_DATA_KITTY_KIND,
    RENDER_IMAGE_KITTY_PLACEMENT_ID as IMAGE_DATA_KITTY_PLACEMENT_ID,
};

pub type RawPoint = GhosttyPoint;
pub type RawPointCoord = GhosttyPointCoordinate;
pub use super::bindings::{FORMAT_PLAIN, NO_VALUE};

pub use super::bindings::GhosttyStyleColor;

pub use super::bindings::{
    ghostty_kitty_graphics_animation_tick, OPT_DESKTOP_NOTIFICATION, OPT_ENQUIRY,
    OPT_PROGRAM_STATUS, OPT_RESET, OPT_RESIZE_WINDOW,
};

pub use super::bindings::{
    ghostty_color_scheme_report_encode, ghostty_formatter_format_alloc, ghostty_grid_ref_cell,
    ghostty_grid_ref_row, ghostty_selection_gesture_event, ghostty_selection_gesture_event_free,
    ghostty_selection_gesture_event_new, ghostty_selection_gesture_event_set,
    ghostty_selection_gesture_free, ghostty_selection_gesture_get, ghostty_selection_gesture_new,
    ghostty_selection_gesture_reset, ghostty_terminal_compress, ghostty_terminal_compression_activity,
    ghostty_terminal_reset, ghostty_terminal_select_all, ghostty_terminal_select_line,
    ghostty_terminal_select_output, ghostty_terminal_select_word,
    ghostty_terminal_select_word_between, ghostty_terminal_selection_adjust,
};

pub use super::bindings::{
    GhosttyColorScheme, GhosttyCodepoints, GhosttyDeviceAttributes, GhosttySelectionGesture, GhosttySelectionGestureBehaviors,
    GhosttySelectionGestureEvent, GhosttySelectionGestureGeometry, GhosttySurfacePosition,
    GhosttyTerminalMemoryUsage, GhosttyTerminalSelectLineOptions,
    GhosttyTerminalSelectWordBetweenOptions, GhosttyTerminalSelectWordOptions,
};

pub use super::bindings::{
    CELL_SEMANTIC_INPUT, CELL_SEMANTIC_OUTPUT, CELL_SEMANTIC_PROMPT, GHOSTTY_CELL_DATA_HAS_TEXT,
    GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_DOWN, GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE,
    GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_UP, GHOSTTY_SELECTION_GESTURE_BEHAVIOR_CELL,
    GHOSTTY_SELECTION_GESTURE_BEHAVIOR_LINE, GHOSTTY_SELECTION_GESTURE_BEHAVIOR_OUTPUT,
    GHOSTTY_SELECTION_GESTURE_BEHAVIOR_WORD, GHOSTTY_SELECTION_GESTURE_DATA_AUTOSCROLL,
    GHOSTTY_SELECTION_GESTURE_DATA_BEHAVIOR, GHOSTTY_SELECTION_GESTURE_DATA_CLICK_COUNT,
    GHOSTTY_SELECTION_GESTURE_DATA_DRAGGED,
    GHOSTTY_SELECTION_GESTURE_EVENT_OPT_BEHAVIORS,
    GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY,
    GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_RECTANGLE,
    GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF,
    GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_DISTANCE,
    GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_INTERVAL_NS,
    GHOSTTY_SELECTION_GESTURE_EVENT_OPT_TIME_NS,
    GHOSTTY_SELECTION_GESTURE_EVENT_OPT_VIEWPORT,
    GHOSTTY_SELECTION_GESTURE_EVENT_OPT_WORD_BOUNDARY_CODEPOINTS,
    GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_AUTOSCROLL_TICK,
    GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DEEP_PRESS,
    GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DRAG, GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_PRESS,
    GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_RELEASE, GHOSTTY_SELECTION_ORDER_FORWARD,
    GHOSTTY_TERMINAL_COMPRESSION_MODE_FULL, GHOSTTY_TERMINAL_COMPRESSION_MODE_INCREMENTAL,
    GHOSTTY_TERMINAL_COMPRESSION_RESULT_COMPLETE,
    GHOSTTY_TERMINAL_COMPRESSION_RESULT_PENDING,
    GHOSTTY_TERMINAL_COMPRESSION_RESULT_UNSUPPORTED, GHOSTTY_TERMINAL_SCREEN_ALTERNATE,
    GHOSTTY_TERMINAL_SCREEN_PRIMARY, GHOSTTY_ROW_SEMANTIC_NONE, GHOSTTY_ROW_SEMANTIC_PROMPT,
    GHOSTTY_ROW_SEMANTIC_PROMPT_CONTINUATION, POINT_ACTIVE, POINT_HISTORY,
    OPT_COLOR_SCHEME, OPT_DEVICE_ATTRIBUTES, OPT_RENDER_HOLD,
    OPT_TERMINFO_NAME, OPT_XTVERSION, TDATA_ACTIVE_SCREEN, TDATA_CLIPBOARD_WRITE_MAX_BYTES,
    TDATA_CURSOR_AT_PROMPT, TDATA_KITTY_IMAGE_MEDIUM_FILE, TDATA_KITTY_IMAGE_MEDIUM_SHARED_MEM,
    TDATA_KITTY_IMAGE_MEDIUM_TEMP_FILE, TDATA_KITTY_IMAGE_STORAGE_LIMIT, TDATA_MEMORY_USAGE,
    TDATA_MOUSE_SHAPE, TDATA_SCROLLBACK_MAX_BYTES, TDATA_SCROLLBACK_MAX_LINES,
    TDATA_SCROLLBACK_ROWS, TDATA_TOTAL_ROWS,
};

pub use super::bindings::{
    GHOSTTY_SELECTION_ADJUST_BEGINNING_OF_LINE, GHOSTTY_SELECTION_ADJUST_DOWN,
    GHOSTTY_SELECTION_ADJUST_END, GHOSTTY_SELECTION_ADJUST_END_OF_LINE, GHOSTTY_SELECTION_ADJUST_HOME,
    GHOSTTY_SELECTION_ADJUST_LEFT, GHOSTTY_SELECTION_ADJUST_PAGE_DOWN,
    GHOSTTY_SELECTION_ADJUST_PAGE_UP, GHOSTTY_SELECTION_ADJUST_RIGHT, GHOSTTY_SELECTION_ADJUST_UP,
};

pub use super::bindings::{
    GHOSTTY_MOUSE_SHAPE_DEFAULT, GHOSTTY_MOUSE_SHAPE_TEXT, GHOSTTY_MOUSE_SHAPE_VERTICAL_TEXT,
    GHOSTTY_MOUSE_SHAPE_POINTER, GHOSTTY_MOUSE_SHAPE_GRAB, GHOSTTY_MOUSE_SHAPE_GRABBING,
    GHOSTTY_MOUSE_SHAPE_CROSSHAIR, GHOSTTY_MOUSE_SHAPE_CONTEXT_MENU,
    GHOSTTY_MOUSE_SHAPE_NOT_ALLOWED, GHOSTTY_MOUSE_SHAPE_NO_DROP, GHOSTTY_MOUSE_SHAPE_W_RESIZE,
    GHOSTTY_MOUSE_SHAPE_E_RESIZE, GHOSTTY_MOUSE_SHAPE_EW_RESIZE, GHOSTTY_MOUSE_SHAPE_COL_RESIZE,
    GHOSTTY_MOUSE_SHAPE_N_RESIZE, GHOSTTY_MOUSE_SHAPE_S_RESIZE, GHOSTTY_MOUSE_SHAPE_NS_RESIZE,
    GHOSTTY_MOUSE_SHAPE_ROW_RESIZE, GHOSTTY_MOUSE_SHAPE_NW_RESIZE, GHOSTTY_MOUSE_SHAPE_NE_RESIZE,
    GHOSTTY_MOUSE_SHAPE_SW_RESIZE, GHOSTTY_MOUSE_SHAPE_SE_RESIZE,
    GHOSTTY_MOUSE_SHAPE_NESW_RESIZE, GHOSTTY_MOUSE_SHAPE_NWSE_RESIZE,
    GHOSTTY_MOUSE_SHAPE_ZOOM_IN, GHOSTTY_MOUSE_SHAPE_ZOOM_OUT,
    GHOSTTY_DA_CONFORMANCE_VT220, GHOSTTY_DA_FEATURE_ANSI_COLOR, GHOSTTY_DA_FEATURE_CLIPBOARD,
    GHOSTTY_DA_DEVICE_TYPE_VT220,
};
