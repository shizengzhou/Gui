#ifndef GUI_CORE_H
#define GUI_CORE_H

#include <stddef.h>
#include <stdint.h>

#if defined(_WIN32)
#define GUI_EXPORT __declspec(dllimport)
#else
#define GUI_EXPORT __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* Conventions shared by all functions below:
 * - Handles are non-zero uint64 IDs; 0 is invalid. retain/release manage reference counts.
 * - Variable-length outputs take (dst, cap, out_len): passing dst == NULL queries the byte
 *   length into *out_len and returns GUI_STATUS_OK; a non-null dst smaller than needed
 *   returns GUI_STATUS_BUFFER_TOO_SMALL. Buffers never include a NUL terminator.
 * - GUI_STATUS_EMPTY (1) from optional getters, poll_events or encode_mouse means "no value".
 * - gui_session_feed_vt processes synchronously; PTY output is pumped on the PTY reader thread
 *   or synchronously inside gui_session_feed_pty_output. acquire_frame returns an immutable
 *   snapshot whose memory stays valid until gui_frame_release, independent of session lifetime.
 */
#define GUI_CORE_ABI_VERSION 1u
#define GUI_HANDLE_NONE UINT64_MAX

typedef enum GuiStatus {
    GUI_STATUS_OK = 0,
    GUI_STATUS_EMPTY = 1,
    GUI_STATUS_BUFFER_TOO_SMALL = 2,
    GUI_STATUS_INVALID_ARG = 3,
    GUI_STATUS_INVALID_HANDLE = 4,
    GUI_STATUS_UNSUPPORTED = 5,
    GUI_STATUS_IO = 6,
    GUI_STATUS_PANIC = 7,
    GUI_STATUS_GHOSTTY = 8,
    GUI_STATUS_PENDING = 9
} GuiStatus;

enum {
    GUI_THEME_FLAG_CURSOR = 1u << 0,
    GUI_THEME_FLAG_SELECTION_BG = 1u << 1,
    GUI_THEME_FLAG_SELECTION_FG = 1u << 2,
    GUI_THEME_FLAG_PALETTE = 1u << 3
};

enum {
    GUI_SHELL_INTEGRATION_NONE = 0,
    GUI_SHELL_INTEGRATION_DETECT = 1
};

typedef struct GuiTheme {
    uint32_t struct_size;
    uint32_t fg;
    uint32_t bg;
    uint32_t cursor;
    uint32_t flags;
    uint32_t selection_bg; /* Host selection render policy; cells carry GUI_CELL_SELECTED. */
    uint32_t selection_fg;
    uint32_t palette[256];
} GuiTheme;

typedef struct GuiScrollbar {
    uint64_t total;
    uint64_t offset;
    uint64_t len;
} GuiScrollbar;

enum {
    GUI_CURSOR_STYLE_DEFAULT = 0,
    GUI_CURSOR_STYLE_BAR = 1,
    GUI_CURSOR_STYLE_BLOCK = 2,
    GUI_CURSOR_STYLE_UNDERLINE = 3,
    GUI_CURSOR_STYLE_BLOCK_HOLLOW = 4
};

enum {
    GUI_CURSOR_VISIBLE = 1u << 0,
    GUI_CURSOR_IN_VIEWPORT = 1u << 1,
    GUI_CURSOR_WIDE_TAIL = 1u << 2,
    GUI_CURSOR_BLINKING = 1u << 3,
    GUI_CURSOR_HAS_COLOR = 1u << 4,
    GUI_CURSOR_PASSWORD_INPUT = 1u << 5
};

enum {
    GUI_ROW_WRAP = 1u << 0,
    GUI_ROW_WRAP_CONTINUATION = 1u << 1,
    GUI_ROW_SELECTED = 1u << 2,
    GUI_ROW_PROMPT = 1u << 3
};

enum {
    GUI_CELL_BOLD = 1u << 0,
    GUI_CELL_ITALIC = 1u << 1,
    GUI_CELL_FAINT = 1u << 2,
    GUI_CELL_BLINK = 1u << 3,
    GUI_CELL_INVISIBLE = 1u << 4,
    GUI_CELL_STRIKETHROUGH = 1u << 5,
    GUI_CELL_OVERLINE = 1u << 6,
    GUI_CELL_UNDERLINE_MASK = 7u << 8,
    GUI_CELL_UNDERLINE_SHIFT = 8,
    GUI_CELL_HAS_BG = 1u << 11,
    GUI_CELL_HAS_FG = 1u << 12,
    GUI_CELL_HAS_UNDERLINE_COLOR = 1u << 13,
    GUI_CELL_SELECTED = 1u << 14,
    GUI_CELL_SEARCH_MATCH = 1u << 15,
    GUI_CELL_SEARCH_SELECTED = 1u << 16,
    GUI_CELL_HAS_LINK = 1u << 17,
    GUI_CELL_INVERSE_RESOLVED = 1u << 18
};

typedef struct GuiFrameRow {
    int32_t viewport_y;
    uint32_t dirty;
    uint32_t flags;
    uint32_t reserved;
    uint64_t row_id;
    uint64_t hash;
} GuiFrameRow;

typedef struct GuiFrameCell {
    uint32_t grapheme_offset;
    uint32_t grapheme_len;
    uint32_t fg_rgb;
    uint32_t bg_rgb;
    uint32_t underline_rgb;
    uint32_t style_flags;
    uint32_t cell_width;
    uint32_t hyperlink_id;
} GuiFrameCell;

typedef struct GuiImagePlacement {
    uint64_t image_id;
    uint64_t generation;
    uint32_t protocol;
    uint32_t layer;
    int32_t z;
    uint32_t placement_id;
    int32_t kitty_kind;
    int32_t viewport_col;
    int32_t viewport_row;
    uint32_t grid_cols;
    uint32_t grid_rows;
    uint32_t offset_x;
    uint32_t offset_y;
    uint32_t pixel_w;
    uint32_t pixel_h;
    uint32_t source_x;
    uint32_t source_y;
    uint32_t source_w;
    uint32_t source_h;
} GuiImagePlacement;

typedef struct GuiFrameView {
    uint32_t struct_size;
    uint32_t abi_version;
    uint32_t dirty;
    uint32_t flags;
    uint16_t cols;
    uint16_t rows;
    uint16_t cursor_x;
    uint16_t cursor_y;
    uint32_t cursor_style;
    uint32_t cursor_flags;
    uint32_t default_bg;
    uint32_t default_fg;
    uint32_t cursor_color;
    uint64_t scrollbar_total;
    uint64_t scrollbar_offset;
    uint64_t scrollbar_len;
    uint64_t revision;
    uint64_t selection_hash;
    uint64_t search_total;
    uint64_t search_selected;
    size_t row_count;
    size_t cell_count;
    size_t strings_len;
    size_t image_count;
    const GuiFrameRow* row_items;
    const GuiFrameCell* cell_items;
    const uint8_t* strings;
    const GuiImagePlacement* images;
} GuiFrameView;

enum {
    GUI_EVENT_NONE = 0,
    GUI_EVENT_OUTPUT_DIRTY = 1,
    GUI_EVENT_TITLE_CHANGED = 2,
    GUI_EVENT_PWD_CHANGED = 3,
    GUI_EVENT_BELL = 4,
    GUI_EVENT_EXITED = 5,
    GUI_EVENT_SEMANTIC_PROMPT = 6,
    GUI_EVENT_CLIPBOARD_WRITE = 7,
    GUI_EVENT_COMMAND_FINISHED = 8,
    GUI_EVENT_PROGRESS = 9,
    GUI_EVENT_DESKTOP_NOTIFICATION = 10,
    GUI_EVENT_PROGRAM_STATUS = 11,
    GUI_EVENT_RESIZE_WINDOW = 12,
    GUI_EVENT_SEARCH_UPDATED = 13,
    GUI_EVENT_RESET = 14
};

typedef struct GuiEvent {
    uint32_t kind;
    uint32_t flags;
    int64_t a;
    int64_t b;
    uint32_t title_offset;
    uint32_t title_len;
    uint32_t body_offset;
    uint32_t body_len;
} GuiEvent;

typedef struct GuiEventsView {
    uint32_t struct_size;
    uint32_t count;
    uint64_t dropped;
    size_t strings_len;
    const GuiEvent* events;
    const uint8_t* strings;
} GuiEventsView;

typedef void (*GuiOnWakeFn)(void* userdata, uint64_t revision);
typedef void (*GuiWriteOutputFn)(void* userdata, const uint8_t* data, size_t len);

typedef struct GuiClipboardString {
    const uint8_t* ptr;
    size_t len;
} GuiClipboardString;

typedef struct GuiClipboardContent {
    GuiClipboardString mime;
    GuiClipboardString data;
} GuiClipboardContent;

typedef struct GuiClipboardReadReq {
    int32_t location;
    const GuiClipboardString* mimes;
    size_t mimes_len;
    int32_t list;
    GuiClipboardString name;
    int32_t granted;
    int32_t can_remember;
} GuiClipboardReadReq;

typedef struct GuiClipboardReadReply {
    int32_t result;
    const GuiClipboardContent* contents;
    size_t contents_len;
    const GuiClipboardString* available;
    size_t available_len;
    int32_t remember;
} GuiClipboardReadReply;

typedef struct GuiClipboardWriteReq {
    int32_t location;
    const GuiClipboardContent* contents;
    size_t contents_len;
    GuiClipboardString name;
    int32_t granted;
    int32_t can_remember;
} GuiClipboardWriteReq;

typedef struct GuiClipboardWriteReply {
    int32_t result;
    int32_t remember;
} GuiClipboardWriteReply;

typedef int32_t (*GuiClipboardReadFn)(void* userdata, const GuiClipboardReadReq* req,
                                      GuiClipboardReadReply* reply);
typedef int32_t (*GuiClipboardWriteFn)(void* userdata, const GuiClipboardWriteReq* req,
                                       GuiClipboardWriteReply* reply);

/* struct_size == 32 is the legacy prefix (no clipboard callbacks);
 * struct_size == 48 (or 0, treated as current) is the full callback table.
 * Readers must only inspect fields covered by struct_size. */
typedef struct GuiCallbacks {
    uint32_t struct_size;
    uint32_t version;
    void* userdata;
    GuiOnWakeFn on_wake;
    GuiWriteOutputFn write_output;
    GuiClipboardReadFn clipboard_read;
    GuiClipboardWriteFn clipboard_write;
} GuiCallbacks;

typedef int32_t (*GuiPngDecodeFn)(void* userdata, const uint8_t* png, size_t png_len,
                                  uint32_t* out_w, uint32_t* out_h,
                                  uint8_t* rgba_dst, size_t rgba_cap,
                                  size_t* out_rgba_len);

typedef struct GuiPngDecoder {
    uint32_t struct_size;
    void* userdata;
    GuiPngDecodeFn decode;
} GuiPngDecoder;

typedef struct GuiFitRect {
    float x;
    float y;
    float width;
    float height;
} GuiFitRect;

enum {
    GUI_KEY_MODIFIER_CTRL = 0,
    GUI_KEY_MODIFIER_ALT = 1,
    GUI_KEY_MODIFIER_SHIFT = 2,
    GUI_KEY_MODIFIER_SUPER = 3
};

enum {
    GUI_QUOTE_POSIX_SHELL = 0,
    GUI_QUOTE_WINDOWS_DOUBLE = 1
};

GUI_EXPORT uint32_t gui_core_abi_version(void);
GUI_EXPORT int32_t gui_core_ghostty_version(uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_last_error_copy(uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_sys_set_png_decoder(const GuiPngDecoder* decoder);

GUI_EXPORT int32_t gui_config_create(uint64_t* out_handle);
GUI_EXPORT int32_t gui_config_parse(const uint8_t* text, size_t len, uint64_t* out_handle);
GUI_EXPORT int32_t gui_config_retain(uint64_t handle);
GUI_EXPORT int32_t gui_config_release(uint64_t handle);
GUI_EXPORT int32_t gui_config_set(uint64_t handle, const uint8_t* key, size_t key_len,
                                 const uint8_t* value, size_t value_len);
GUI_EXPORT int32_t gui_config_add(uint64_t handle, const uint8_t* key, size_t key_len,
                                 const uint8_t* value, size_t value_len);
GUI_EXPORT int32_t gui_config_remove(uint64_t handle, const uint8_t* key, size_t key_len);
/* index == SIZE_MAX selects the last value; otherwise 0-based. */
GUI_EXPORT int32_t gui_config_get(uint64_t handle, const uint8_t* key, size_t key_len,
                                 size_t index, uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_config_encode(uint64_t handle, uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_config_apply_overrides(uint64_t handle, const uint8_t* text, size_t len);

GUI_EXPORT int32_t gui_session_create(uint64_t config_handle, const uint8_t* snapshot,
                                     size_t snapshot_len, uint16_t cols, uint16_t rows,
                                     const GuiCallbacks* callbacks, uint64_t* out_handle);
GUI_EXPORT int32_t gui_session_retain(uint64_t handle);
GUI_EXPORT int32_t gui_session_release(uint64_t handle);
/* Clears all host callbacks (wake, write-output, clipboard read/write).
 * Returns GUI_STATUS_OK only after cleanup is complete: new callbacks are rejected and no
 * callback invocation remains in flight. If called from inside one of this session's own
 * callbacks, returns GUI_STATUS_PENDING instead of waiting on itself; cleanup is deferred
 * until the last in-flight callback returns. Calling again from outside a callback waits for
 * that completion and returns GUI_STATUS_OK. */
GUI_EXPORT int32_t gui_session_clear_callbacks(uint64_t handle);
GUI_EXPORT int32_t gui_session_stop(uint64_t handle);

GUI_EXPORT int32_t gui_session_start_pty(uint64_t handle, const uint8_t* command, size_t command_len,
                                        const uint8_t* cwd, size_t cwd_len,
                                        const uint8_t* term, size_t term_len,
                                        uint16_t cols, uint16_t rows,
                                        uint32_t cell_w_px, uint32_t cell_h_px,
                                        int32_t integration_mode,
                                        const uint8_t* integration_features, size_t features_len);
GUI_EXPORT int32_t gui_session_feed_pty_output(uint64_t handle, const uint8_t* data, size_t len);
GUI_EXPORT int32_t gui_session_notify_exit(uint64_t handle, int32_t exit_code);
GUI_EXPORT int32_t gui_session_write_input(uint64_t handle, const uint8_t* data, size_t len);
GUI_EXPORT int32_t gui_session_drain_output_bytes(uint64_t handle, uint8_t* dst, size_t cap, size_t* out_len);

GUI_EXPORT int32_t gui_session_feed_vt(uint64_t handle, const uint8_t* data, size_t len);
GUI_EXPORT int32_t gui_session_resize(uint64_t handle, uint16_t cols, uint16_t rows,
                                     uint32_t cell_w_px, uint32_t cell_h_px);
GUI_EXPORT int32_t gui_session_is_running(uint64_t handle, int32_t* out_running);
GUI_EXPORT int32_t gui_session_exit_code(uint64_t handle, int32_t* out_code);
GUI_EXPORT int32_t gui_session_process_id(uint64_t handle, uint32_t* out_pid);
GUI_EXPORT int32_t gui_session_revision(uint64_t handle, uint64_t* out_revision);
GUI_EXPORT int32_t gui_session_working_directory(uint64_t handle, uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_session_has_child_process(uint64_t handle, int32_t* out_has_child);
GUI_EXPORT int32_t gui_session_command_running(uint64_t handle, int32_t* out_running);
GUI_EXPORT int32_t gui_session_at_prompt(uint64_t handle, int32_t* out_at_prompt);
GUI_EXPORT int32_t gui_session_mode(uint64_t handle, uint16_t mode, int32_t* out_set);
GUI_EXPORT int32_t gui_session_wait_change(uint64_t handle, uint32_t timeout_ms, uint64_t* out_revision);

GUI_EXPORT int32_t gui_session_send_key(uint64_t handle, int32_t key, uint32_t mods, uint32_t action,
                                       const uint8_t* utf8, size_t utf8_len,
                                       uint32_t unshifted_codepoint);
GUI_EXPORT int32_t gui_session_encode_mouse(uint64_t handle, int32_t action, int32_t button,
                                           uint32_t mods, float cell_x, float cell_y,
                                           uint8_t* dst, size_t cap, size_t* out_len,
                                           int32_t* out_encoded);
GUI_EXPORT int32_t gui_session_paste_text(uint64_t handle, const uint8_t* text, size_t len);

GUI_EXPORT int32_t gui_session_set_selection(uint64_t handle, uint16_t start_x, uint16_t start_y,
                                            uint16_t end_x, uint16_t end_y);
GUI_EXPORT int32_t gui_session_clear_selection(uint64_t handle);
GUI_EXPORT int32_t gui_session_has_selection(uint64_t handle, int32_t* out_has);
GUI_EXPORT int32_t gui_session_copy_selection(uint64_t handle, uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_session_format(uint64_t handle, uint32_t emit_kind, int32_t selection_only,
                                     uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_session_hyperlink_at(uint64_t handle, uint16_t col, uint16_t row,
                                           uint8_t* dst, size_t cap, size_t* out_len);

GUI_EXPORT int32_t gui_session_scroll_delta(uint64_t handle, int64_t rows);
GUI_EXPORT int32_t gui_session_scroll_to(uint64_t handle, uint64_t row);
GUI_EXPORT int32_t gui_session_scroll_prompt(uint64_t handle, int64_t delta);
GUI_EXPORT int32_t gui_session_scroll_to_top(uint64_t handle);
GUI_EXPORT int32_t gui_session_scroll_to_bottom(uint64_t handle);
GUI_EXPORT int32_t gui_session_scrollbar(uint64_t handle, GuiScrollbar* out);

GUI_EXPORT int32_t gui_session_search_set(uint64_t handle, const uint8_t* needle, size_t needle_len);
/* forward: non-zero selects next match, zero selects previous match; scan runs to completion. */
GUI_EXPORT int32_t gui_session_search_step(uint64_t handle, int32_t forward);
GUI_EXPORT int32_t gui_session_search_stats(uint64_t handle, uint64_t* out_total, uint64_t* out_selected);

GUI_EXPORT int32_t gui_session_apply_theme(uint64_t handle, const GuiTheme* theme);
GUI_EXPORT int32_t gui_session_set_minimum_contrast(uint64_t handle, float ratio);
GUI_EXPORT int32_t gui_session_set_scrollback_limits(uint64_t handle, size_t max_bytes, size_t max_lines);
GUI_EXPORT int32_t gui_session_set_kitty_image_limit(uint64_t handle, size_t bytes);
GUI_EXPORT int32_t gui_session_set_title_report(uint64_t handle, int32_t enabled);
GUI_EXPORT int32_t gui_session_set_clipboard_text(uint64_t handle, const uint8_t* text, size_t len);

GUI_EXPORT int32_t gui_session_acquire_frame(uint64_t handle, uint64_t* out_frame);
GUI_EXPORT int32_t gui_frame_view(uint64_t frame, GuiFrameView* out_view);
GUI_EXPORT int32_t gui_frame_retain(uint64_t frame);
GUI_EXPORT int32_t gui_frame_release(uint64_t frame);

GUI_EXPORT int32_t gui_session_kitty_image_info(uint64_t handle, uint64_t image_id,
                                               uint32_t* out_w, uint32_t* out_h,
                                               uint32_t* out_format, uint64_t* out_generation,
                                               size_t* out_pixel_len);
GUI_EXPORT int32_t gui_session_copy_kitty_image_pixels(uint64_t handle, uint64_t image_id,
                                                      uint8_t* dst, size_t cap, size_t* out_len);

GUI_EXPORT int32_t gui_session_snapshot_encode(uint64_t handle, uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_snapshot_to_vt(const uint8_t* snapshot, size_t snapshot_len,
                                     uint8_t* dst, size_t cap, size_t* out_len);

GUI_EXPORT int32_t gui_session_poll_events(uint64_t handle, uint64_t* out_events);
GUI_EXPORT int32_t gui_events_view(uint64_t events, GuiEventsView* out_view);
GUI_EXPORT int32_t gui_events_retain(uint64_t events);
GUI_EXPORT int32_t gui_events_release(uint64_t events);

GUI_EXPORT int32_t gui_contrast_raise(uint32_t fg_rgb, uint32_t bg_rgb, float minimum, uint32_t* out_fg_rgb);
GUI_EXPORT int32_t gui_contrast_ratio(uint32_t fg_rgb, uint32_t bg_rgb, double* out_ratio);
GUI_EXPORT int32_t gui_kitty_image_fit(float box_x, float box_y, float box_w, float box_h,
                                      float src_w, float src_h, float scale, GuiFitRect* out_rect);
GUI_EXPORT int32_t gui_key_remap_match(const uint8_t* rules, size_t rules_len, int32_t from_modifier,
                                      int32_t right, int32_t* out_modifier);
GUI_EXPORT int32_t gui_clipboard_html_from_plain(const uint8_t* text, size_t len,
                                                uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_clipboard_trim_trailing_spaces(const uint8_t* text, size_t len,
                                                     uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_clipboard_is_unsafe_paste(const uint8_t* text, size_t len, int32_t* out_unsafe);
GUI_EXPORT int32_t gui_clipboard_quote_path(const uint8_t* path, size_t path_len, int32_t style,
                                           uint8_t* dst, size_t cap, size_t* out_len);


typedef struct GuiProgramStatus {
    uint32_t struct_size;
    int32_t state;
    int32_t kind;
    int32_t progress;
    uint32_t active;
    uint32_t reserved;
} GuiProgramStatus;

/* M1 session extensions:
 * - GUI_EVENT_DESKTOP_NOTIFICATION: title/body strings carry the notification.
 * - GUI_EVENT_RESIZE_WINDOW: a = columns, b = rows (flags = tag).
 * - GUI_EVENT_PROGRAM_STATUS: a = state, b = progress (-1 when absent), flags = kind,
 *   title = title string, body = message string. Also query via program_status APIs.
 * - program_status_text which: 0 = title, 1 = message, 2 = app, 3 = id.
 * - kitty_animation_tick sets *out_playing = 1 and *out_next_ms on active animations.
 */
GUI_EXPORT int32_t gui_session_set_enquiry_response(uint64_t handle, const uint8_t* text, size_t len);
GUI_EXPORT int32_t gui_session_set_osc_color_report_format(uint64_t handle, const uint8_t* format, size_t len);
GUI_EXPORT int32_t gui_session_program_status(uint64_t handle, GuiProgramStatus* out_status);
GUI_EXPORT int32_t gui_session_program_status_text(uint64_t handle, int32_t which,
                                                   uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_session_kitty_animation_tick(uint64_t handle, uint64_t now_ms,
                                                    uint64_t* out_next_ms, int32_t* out_playing);
GUI_EXPORT int32_t gui_session_set_owner_attached(uint64_t handle, int32_t attached);
GUI_EXPORT int32_t gui_session_set_kitty_image_options(uint64_t handle, uint64_t storage_limit,
                                                     int32_t file_enabled,
                                                     const uint8_t* temp_dir, size_t temp_dir_len,
                                                     int32_t shared_mem_enabled);
GUI_EXPORT int32_t gui_session_set_mode_default(uint64_t handle, uint16_t mode, int32_t enabled);
GUI_EXPORT int32_t gui_session_set_selection_screen(uint64_t handle, uint16_t start_x, uint32_t start_y,
                                                    uint16_t end_x, uint32_t end_y);
GUI_EXPORT int32_t gui_session_selection_screen_cells(uint64_t handle, uint16_t* out_start_x,
                                                      uint32_t* out_start_y, uint16_t* out_end_x,
                                                      uint32_t* out_end_y);
GUI_EXPORT int32_t gui_session_cursor_cell(uint64_t handle, uint16_t* out_x, uint16_t* out_y);
GUI_EXPORT int32_t gui_session_kitty_keyboard_flags(uint64_t handle, uint32_t* out_flags);
GUI_EXPORT int32_t gui_session_mouse_tracking_active(uint64_t handle, int32_t* out_active);
GUI_EXPORT int32_t gui_session_search_tick(uint64_t handle, int64_t budget_ms, int32_t* out_complete);
GUI_EXPORT int32_t gui_session_set_xt_checksum(uint64_t handle, int32_t report, uint8_t extension);
GUI_EXPORT int32_t gui_session_set_clipboard_policies(uint64_t handle, int32_t read_allowed,
                                                      int32_t write_allowed, uint64_t write_limit_bytes);
GUI_EXPORT int32_t gui_session_send_key_ex(uint64_t handle, int32_t key, uint32_t mods,
                                           uint32_t action, const uint8_t* utf8, size_t utf8_len,
                                           uint32_t unshifted_codepoint, uint32_t consumed_mods);
GUI_EXPORT int32_t gui_session_encode_mouse_ex(uint64_t handle, int32_t action, int32_t button,
                                               uint32_t mods, float position_x, float position_y,
                                               uint32_t screen_width, uint32_t screen_height,
                                               uint32_t cell_width, uint32_t cell_height,
                                               uint32_t padding_left, uint32_t padding_top,
                                               uint32_t padding_right, uint32_t padding_bottom,
                                               int32_t any_button_pressed, uint8_t* dst, size_t cap,
                                               size_t* out_len, int32_t* out_encoded);
GUI_EXPORT int32_t gui_session_set_selection_rect(uint64_t handle, uint16_t start_x,
                                                  uint16_t start_y, uint16_t end_x,
                                                  uint16_t end_y, int32_t rectangle,
                                                  int32_t* out_ok);
GUI_EXPORT int32_t gui_session_set_selection_screen_rect(uint64_t handle, uint16_t start_x,
                                                         uint32_t start_y, uint16_t end_x,
                                                         uint32_t end_y, int32_t rectangle,
                                                         int32_t* out_ok);
GUI_EXPORT int32_t gui_session_select_word(uint64_t handle, uint16_t col, uint32_t row,
                                           const uint32_t* boundaries, size_t boundaries_len,
                                           int32_t* out_ok);
GUI_EXPORT int32_t gui_session_select_word_between(uint64_t handle, uint16_t start_col,
                                                   uint32_t start_row, uint16_t end_col,
                                                   uint32_t end_row, const uint32_t* boundaries,
                                                   size_t boundaries_len, int32_t* out_ok);
GUI_EXPORT int32_t gui_session_select_words_between(uint64_t handle, uint16_t start_col,
                                                    uint32_t start_row, uint16_t end_col,
                                                    uint32_t end_row, const uint32_t* boundaries,
                                                    size_t boundaries_len, int32_t* out_ok);
GUI_EXPORT int32_t gui_session_select_line(uint64_t handle, uint16_t row, uint16_t col,
                                           int32_t semantic_prompt_boundary, int32_t* out_ok);
GUI_EXPORT int32_t gui_session_select_all(uint64_t handle, int32_t* out_ok);
GUI_EXPORT int32_t gui_session_select_output(uint64_t handle, uint16_t col, uint32_t row,
                                             int32_t* out_ok);
GUI_EXPORT int32_t gui_session_adjust_selection(uint64_t handle, int32_t adjustment,
                                                int32_t* out_ok);
GUI_EXPORT int32_t gui_session_selection_viewport_range(uint64_t handle, uint16_t cols,
                                                        uint16_t rows, uint32_t* out_location,
                                                        uint32_t* out_length);
GUI_EXPORT int32_t gui_session_selection_top_left_cell(uint64_t handle, uint16_t* out_col,
                                                       uint32_t* out_row);
GUI_EXPORT int32_t gui_session_scroll_to_selection(uint64_t handle);

typedef struct GuiSelectionGestureOutcome {
    int32_t produced_selection;
    int32_t cleared_selection;
    int32_t click_count;
    int32_t dragged;
    int32_t autoscroll;
    int32_t behavior;
} GuiSelectionGestureOutcome;

GUI_EXPORT int32_t gui_session_selection_gesture_press(
    uint64_t handle, double position_x, double position_y, uint64_t time_ns,
    int32_t ctrl_or_super, uint32_t columns, uint32_t rows, uint32_t cell_width,
    uint32_t cell_height, uint32_t padding_left, uint32_t padding_top,
    uint32_t screen_height, uint64_t repeat_interval_ns, const uint32_t* boundaries,
    size_t boundaries_len, GuiSelectionGestureOutcome* out);
GUI_EXPORT int32_t gui_session_selection_gesture_drag(
    uint64_t handle, double position_x, double position_y, int32_t rectangle,
    uint32_t columns, uint32_t rows, uint32_t cell_width, uint32_t cell_height,
    uint32_t padding_left, uint32_t padding_top, uint32_t screen_height,
    const uint32_t* boundaries, size_t boundaries_len, GuiSelectionGestureOutcome* out);
GUI_EXPORT int32_t gui_session_selection_gesture_autoscroll_tick(
    uint64_t handle, double position_x, double position_y, int32_t rectangle,
    uint32_t columns, uint32_t rows, uint32_t cell_width, uint32_t cell_height,
    uint32_t padding_left, uint32_t padding_top, uint32_t screen_height,
    const uint32_t* boundaries, size_t boundaries_len, GuiSelectionGestureOutcome* out);
GUI_EXPORT int32_t gui_session_selection_gesture_release(
    uint64_t handle, int32_t has_position, double position_x, double position_y,
    uint32_t columns, uint32_t rows, uint32_t cell_width, uint32_t cell_height,
    uint32_t padding_left, uint32_t padding_top, uint32_t screen_height,
    GuiSelectionGestureOutcome* out);
GUI_EXPORT int32_t gui_session_selection_gesture_deep_press(
    uint64_t handle, const uint32_t* boundaries, size_t boundaries_len,
    GuiSelectionGestureOutcome* out);
GUI_EXPORT int32_t gui_session_selection_gesture_reset(uint64_t handle);
GUI_EXPORT int32_t gui_session_selection_gesture_state(
    uint64_t handle, GuiSelectionGestureOutcome* out);
GUI_EXPORT int32_t gui_session_format_full(uint64_t handle, uint32_t emit_kind,
                                           int32_t selection_only, int32_t history_only,
                                           int32_t trim, int32_t unwrap, uint8_t* dst, size_t cap,
                                           size_t* out_len);
typedef struct GuiMemoryUsage {
    int32_t compression_supported;
    int32_t reserved;
    uint64_t primary_pages;
    uint64_t primary_virtual_bytes;
    uint64_t primary_resident_bytes;
    uint64_t primary_compressed_pages;
    uint64_t primary_compressed_bytes;
    uint64_t primary_image_bytes;
    uint64_t alternate_pages;
    uint64_t alternate_virtual_bytes;
    uint64_t alternate_resident_bytes;
    uint64_t alternate_compressed_pages;
    uint64_t alternate_compressed_bytes;
    uint64_t alternate_image_bytes;
} GuiMemoryUsage;

typedef struct GuiPromptCell {
    int32_t semantic;
    int32_t wide;
    int32_t has_text;
} GuiPromptCell;

GUI_EXPORT int32_t gui_session_set_xtversion(uint64_t handle, const uint8_t* input, size_t len);
GUI_EXPORT int32_t gui_session_set_terminfo_name(uint64_t handle, const uint8_t* input, size_t len);
GUI_EXPORT int32_t gui_session_scrollback_rows(uint64_t handle, size_t* out_value);
GUI_EXPORT int32_t gui_session_total_rows(uint64_t handle, size_t* out_value);
GUI_EXPORT int32_t gui_session_scrollback_max_bytes(uint64_t handle, uint64_t* out_value);
GUI_EXPORT int32_t gui_session_scrollback_max_lines(uint64_t handle, uint64_t* out_value);
GUI_EXPORT int32_t gui_session_clipboard_write_limit(uint64_t handle, uint64_t* out_value);
GUI_EXPORT int32_t gui_session_memory_usage(uint64_t handle, GuiMemoryUsage* out);
GUI_EXPORT int32_t gui_session_compression_activity_token(uint64_t handle, uint64_t* out_value);
GUI_EXPORT int32_t gui_session_compress_scrollback(uint64_t handle, int32_t mode,
                                                  int32_t* out_status, int32_t* out_result);
GUI_EXPORT int32_t gui_session_kitty_image_options(uint64_t handle, uint64_t* out_storage_limit,
                                                  int32_t* out_file_enabled, uint8_t* dst,
                                                  size_t cap, size_t* out_len,
                                                  int32_t* out_shared_memory);
GUI_EXPORT int32_t gui_session_mouse_shape(uint64_t handle, int32_t* out_shape);
GUI_EXPORT int32_t gui_session_active_screen(uint64_t handle, int32_t* out_screen);
GUI_EXPORT int32_t gui_session_cursor_at_prompt(uint64_t handle, int32_t* out_prompt);
GUI_EXPORT int32_t gui_session_cursor_screen_cell(uint64_t handle, uint16_t* out_col,
                                                  uint32_t* out_row);
GUI_EXPORT int32_t gui_session_viewport_to_screen(uint64_t handle, uint16_t col, uint32_t row,
                                                  uint16_t* out_col, uint32_t* out_row);
GUI_EXPORT int32_t gui_session_output_bottom_pin(uint64_t handle, uint16_t cols, uint16_t rows,
                                                 uint64_t* out_node, uint32_t* out_x,
                                                 uint32_t* out_y);
GUI_EXPORT int32_t gui_session_prompt_row_info(uint64_t handle, uint32_t screen_y, uint16_t cols,
                                               int32_t* out_wrap, int32_t* out_wrap_continuation,
                                               int32_t* out_semantic_prompt,
                                               GuiPromptCell* out_cells, size_t cells_cap);
GUI_EXPORT int32_t gui_session_color_scheme_report(uint64_t handle, int32_t light,
                                                   uint8_t* dst, size_t cap, size_t* out_len);

/* Wave-2 pure helpers:
 * - modifier physical_bits: bit0 Shift, 1 Control, 2 Alt, 3 Super, 4 LShift, 5 RShift,
 *   6 LCtrl, 7 RCtrl, 8 LAlt, 9 RAlt, 10 LSuper, 11 RSuper.
 * - palette_match_ranges writes (start, length) uint32 pairs in UTF-16 code units;
 *   pair_capacity/out_pair_count are measured in pairs, not uint32 elements.
 * - launch_arguments_parse input is one argument per line; output is a UTF-8 JSON object.
 * - color_report_apply sets out_suppressed = 1 when the whole reply is suppressed.
 */
GUI_EXPORT int32_t gui_modifier_chord(const uint8_t* rules, size_t rules_len,
                                     uint32_t physical_bits, uint32_t* out_mods);
GUI_EXPORT int32_t gui_font_feature_name(const uint8_t* text, size_t len,
                                        uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_font_feature_parse(const uint8_t* text, size_t len,
                                         uint32_t* out_tag, uint32_t* out_parameter,
                                         int32_t* out_ok);
GUI_EXPORT int32_t gui_link_path_resolve(const uint8_t* text, size_t text_len,
                                        const uint8_t* cwd, size_t cwd_len,
                                        uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_palette_matches(const uint8_t* display, size_t dlen,
                                      const uint8_t* english, size_t elen,
                                      const uint8_t* query, size_t qlen,
                                      int32_t* out_match);
GUI_EXPORT int32_t gui_palette_compare_labels(const uint8_t* left, size_t llen,
                                              const uint8_t* right, size_t rlen,
                                              int32_t* out_cmp);
GUI_EXPORT int32_t gui_palette_match_ranges(const uint8_t* text, size_t tlen,
                                            const uint8_t* query, size_t qlen,
                                            uint32_t* out_pairs, size_t pair_capacity,
                                            size_t* out_pair_count);
GUI_EXPORT int32_t gui_launch_arguments_parse(const uint8_t* args_lines, size_t len,
                                              uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_color_report_apply(const uint8_t* data, size_t len,
                                          const uint8_t* format, size_t format_len,
                                          uint8_t* dst, size_t cap, size_t* out_len,
                                          int32_t* out_suppressed);
GUI_EXPORT int32_t gui_restore_without_dividers(const uint8_t* text, size_t len,
                                                uint8_t* dst, size_t cap, size_t* out_len);

/* ---- macOS front-end models shared with the Swift app ---- */

typedef struct GuiRgb {
    uint8_t r;
    uint8_t g;
    uint8_t b;
} GuiRgb;

typedef struct GuiRgba {
    uint8_t a;
    uint8_t r;
    uint8_t g;
    uint8_t b;
} GuiRgba;

typedef struct GuiThemeState {
    uint8_t light;
    uint8_t window_light;
    uint8_t custom;
    uint8_t design;
    GuiRgb background;
    GuiRgb foreground;
    GuiRgb accent_normal;
    GuiRgb accent_bright;
} GuiThemeState;

typedef struct GuiKeyRemapEntry {
    int32_t from;
    int32_t to;
    uint8_t from_right;
    uint8_t to_right;
} GuiKeyRemapEntry;

typedef struct GuiKeyModState {
    uint8_t shift;
    uint8_t ctrl;
    uint8_t alt;
    uint8_t super_key;
    uint8_t caps_lock;
    uint8_t num_lock;
    uint8_t shift_right;
    uint8_t ctrl_right;
    uint8_t alt_right;
    uint8_t super_right;
} GuiKeyModState;

GUI_EXPORT int32_t gui_strings_get(int32_t language, const char *key, size_t key_len,
                                   char *dst, size_t cap, size_t *out_len);
GUI_EXPORT int32_t gui_strings_go_to_tab(int32_t language, int32_t slot,
                                         char *dst, size_t cap, size_t *out_len);
GUI_EXPORT int32_t gui_action_catalog_json(int32_t language,
                                           char *dst, size_t cap, size_t *out_len);

GUI_EXPORT GuiRgba gui_theme_token_rgba(int32_t token, const GuiThemeState *state,
                                        int32_t arg_int, double arg_double);
GUI_EXPORT GuiRgb gui_theme_token_rgb(int32_t token, const GuiThemeState *state,
                                      int32_t arg_int, double arg_double);
GUI_EXPORT double gui_theme_perceived_luminance(GuiRgb color);
GUI_EXPORT GuiRgb gui_theme_mix(GuiRgb from, GuiRgb to, double amount);
GUI_EXPORT GuiRgba gui_theme_tint(uint8_t alpha, GuiRgb color);
GUI_EXPORT GuiRgba gui_theme_over(GuiRgba top, GuiRgba bottom);
GUI_EXPORT int32_t gui_theme_design_palette(int32_t light, GuiRgb *out_palette);
GUI_EXPORT int32_t gui_theme_palette_default(GuiRgb *out_palette);
GUI_EXPORT int32_t gui_theme_palette_generate(const GuiRgb *base_colors,
                                              const uint64_t *skip_words,
                                              GuiRgb background, GuiRgb foreground,
                                              int32_t harmonious, GuiRgb *out_palette);
GUI_EXPORT double gui_mac_contrast_luminance(GuiRgb color);
GUI_EXPORT double gui_mac_contrast_ratio(GuiRgb first, GuiRgb second);
GUI_EXPORT GuiRgb gui_mac_contrast_raise(GuiRgb foreground, GuiRgb background, double minimum);
GUI_EXPORT int32_t gui_color_parse(const char *text, size_t len, GuiRgb *out);

GUI_EXPORT int32_t gui_mac_config_parse(const char *text, size_t text_len,
                                        const char *base_dir, size_t base_dir_len,
                                        const char *file, size_t file_len,
                                        const char *theme_dirs_json, size_t theme_dirs_len,
                                        const char *base_config_json, size_t base_config_len,
                                        char *dst, size_t cap, size_t *out_len);
GUI_EXPORT int32_t gui_mac_config_load(const char *path, size_t path_len,
                                       const char *theme_dirs_json, size_t theme_dirs_len,
                                       char *dst, size_t cap, size_t *out_len);

#define GUI_PARSE_INVALID_ESCAPE 10
#define GUI_PARSE_INVALID_UNICODE 11
#define GUI_PARSE_INVALID_UTF8 12
GUI_EXPORT int32_t gui_config_string_parse_bytes(const char *text, size_t len,
                                                 char *dst, size_t cap, size_t *out_len);
GUI_EXPORT int32_t gui_config_string_parse_string(const char *text, size_t len,
                                                  char *dst, size_t cap, size_t *out_len);
GUI_EXPORT int32_t gui_config_string_parse_codepoints(const char *text, size_t len,
                                                      uint32_t *dst, size_t cap, size_t *out_len);

GUI_EXPORT uint64_t gui_program_status_create(void);
GUI_EXPORT void gui_program_status_destroy(uint64_t handle);
GUI_EXPORT int32_t gui_program_status_count(uint64_t handle);
GUI_EXPORT int32_t gui_program_status_apply(uint64_t handle, int32_t state, int32_t kind,
                                            int32_t progress,
                                            const char *id, size_t id_len,
                                            const char *app, size_t app_len,
                                            const char *title, size_t title_len,
                                            const char *message, size_t message_len,
                                            int32_t *out_changed);
GUI_EXPORT int32_t gui_program_status_clear(uint64_t handle, const char *id, size_t id_len,
                                            int32_t *out_changed);
GUI_EXPORT int32_t gui_program_status_current_json(uint64_t handle,
                                                   char *dst, size_t cap, size_t *out_len);

GUI_EXPORT int32_t gui_keybind_apply_config(const char *state_json, size_t state_len,
                                            const char *raw, size_t raw_len,
                                            char *dst, size_t cap, size_t *out_len);
GUI_EXPORT int32_t gui_keybind_parse_triggers_json(const char *input, size_t input_len,
                                                   const char *separator, size_t separator_len,
                                                   char *dst, size_t cap, size_t *out_len);
GUI_EXPORT int32_t gui_keybind_parse_trigger_json(const char *input, size_t input_len,
                                                  char *dst, size_t cap, size_t *out_len);
GUI_EXPORT int32_t gui_keybind_parse_key_json(const char *part, size_t part_len,
                                              char *dst, size_t cap, size_t *out_len);
GUI_EXPORT uint32_t gui_keybind_fold(uint32_t codepoint);
GUI_EXPORT int32_t gui_keybind_key_name(int32_t key, char *dst, size_t cap, size_t *out_len);
GUI_EXPORT int32_t gui_keybind_w3c_name(int32_t key, char *dst, size_t cap, size_t *out_len);
GUI_EXPORT uint32_t gui_keybind_us_layout_codepoint(int32_t key);

GUI_EXPORT int32_t gui_keyremap_apply_config(const char *entries_json, size_t entries_len,
                                             const char *raw, size_t raw_len,
                                             char *dst, size_t cap, size_t *out_len);
GUI_EXPORT void gui_keyremap_apply_state(const GuiKeyRemapEntry *entries, size_t count,
                                         const GuiKeyModState *state, GuiKeyModState *out_state);

#ifdef __cplusplus
}
#endif

#endif

#include "gui_core_keys_wave3.h"
#include "gui_core_text_theme.h"

#include "gui_core_ghostty_types.h"
