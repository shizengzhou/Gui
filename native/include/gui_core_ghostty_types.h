#ifndef GUI_CORE_GHOSTTY_TYPES_H
#define GUI_CORE_GHOSTTY_TYPES_H

#include <limits.h>
#include <stdbool.h>
#include <stdint.h>

#define GHOSTTY_ENUM_MAX_VALUE INT_MAX
#define GHOSTTY_ENUM_TYPED


/* Minimal Ghostty C enum/constant compatibility surface for Swift. */


typedef enum GHOSTTY_ENUM_TYPED {
    /** Operation completed successfully */
    GHOSTTY_SUCCESS = 0,
    /** Operation failed due to failed allocation */
    GHOSTTY_OUT_OF_MEMORY = -1,
    /**
     * An argument is not valid.
     *
     * For example, a NULL pointer where a value is required, an enum value
     * that is out of range, or a sized struct whose size is too small.
     * When a key is involved, this means the library knows the key but a
     * value passed with it is wrong. Compare GHOSTTY_UNSUPPORTED.
     */
    GHOSTTY_INVALID_VALUE = -2,
    /** Operation failed because the provided buffer was too small */
    GHOSTTY_OUT_OF_SPACE = -3,
    /** The requested value has no value */
    GHOSTTY_NO_VALUE = -4,
    /** Operation failed while reading from or writing to external I/O */
    GHOSTTY_IO_ERROR = -5,
    /** Operation failed because encoded input exceeded a configured limit */
    GHOSTTY_LIMIT_EXCEEDED = -6,
    /**
     * Operation was rejected by a safety check (e.g. pasted text that could
     * inject commands). Nothing was done. Confirm with the person using your terminal and retry
     * with the operation's allow flag set.
     */
    GHOSTTY_REJECTED = -7,
    /**
     * This library cannot do what was asked.
     *
     * Returned by the functions that read or write values by key when the
     * key is newer than the library. Nothing is read or written. This
     * usually means the program was built with a newer header than the
     * library it is running with. Check for it to fall back gracefully, as
     * shown in @ref values-older-libraries.
     *
     * Also returned by every function of an optional feature that this
     * build leaves out. For example, ghostty_snapshot_encode() returns it
     * when the library was built without the `%snapshot` feature. See
     * @ref features.
     */
    GHOSTTY_UNSUPPORTED = -8,
    GHOSTTY_RESULT_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyResult;


typedef enum GHOSTTY_ENUM_TYPED {
    /** Key was released */
    GHOSTTY_KEY_ACTION_RELEASE = 0,
    /** Key was pressed */
    GHOSTTY_KEY_ACTION_PRESS = 1,
    /** Key is being repeated (held down) */
    GHOSTTY_KEY_ACTION_REPEAT = 2,
    GHOSTTY_KEY_ACTION_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyKeyAction;


typedef enum GHOSTTY_ENUM_TYPED {
    GHOSTTY_KEY_UNIDENTIFIED = 0,

    // Writing System Keys (W3C § 3.1.1)
    GHOSTTY_KEY_BACKQUOTE = 1,
    GHOSTTY_KEY_BACKSLASH = 2,
    GHOSTTY_KEY_BRACKET_LEFT = 3,
    GHOSTTY_KEY_BRACKET_RIGHT = 4,
    GHOSTTY_KEY_COMMA = 5,
    GHOSTTY_KEY_DIGIT_0 = 6,
    GHOSTTY_KEY_DIGIT_1 = 7,
    GHOSTTY_KEY_DIGIT_2 = 8,
    GHOSTTY_KEY_DIGIT_3 = 9,
    GHOSTTY_KEY_DIGIT_4 = 10,
    GHOSTTY_KEY_DIGIT_5 = 11,
    GHOSTTY_KEY_DIGIT_6 = 12,
    GHOSTTY_KEY_DIGIT_7 = 13,
    GHOSTTY_KEY_DIGIT_8 = 14,
    GHOSTTY_KEY_DIGIT_9 = 15,
    GHOSTTY_KEY_EQUAL = 16,
    GHOSTTY_KEY_INTL_BACKSLASH = 17,
    GHOSTTY_KEY_INTL_RO = 18,
    GHOSTTY_KEY_INTL_YEN = 19,
    GHOSTTY_KEY_A = 20,
    GHOSTTY_KEY_B = 21,
    GHOSTTY_KEY_C = 22,
    GHOSTTY_KEY_D = 23,
    GHOSTTY_KEY_E = 24,
    GHOSTTY_KEY_F = 25,
    GHOSTTY_KEY_G = 26,
    GHOSTTY_KEY_H = 27,
    GHOSTTY_KEY_I = 28,
    GHOSTTY_KEY_J = 29,
    GHOSTTY_KEY_K = 30,
    GHOSTTY_KEY_L = 31,
    GHOSTTY_KEY_M = 32,
    GHOSTTY_KEY_N = 33,
    GHOSTTY_KEY_O = 34,
    GHOSTTY_KEY_P = 35,
    GHOSTTY_KEY_Q = 36,
    GHOSTTY_KEY_R = 37,
    GHOSTTY_KEY_S = 38,
    GHOSTTY_KEY_T = 39,
    GHOSTTY_KEY_U = 40,
    GHOSTTY_KEY_V = 41,
    GHOSTTY_KEY_W = 42,
    GHOSTTY_KEY_X = 43,
    GHOSTTY_KEY_Y = 44,
    GHOSTTY_KEY_Z = 45,
    GHOSTTY_KEY_MINUS = 46,
    GHOSTTY_KEY_PERIOD = 47,
    GHOSTTY_KEY_QUOTE = 48,
    GHOSTTY_KEY_SEMICOLON = 49,
    GHOSTTY_KEY_SLASH = 50,

    // Functional Keys (W3C § 3.1.2)
    GHOSTTY_KEY_ALT_LEFT = 51,
    GHOSTTY_KEY_ALT_RIGHT = 52,
    GHOSTTY_KEY_BACKSPACE = 53,
    GHOSTTY_KEY_CAPS_LOCK = 54,
    GHOSTTY_KEY_CONTEXT_MENU = 55,
    GHOSTTY_KEY_CONTROL_LEFT = 56,
    GHOSTTY_KEY_CONTROL_RIGHT = 57,
    GHOSTTY_KEY_ENTER = 58,
    GHOSTTY_KEY_META_LEFT = 59,
    GHOSTTY_KEY_META_RIGHT = 60,
    GHOSTTY_KEY_SHIFT_LEFT = 61,
    GHOSTTY_KEY_SHIFT_RIGHT = 62,
    GHOSTTY_KEY_SPACE = 63,
    GHOSTTY_KEY_TAB = 64,
    GHOSTTY_KEY_CONVERT = 65,
    GHOSTTY_KEY_KANA_MODE = 66,
    GHOSTTY_KEY_NON_CONVERT = 67,

    // Control Pad Section (W3C § 3.2)
    GHOSTTY_KEY_DELETE = 68,
    GHOSTTY_KEY_END = 69,
    GHOSTTY_KEY_HELP = 70,
    GHOSTTY_KEY_HOME = 71,
    GHOSTTY_KEY_INSERT = 72,
    GHOSTTY_KEY_PAGE_DOWN = 73,
    GHOSTTY_KEY_PAGE_UP = 74,

    // Arrow Pad Section (W3C § 3.3)
    GHOSTTY_KEY_ARROW_DOWN = 75,
    GHOSTTY_KEY_ARROW_LEFT = 76,
    GHOSTTY_KEY_ARROW_RIGHT = 77,
    GHOSTTY_KEY_ARROW_UP = 78,

    // Numpad Section (W3C § 3.4)
    GHOSTTY_KEY_NUM_LOCK = 79,
    GHOSTTY_KEY_NUMPAD_0 = 80,
    GHOSTTY_KEY_NUMPAD_1 = 81,
    GHOSTTY_KEY_NUMPAD_2 = 82,
    GHOSTTY_KEY_NUMPAD_3 = 83,
    GHOSTTY_KEY_NUMPAD_4 = 84,
    GHOSTTY_KEY_NUMPAD_5 = 85,
    GHOSTTY_KEY_NUMPAD_6 = 86,
    GHOSTTY_KEY_NUMPAD_7 = 87,
    GHOSTTY_KEY_NUMPAD_8 = 88,
    GHOSTTY_KEY_NUMPAD_9 = 89,
    GHOSTTY_KEY_NUMPAD_ADD = 90,
    GHOSTTY_KEY_NUMPAD_BACKSPACE = 91,
    GHOSTTY_KEY_NUMPAD_CLEAR = 92,
    GHOSTTY_KEY_NUMPAD_CLEAR_ENTRY = 93,
    GHOSTTY_KEY_NUMPAD_COMMA = 94,
    GHOSTTY_KEY_NUMPAD_DECIMAL = 95,
    GHOSTTY_KEY_NUMPAD_DIVIDE = 96,
    GHOSTTY_KEY_NUMPAD_ENTER = 97,
    GHOSTTY_KEY_NUMPAD_EQUAL = 98,
    GHOSTTY_KEY_NUMPAD_MEMORY_ADD = 99,
    GHOSTTY_KEY_NUMPAD_MEMORY_CLEAR = 100,
    GHOSTTY_KEY_NUMPAD_MEMORY_RECALL = 101,
    GHOSTTY_KEY_NUMPAD_MEMORY_STORE = 102,
    GHOSTTY_KEY_NUMPAD_MEMORY_SUBTRACT = 103,
    GHOSTTY_KEY_NUMPAD_MULTIPLY = 104,
    GHOSTTY_KEY_NUMPAD_PAREN_LEFT = 105,
    GHOSTTY_KEY_NUMPAD_PAREN_RIGHT = 106,
    GHOSTTY_KEY_NUMPAD_SUBTRACT = 107,
    GHOSTTY_KEY_NUMPAD_SEPARATOR = 108,
    GHOSTTY_KEY_NUMPAD_UP = 109,
    GHOSTTY_KEY_NUMPAD_DOWN = 110,
    GHOSTTY_KEY_NUMPAD_RIGHT = 111,
    GHOSTTY_KEY_NUMPAD_LEFT = 112,
    GHOSTTY_KEY_NUMPAD_BEGIN = 113,
    GHOSTTY_KEY_NUMPAD_HOME = 114,
    GHOSTTY_KEY_NUMPAD_END = 115,
    GHOSTTY_KEY_NUMPAD_INSERT = 116,
    GHOSTTY_KEY_NUMPAD_DELETE = 117,
    GHOSTTY_KEY_NUMPAD_PAGE_UP = 118,
    GHOSTTY_KEY_NUMPAD_PAGE_DOWN = 119,

    // Function Section (W3C § 3.5)
    GHOSTTY_KEY_ESCAPE = 120,
    GHOSTTY_KEY_F1 = 121,
    GHOSTTY_KEY_F2 = 122,
    GHOSTTY_KEY_F3 = 123,
    GHOSTTY_KEY_F4 = 124,
    GHOSTTY_KEY_F5 = 125,
    GHOSTTY_KEY_F6 = 126,
    GHOSTTY_KEY_F7 = 127,
    GHOSTTY_KEY_F8 = 128,
    GHOSTTY_KEY_F9 = 129,
    GHOSTTY_KEY_F10 = 130,
    GHOSTTY_KEY_F11 = 131,
    GHOSTTY_KEY_F12 = 132,
    GHOSTTY_KEY_F13 = 133,
    GHOSTTY_KEY_F14 = 134,
    GHOSTTY_KEY_F15 = 135,
    GHOSTTY_KEY_F16 = 136,
    GHOSTTY_KEY_F17 = 137,
    GHOSTTY_KEY_F18 = 138,
    GHOSTTY_KEY_F19 = 139,
    GHOSTTY_KEY_F20 = 140,
    GHOSTTY_KEY_F21 = 141,
    GHOSTTY_KEY_F22 = 142,
    GHOSTTY_KEY_F23 = 143,
    GHOSTTY_KEY_F24 = 144,
    GHOSTTY_KEY_F25 = 145,
    GHOSTTY_KEY_FN = 146,
    GHOSTTY_KEY_FN_LOCK = 147,
    GHOSTTY_KEY_PRINT_SCREEN = 148,
    GHOSTTY_KEY_SCROLL_LOCK = 149,
    GHOSTTY_KEY_PAUSE = 150,

    // Media Keys (W3C § 3.6)
    GHOSTTY_KEY_BROWSER_BACK = 151,
    GHOSTTY_KEY_BROWSER_FAVORITES = 152,
    GHOSTTY_KEY_BROWSER_FORWARD = 153,
    GHOSTTY_KEY_BROWSER_HOME = 154,
    GHOSTTY_KEY_BROWSER_REFRESH = 155,
    GHOSTTY_KEY_BROWSER_SEARCH = 156,
    GHOSTTY_KEY_BROWSER_STOP = 157,
    GHOSTTY_KEY_EJECT = 158,
    GHOSTTY_KEY_LAUNCH_APP_1 = 159,
    GHOSTTY_KEY_LAUNCH_APP_2 = 160,
    GHOSTTY_KEY_LAUNCH_MAIL = 161,
    GHOSTTY_KEY_MEDIA_PLAY_PAUSE = 162,
    GHOSTTY_KEY_MEDIA_SELECT = 163,
    GHOSTTY_KEY_MEDIA_STOP = 164,
    GHOSTTY_KEY_MEDIA_TRACK_NEXT = 165,
    GHOSTTY_KEY_MEDIA_TRACK_PREVIOUS = 166,
    GHOSTTY_KEY_POWER = 167,
    GHOSTTY_KEY_SLEEP = 168,
    GHOSTTY_KEY_AUDIO_VOLUME_DOWN = 169,
    GHOSTTY_KEY_AUDIO_VOLUME_MUTE = 170,
    GHOSTTY_KEY_AUDIO_VOLUME_UP = 171,
    GHOSTTY_KEY_WAKE_UP = 172,

    // Legacy, Non-standard, and Special Keys (W3C § 3.7)
    GHOSTTY_KEY_COPY = 173,
    GHOSTTY_KEY_CUT = 174,
    GHOSTTY_KEY_PASTE = 175,
    GHOSTTY_KEY_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyKey;


typedef enum GHOSTTY_ENUM_TYPED {
  GHOSTTY_MOUSE_SHAPE_DEFAULT = 0,
  GHOSTTY_MOUSE_SHAPE_CONTEXT_MENU = 1,
  GHOSTTY_MOUSE_SHAPE_HELP = 2,
  GHOSTTY_MOUSE_SHAPE_POINTER = 3,
  GHOSTTY_MOUSE_SHAPE_PROGRESS = 4,
  GHOSTTY_MOUSE_SHAPE_WAIT = 5,
  GHOSTTY_MOUSE_SHAPE_CELL = 6,
  GHOSTTY_MOUSE_SHAPE_CROSSHAIR = 7,
  GHOSTTY_MOUSE_SHAPE_TEXT = 8,
  GHOSTTY_MOUSE_SHAPE_VERTICAL_TEXT = 9,
  GHOSTTY_MOUSE_SHAPE_ALIAS = 10,
  GHOSTTY_MOUSE_SHAPE_COPY = 11,
  GHOSTTY_MOUSE_SHAPE_MOVE = 12,
  GHOSTTY_MOUSE_SHAPE_NO_DROP = 13,
  GHOSTTY_MOUSE_SHAPE_NOT_ALLOWED = 14,
  GHOSTTY_MOUSE_SHAPE_GRAB = 15,
  GHOSTTY_MOUSE_SHAPE_GRABBING = 16,
  GHOSTTY_MOUSE_SHAPE_ALL_SCROLL = 17,
  GHOSTTY_MOUSE_SHAPE_COL_RESIZE = 18,
  GHOSTTY_MOUSE_SHAPE_ROW_RESIZE = 19,
  GHOSTTY_MOUSE_SHAPE_N_RESIZE = 20,
  GHOSTTY_MOUSE_SHAPE_E_RESIZE = 21,
  GHOSTTY_MOUSE_SHAPE_S_RESIZE = 22,
  GHOSTTY_MOUSE_SHAPE_W_RESIZE = 23,
  GHOSTTY_MOUSE_SHAPE_NE_RESIZE = 24,
  GHOSTTY_MOUSE_SHAPE_NW_RESIZE = 25,
  GHOSTTY_MOUSE_SHAPE_SE_RESIZE = 26,
  GHOSTTY_MOUSE_SHAPE_SW_RESIZE = 27,
  GHOSTTY_MOUSE_SHAPE_EW_RESIZE = 28,
  GHOSTTY_MOUSE_SHAPE_NS_RESIZE = 29,
  GHOSTTY_MOUSE_SHAPE_NESW_RESIZE = 30,
  GHOSTTY_MOUSE_SHAPE_NWSE_RESIZE = 31,
  GHOSTTY_MOUSE_SHAPE_ZOOM_IN = 32,
  GHOSTTY_MOUSE_SHAPE_ZOOM_OUT = 33,
  GHOSTTY_MOUSE_SHAPE_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyMouseShape;


typedef enum GHOSTTY_ENUM_TYPED {
  /** Mouse button was pressed. */
  GHOSTTY_MOUSE_ACTION_PRESS = 0,

  /** Mouse button was released. */
  GHOSTTY_MOUSE_ACTION_RELEASE = 1,

  /** Mouse moved. */
  GHOSTTY_MOUSE_ACTION_MOTION = 2,
  GHOSTTY_MOUSE_ACTION_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyMouseAction;


typedef enum GHOSTTY_ENUM_TYPED {
  GHOSTTY_MOUSE_BUTTON_UNKNOWN = 0,
  GHOSTTY_MOUSE_BUTTON_LEFT = 1,
  GHOSTTY_MOUSE_BUTTON_RIGHT = 2,
  GHOSTTY_MOUSE_BUTTON_MIDDLE = 3,
  GHOSTTY_MOUSE_BUTTON_FOUR = 4,
  GHOSTTY_MOUSE_BUTTON_FIVE = 5,
  GHOSTTY_MOUSE_BUTTON_SIX = 6,
  GHOSTTY_MOUSE_BUTTON_SEVEN = 7,
  GHOSTTY_MOUSE_BUTTON_EIGHT = 8,
  GHOSTTY_MOUSE_BUTTON_NINE = 9,
  GHOSTTY_MOUSE_BUTTON_TEN = 10,
  GHOSTTY_MOUSE_BUTTON_ELEVEN = 11,
  GHOSTTY_MOUSE_BUTTON_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyMouseButton;


typedef enum GHOSTTY_ENUM_TYPED {
    GHOSTTY_COLOR_SCHEME_LIGHT = 0,
    GHOSTTY_COLOR_SCHEME_DARK = 1,
    GHOSTTY_COLOR_SCHEME_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyColorScheme;


typedef enum GHOSTTY_ENUM_TYPED {
  /** Plain text (no escape sequences). */
  GHOSTTY_FORMATTER_FORMAT_PLAIN = 0,

  /** VT sequences preserving colors, styles, URLs, etc. */
  GHOSTTY_FORMATTER_FORMAT_VT = 1,

  /** HTML with inline styles. */
  GHOSTTY_FORMATTER_FORMAT_HTML = 2,
  GHOSTTY_FORMATTER_FORMAT_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyFormatterFormat;


typedef enum GHOSTTY_ENUM_TYPED {
  /** The standard system clipboard. */
  GHOSTTY_CLIPBOARD_LOCATION_STANDARD = 0,

  /** The selection clipboard. */
  GHOSTTY_CLIPBOARD_LOCATION_SELECTION = 1,

  /** The primary selection clipboard. */
  GHOSTTY_CLIPBOARD_LOCATION_PRIMARY = 2,
  GHOSTTY_CLIPBOARD_LOCATION_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyClipboardLocation;


typedef enum GHOSTTY_ENUM_TYPED {
  /** The clipboard was read; the reply carries its contents. */
  GHOSTTY_CLIPBOARD_READ_RESULT_SUCCESS = 0,

  /** The clipboard read was denied by policy or the user. */
  GHOSTTY_CLIPBOARD_READ_RESULT_DENIED = 1,

  /** You cannot read this clipboard. */
  GHOSTTY_CLIPBOARD_READ_RESULT_UNSUPPORTED = 2,

  /** The clipboard is temporarily unavailable. */
  GHOSTTY_CLIPBOARD_READ_RESULT_BUSY = 3,

  /** Reading the clipboard failed due to an I/O error. */
  GHOSTTY_CLIPBOARD_READ_RESULT_IO_ERROR = 4,
  GHOSTTY_CLIPBOARD_READ_RESULT_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyClipboardReadResult;


typedef enum GHOSTTY_ENUM_TYPED {
  /** The clipboard write completed successfully. */
  GHOSTTY_CLIPBOARD_WRITE_RESULT_SUCCESS = 0,

  /** The clipboard write was denied by policy or the user. */
  GHOSTTY_CLIPBOARD_WRITE_RESULT_DENIED = 1,

  /** The destination or one or more representations are unsupported. */
  GHOSTTY_CLIPBOARD_WRITE_RESULT_UNSUPPORTED = 2,

  /** The clipboard is temporarily unavailable. */
  GHOSTTY_CLIPBOARD_WRITE_RESULT_BUSY = 3,

  /** One or more representations contain invalid data. */
  GHOSTTY_CLIPBOARD_WRITE_RESULT_INVALID_DATA = 4,

  /** The clipboard write failed due to an I/O error. */
  GHOSTTY_CLIPBOARD_WRITE_RESULT_IO_ERROR = 5,
  GHOSTTY_CLIPBOARD_WRITE_RESULT_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyClipboardWriteResult;


typedef enum GHOSTTY_ENUM_TYPED {
  /** Perform one bounded compression step suitable for idle scheduling. */
  GHOSTTY_TERMINAL_COMPRESSION_MODE_INCREMENTAL = 0,

  /** Synchronously inspect every currently eligible page. */
  GHOSTTY_TERMINAL_COMPRESSION_MODE_FULL = 1,
  GHOSTTY_TERMINAL_COMPRESSION_MODE_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyTerminalCompressionMode;


typedef enum GHOSTTY_ENUM_TYPED {
  /** Retained-mapping reclamation is unavailable on this target. */
  GHOSTTY_TERMINAL_COMPRESSION_RESULT_UNSUPPORTED = 0,

  /** More incremental compression work remains. */
  GHOSTTY_TERMINAL_COMPRESSION_RESULT_PENDING = 1,

  /** The pass has no continuation to schedule. */
  GHOSTTY_TERMINAL_COMPRESSION_RESULT_COMPLETE = 2,
  GHOSTTY_TERMINAL_COMPRESSION_RESULT_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyTerminalCompressionResult;


typedef enum GHOSTTY_ENUM_TYPED {
  /** The primary (normal) screen. */
  GHOSTTY_TERMINAL_SCREEN_PRIMARY = 0,

  /** The alternate screen. */
  GHOSTTY_TERMINAL_SCREEN_ALTERNATE = 1,
  GHOSTTY_TERMINAL_SCREEN_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyTerminalScreen;


typedef enum GHOSTTY_ENUM_TYPED {
  /** At rest, waiting for the user's next instruction. For example, an
   * interactive tool sitting at its own prompt. */
  GHOSTTY_PROGRAM_STATUS_STATE_IDLE = 0,

  /** Running on its own. The report may include a progress percentage. */
  GHOSTTY_PROGRAM_STATUS_STATE_WORKING = 1,

  /** Finished a piece of work, and the result is ready for the user to
   * look at. */
  GHOSTTY_PROGRAM_STATUS_STATE_DONE = 2,

  /** Can't continue until the user does something. `kind` says what the
   * program needs and `message` says why. The report may include a
   * progress percentage. */
  GHOSTTY_PROGRAM_STATUS_STATE_BLOCKED = 3,

  /** Failed and stopped. */
  GHOSTTY_PROGRAM_STATUS_STATE_ERROR = 4,

  /** Not a real state. Remove the record with this report's id and every
   * record beneath it. If the id is empty, remove every record. */
  GHOSTTY_PROGRAM_STATUS_STATE_CLEAR = 5,
  GHOSTTY_PROGRAM_STATUS_STATE_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyProgramStatusState;


typedef enum GHOSTTY_ENUM_TYPED {
  /** No prompt cells in this row. */
  GHOSTTY_ROW_SEMANTIC_NONE = 0,

  /** Prompt cells exist and this is a primary prompt line. */
  GHOSTTY_ROW_SEMANTIC_PROMPT = 1,

  /** Prompt cells exist and this is a continuation line. */
  GHOSTTY_ROW_SEMANTIC_PROMPT_CONTINUATION = 2,
  GHOSTTY_ROW_SEMANTIC_MAX_VALUE = GHOSTTY_ENUM_MAX_VALUE,
} GhosttyRowSemanticPrompt;


typedef uint16_t GhosttyMods;
#define GHOSTTY_MODS_SHIFT (1 << 0)
#define GHOSTTY_MODS_CTRL (1 << 1)
#define GHOSTTY_MODS_ALT (1 << 2)
#define GHOSTTY_MODS_SUPER (1 << 3)
#define GHOSTTY_MODS_CAPS_LOCK (1 << 4)
#define GHOSTTY_MODS_NUM_LOCK (1 << 5)
#define GHOSTTY_MODS_SHIFT_SIDE (1 << 6)
#define GHOSTTY_MODS_CTRL_SIDE (1 << 7)
#define GHOSTTY_MODS_ALT_SIDE (1 << 8)
#define GHOSTTY_MODS_SUPER_SIDE (1 << 9)


typedef uint16_t GhosttyMode;
static inline GhosttyMode ghostty_mode_new(uint16_t value, bool ansi) {
    return (GhosttyMode)((value & 0x7FFF) | ((uint16_t)ansi << 15));
}


typedef struct {
  /** Total size of the scrollable area in rows. */
  uint64_t total;

  /** Offset into the total area that the viewport is at. */
  uint64_t offset;

  /** Length of the visible area in rows. */
  uint64_t len;
} GhosttyTerminalScrollbar;


#endif
