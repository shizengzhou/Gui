#ifndef GUI_CORE_H
#define GUI_CORE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define GUI_CORE_ABI_VERSION 1u

typedef enum GuiStatus {
    GUI_STATUS_OK = 0,
    GUI_STATUS_EMPTY = 1,
    GUI_STATUS_BUFFER_TOO_SMALL = 2,
    GUI_STATUS_INVALID_ARG = 3,
    GUI_STATUS_INVALID_HANDLE = 4,
    GUI_STATUS_UNSUPPORTED = 5,
    GUI_STATUS_INTERNAL = 6
} GuiStatus;

/* 0 = English, 1 = Simplified Chinese (matches Gui.Language). */
typedef enum GuiLanguage {
    GUI_LANGUAGE_ENGLISH = 0,
    GUI_LANGUAGE_CHINESE = 1
} GuiLanguage;

/*
 * Conventions shared by all functions below:
 * - Strings are UTF-8, passed as (ptr, len); buffers never include a NUL terminator.
 * - Variable-length outputs take (dst, cap, out_len): dst == NULL queries the required
 *   byte length in *out_len and returns GUI_STATUS_OK; a non-null dst with cap smaller
 *   than needed returns GUI_STATUS_BUFFER_TOO_SMALL and still reports the length.
 * - Returned pointers are owned by the caller and released with the matching free call.
 */

uint32_t gui_core_abi_version(void);

/* Looks up a UI string by its Swift model key (e.g. "newTab"). */
int32_t gui_strings_get(int32_t language,
                        const char *key, size_t key_len,
                        char *dst, size_t cap, size_t *out_len);

/* "Go to Tab N" / "切换到标签页 N". */
int32_t gui_strings_go_to_tab(int32_t language, int32_t slot,
                              char *dst, size_t cap, size_t *out_len);

/*
 * Action catalog as a JSON array:
 * [{"id":"new_tab","en":"New Tab","zh":"新建标签页",
 *   "enVertical":"New Tab","zhVertical":"新建标签页",
 *   "group":"tabs","scope":0,"precondition":0,"inPalette":true,"hint":"",
 *   "verticalHint":""}, ...]
 * scope: 0 = window, 1 = surface. precondition: 0 = none, 1 = selection,
 * 2 = searchActive, 3 = secondTab, 4 = secondPane, 5 = scrollUp, 6 = scrollDown,
 * 7 = tabSlot.
 */
int32_t gui_action_catalog_json(int32_t language,
                                char *dst, size_t cap, size_t *out_len);

/* ---- theme tokens and colour maths ---- */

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

enum GuiThemeToken {
    GUI_TOKEN_WINDOW_MICA = 0,
    GUI_TOKEN_SCRIM = 1,
    GUI_TOKEN_CONTENT_BG = 2,
    GUI_TOKEN_TERM_SURFACE_RGB = 3,
    GUI_TOKEN_TERM_SURFACE_BG = 4,
    GUI_TOKEN_STROKE = 5,
    GUI_TOKEN_STROKE_STRONG = 6,
    GUI_TOKEN_PANE_STROKE = 7,
    GUI_TOKEN_PANE_STROKE_HOVER = 8,
    GUI_TOKEN_PANEL_STROKE = 9,
    GUI_TOKEN_TEXT_STRONG_FOR = 10,
    GUI_TOKEN_TEXT_BODY_FOR = 11,
    GUI_TOKEN_TEXT_FAINT_FOR = 12,
    GUI_TOKEN_CHIP_HOVER_FOR = 13,
    GUI_TOKEN_TEXT_STRONG = 14,
    GUI_TOKEN_TEXT_BODY = 15,
    GUI_TOKEN_TEXT_FAINT = 16,
    GUI_TOKEN_CHIP_HOVER = 17,
    GUI_TOKEN_CHROME_TEXT_STRONG = 18,
    GUI_TOKEN_CHROME_TEXT_BODY = 19,
    GUI_TOKEN_CHROME_CHIP_HOVER = 20,
    GUI_TOKEN_CHROME_CLOSE_BUTTON_HOVER = 21,
    GUI_TOKEN_CHROME_STROKE = 22,
    GUI_TOKEN_CHROME_ICON_STRONG = 23,
    GUI_TOKEN_CHROME_ICON_BODY = 24,
    GUI_TOKEN_CHROME_ICON_FAINT = 25,
    GUI_TOKEN_PANE_ICON_STRONG = 26,
    GUI_TOKEN_PANE_ICON_FAINT = 27,
    GUI_TOKEN_CHROME_HEADER_FILL = 28,
    GUI_TOKEN_ACCENT_RGB = 29,
    GUI_TOKEN_ACCENT = 30,
    GUI_TOKEN_ACCENT_SOFT = 31,
    GUI_TOKEN_ACCENT_STROKE = 32,
    GUI_TOKEN_WARNING = 33,
    GUI_TOKEN_PROGRAM_STATUS_COLOR = 34,
    GUI_TOKEN_SETTINGS_CARD_FILL = 35,
    GUI_TOKEN_SETTINGS_FIELD_FILL = 36,
    GUI_TOKEN_SETTINGS_FIELD_HOVER = 37,
    GUI_TOKEN_SETTINGS_RAIL_FIELD_FILL = 38,
    GUI_TOKEN_SETTINGS_RAIL_FIELD_HOVER = 39,
    GUI_TOKEN_CARD_HOVER = 40,
    GUI_TOKEN_PALETTE_BG = 41,
    GUI_TOKEN_CLOSE_BUTTON_HOVER = 42,
    GUI_TOKEN_CLOSE_HOVER = 43,
    GUI_TOKEN_DANGER = 44,
    GUI_TOKEN_CAPTION_HOVER = 45,
    GUI_TOKEN_PALETTE_TINT = 46,
    GUI_TOKEN_TONE = 47
};

GuiRgba gui_theme_token_rgba(int32_t token, const GuiThemeState *state,
                             int32_t arg_int, double arg_double);
GuiRgb gui_theme_token_rgb(int32_t token, const GuiThemeState *state,
                           int32_t arg_int, double arg_double);
double gui_theme_perceived_luminance(GuiRgb color);
GuiRgb gui_theme_mix(GuiRgb from, GuiRgb to, double amount);
GuiRgba gui_theme_tint(uint8_t alpha, GuiRgb color);
GuiRgba gui_theme_over(GuiRgba top, GuiRgba bottom);
double gui_contrast_luminance(GuiRgb color);
double gui_contrast_ratio(GuiRgb first, GuiRgb second);
GuiRgb gui_contrast_raise(GuiRgb foreground, GuiRgb background, double minimum);

/* Parses #RGB/#RRGGBB/#RRGGBBAA, bare hex and X11 colour names. Returns GUI_STATUS_OK on success. */
int32_t gui_color_parse(const char *text, size_t len, GuiRgb *out);

/* ---- configuration (macOS front end) ---- */

/*
 * Parses config text on top of an optional base config JSON (for live edits). Returns a JSON
 * MacParseResult: {"config":{...},"diagnostics":[...],"keybindEntries":[...],
 * "keyRemapEntries":[...],"linkEntries":[...]}. theme_dirs_json is a JSON string array of
 * directories searched for named themes; base_config_json may be NULL.
 */
int32_t gui_config_parse(const char *text, size_t text_len,
                         const char *base_dir, size_t base_dir_len,
                         const char *file, size_t file_len,
                         const char *theme_dirs_json, size_t theme_dirs_len,
                         const char *base_config_json, size_t base_config_len,
                         char *dst, size_t cap, size_t *out_len);

/* Parses a config file (including config-file includes) and returns the same JSON shape. */
int32_t gui_config_load(const char *path, size_t path_len,
                        const char *theme_dirs_json, size_t theme_dirs_len,
                        char *dst, size_t cap, size_t *out_len);

/* ---- keybind parsing and key-remap (macOS front end) ---- */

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

/*
 * Applies one "keybind = ..." line to an optional serialized state
 * ({"leaves":[...],"nextOrder":1,"chainTarget":null}) and returns a JSON
 * MacKeybindResult: {"state":{...},"issues":[{"severity":"error","message":"..."}]}.
 * state_json may be NULL/empty to start from an empty set; an empty raw value
 * restores the macOS default keybinds.
 */
int32_t gui_keybind_apply_config(const char *state_json, size_t state_len,
                                 const char *raw, size_t raw_len,
                                 char *dst, size_t cap, size_t *out_len);

/* Parses a trigger sequence into {"triggers":[...]} or {"triggers":null}. */
int32_t gui_keybind_parse_triggers_json(const char *input, size_t input_len,
                                        const char *separator, size_t separator_len,
                                        char *dst, size_t cap, size_t *out_len);

/* Parses one trigger into {"trigger":{...}} or {"trigger":null}. */
int32_t gui_keybind_parse_trigger_json(const char *input, size_t input_len,
                                       char *dst, size_t cap, size_t *out_len);

/* Parses a single key token into {"key":{"kind":"physical","value":20}} or {"key":null}. */
int32_t gui_keybind_parse_key_json(const char *part, size_t part_len,
                                   char *dst, size_t cap, size_t *out_len);

/* Case-folds a codepoint the way keybind triggers do. */
uint32_t gui_keybind_fold(uint32_t codepoint);

/* Ghostty/W3C spelling of a physical key; returns GUI_STATUS_EMPTY when unknown. */
int32_t gui_keybind_key_name(int32_t key, char *dst, size_t cap, size_t *out_len);
int32_t gui_keybind_w3c_name(int32_t key, char *dst, size_t cap, size_t *out_len);

/* ASCII character produced by a writing-system key on the US layout (0 if none). */
uint32_t gui_keybind_us_layout_codepoint(int32_t key);

/*
 * Applies one "key-remap = from=to" line to existing entries JSON
 * ({"entries":[...]} or a raw array) and returns
 * {"entries":[...],"error":null|"..."}.
 */
int32_t gui_keyremap_apply_config(const char *entries_json, size_t entries_len,
                                  const char *raw, size_t raw_len,
                                  char *dst, size_t cap, size_t *out_len);

/* Applies the first matching remap to a modifier state. */
void gui_keyremap_apply_state(const GuiKeyRemapEntry *entries, size_t count,
                              const GuiKeyModState *state, GuiKeyModState *out_state);

/* ---- Ghostty config string escapes ---- */

#define GUI_PARSE_INVALID_ESCAPE 10
#define GUI_PARSE_INVALID_UNICODE 11
#define GUI_PARSE_INVALID_UTF8 12

int32_t gui_config_string_parse_bytes(const char *text, size_t len,
                                      char *dst, size_t cap, size_t *out_len);
int32_t gui_config_string_parse_string(const char *text, size_t len,
                                       char *dst, size_t cap, size_t *out_len);
/* out_len is the number of uint32_t codepoints. */
int32_t gui_config_string_parse_codepoints(const char *text, size_t len,
                                           uint32_t *dst, size_t cap, size_t *out_len);

/* ---- OSC 7501 program status ---- */

uint64_t gui_program_status_create(void);
void gui_program_status_destroy(uint64_t handle);
int32_t gui_program_status_count(uint64_t handle);
int32_t gui_program_status_apply(uint64_t handle, int32_t state, int32_t kind, int32_t progress,
                                 const char *id, size_t id_len,
                                 const char *app, size_t app_len,
                                 const char *title, size_t title_len,
                                 const char *message, size_t message_len,
                                 int32_t *out_changed);
int32_t gui_program_status_clear(uint64_t handle, const char *id, size_t id_len,
                                 int32_t *out_changed);
/* Returns GUI_STATUS_EMPTY when no visible record exists. */
int32_t gui_program_status_current_json(uint64_t handle,
                                        char *dst, size_t cap, size_t *out_len);

#ifdef __cplusplus
}
#endif

#endif /* GUI_CORE_H */
