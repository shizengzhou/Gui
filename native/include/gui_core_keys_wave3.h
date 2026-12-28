#ifndef GUI_CORE_KEYS_WAVE3_H
#define GUI_CORE_KEYS_WAVE3_H

#include "gui_core.h"

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Wave-3 Keys C ABI:
 * - gui_key_to_ghostty / gui_terminal_key_from_ghostty mirror KeyMap.cs.
 * - ActionCatalog rows are addressed by 0-based index into ActionCatalog.All.
 *   gui_action_catalog_field field_id: 0 = Id, 1 = Label (vertical_tabs selects
 *   layout wording), 2 = Hint. gui_action_find returns GUI_STATUS_OK with the
 *   row index, or GUI_STATUS_EMPTY when no row has that exact ordinal id.
 * - Keybinds instances are immutable after creation from raw "keybind" values
 *   (the strings stored in Config.Values["keybind"]), joined by '\n' with no
 *   trailing separator. Each handle is reference-counted with retain/release.
 * - String-list inputs and outputs are sequences of NUL-terminated UTF-8
 *   strings: "item1\0item2\0" (len = total byte count including NULs); an empty
 *   list has len == 0. String-list outputs encode:
 *     * default_action_ids / canonical_chords / chords: one string per item
 *     * effective / global: alternating (chord, action) pairs, two NUL-terminated
 *       strings per pair
 *     * keybind_edit results: one rewritten line per item
 * - Keybind tables parameters take `has_tables` (0 => C# tables=null, 1 => list
 *   decoded from `tables`/`tables_len` NUL-terminated strings). `can_mode` for
 *   canPerform is: 0 = null predicate, 1 = always true, 2 = always false,
 *   3 = action is in the NUL-terminated `can_list` set.
 * - Resolve packed output is "<action>\0<table>" (empty field when absent,
 *   gated by has_action / has_table). Step packed output is
 *   "<action>\0<next>\0<table>" (has_action gates action; next is always a
 *   non-null string, empty unless Pending; has_table gates table).
 */

typedef struct GuiActionRowMeta {
    int32_t group;        /* ActionGroup 0..6, or -1 when null */
    int32_t scope;        /* ActionScope: 0 Window, 1 Surface */
    int32_t precondition; /* ActionPrecondition 0..7 */
    int32_t in_palette;   /* 1 true, 0 false */
} GuiActionRowMeta;

typedef struct GuiKeybindOutcome {
    int32_t kind;         /* Resolve: KeybindMatch 0 None, 1 Action, 2 Unbound;
                             Step: KeybindStep 0 None, 1 Pending, 2 Action, 3 Miss */
    int32_t performable;  /* KeybindMatchInfo.Performable */
    int32_t all;          /* KeybindMatchInfo.All */
    int32_t unconsumed;   /* KeybindMatchInfo.Unconsumed */
    int32_t has_table;    /* 1 when KeybindMatchInfo.Table != null */
    int32_t has_action;   /* 1 when action != null */
    int32_t reserved;     /* reserved, always 0 */
    int32_t reserved2;    /* reserved, always 0 */
} GuiKeybindOutcome;

#ifndef __cplusplus
_Static_assert(sizeof(GuiActionRowMeta) == 16, "GuiActionRowMeta size");
_Static_assert(sizeof(GuiKeybindOutcome) == 32, "GuiKeybindOutcome size");
#endif

/* KeyMap / TerminalKey */
GUI_EXPORT int32_t gui_key_to_ghostty(int32_t terminal_key, int32_t* out_ghostty_key);
GUI_EXPORT int32_t gui_terminal_key_from_ghostty(int32_t ghostty_key, int32_t* out_terminal_key);
GUI_EXPORT int32_t gui_key_is_text_key(int32_t key, int32_t* out_bool);
GUI_EXPORT int32_t gui_key_is_modifier_key(int32_t key, int32_t* out_bool);

/* ActionCatalog */
GUI_EXPORT size_t gui_action_catalog_count(void);
GUI_EXPORT int32_t gui_action_catalog_meta(size_t index, GuiActionRowMeta* out);
GUI_EXPORT int32_t gui_action_catalog_field(size_t index, int32_t field_id, int32_t vertical_tabs,
                                           uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT size_t gui_action_catalog_group_count(void);
GUI_EXPORT int32_t gui_action_catalog_group(size_t index, int32_t* out_group,
                                           uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_action_find(const uint8_t* id, size_t id_len, size_t* out_index);
GUI_EXPORT int32_t gui_action_is_surface(const uint8_t* action, size_t len, int32_t* out_bool);

/* Keybinds static helpers */
GUI_EXPORT int32_t gui_keybinds_format(int32_t mods, int32_t terminal_key, uint32_t codepoint,
                                       uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybinds_display(const uint8_t* chord, size_t chord_len,
                                        uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybinds_is_default_chord(const uint8_t* chord, size_t chord_len, int32_t* out_bool);
GUI_EXPORT int32_t gui_keybinds_default_action_ids(uint8_t* dst, size_t cap, size_t* out_len);

/* Keybinds handle lifetime and flags */
GUI_EXPORT int32_t gui_keybinds_create_from_lines(const uint8_t* lines_blob, size_t lines_len,
                                                  uint64_t* out_handle);
GUI_EXPORT int32_t gui_keybinds_retain(uint64_t handle);
GUI_EXPORT int32_t gui_keybinds_release(uint64_t handle);
GUI_EXPORT int32_t gui_keybinds_has_codepoints(uint64_t handle, int32_t* out_bool);
GUI_EXPORT int32_t gui_keybinds_cleared(uint64_t handle, int32_t* out_bool);
GUI_EXPORT int32_t gui_keybinds_has_all(uint64_t handle, int32_t* out_bool);
GUI_EXPORT int32_t gui_keybinds_has_performable(uint64_t handle, int32_t* out_bool);
GUI_EXPORT int32_t gui_keybinds_has_table(uint64_t handle, const uint8_t* name, size_t name_len,
                                          int32_t* out_bool);

/* Keybinds queries */
GUI_EXPORT int32_t gui_keybinds_label(uint64_t handle,
                                      const uint8_t* action_id, size_t action_id_len,
                                      const uint8_t* fallback, size_t fallback_len,
                                      uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybinds_canonical_chords(uint64_t handle,
                                                 const uint8_t* action_id, size_t action_id_len,
                                                 uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybinds_chords(uint64_t handle,
                                       const uint8_t* action_id, size_t action_id_len,
                                       uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybinds_action_for_chord(uint64_t handle,
                                                 const uint8_t* chord, size_t chord_len,
                                                 uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybinds_effective(uint64_t handle, uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybinds_global(uint64_t handle, uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybinds_resolve(uint64_t handle, int32_t mods, int32_t terminal_key,
                                        uint32_t codepoint,
                                        const uint8_t* tables, size_t tables_len, int32_t has_tables,
                                        int32_t can_mode, const uint8_t* can_list, size_t can_list_len,
                                        GuiKeybindOutcome* out,
                                        uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybinds_step(uint64_t handle, int32_t has_pending,
                                     const uint8_t* pending, size_t pending_len,
                                     int32_t mods, int32_t terminal_key, uint32_t codepoint,
                                     const uint8_t* tables, size_t tables_len, int32_t has_tables,
                                     int32_t can_mode, const uint8_t* can_list, size_t can_list_len,
                                     GuiKeybindOutcome* out,
                                     uint8_t* dst, size_t cap, size_t* out_len);

/* KeybindEdit */
GUI_EXPORT int32_t gui_keybind_edit_set_binding(const uint8_t* lines, size_t lines_len,
                                                const uint8_t* action, size_t action_len,
                                                int32_t has_old, const uint8_t* old_chord, size_t old_chord_len,
                                                int32_t has_chord, const uint8_t* chord, size_t chord_len,
                                                uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_keybind_edit_steal_binding(const uint8_t* lines, size_t lines_len,
                                                  const uint8_t* owner, size_t owner_len,
                                                  const uint8_t* action, size_t action_len,
                                                  int32_t has_old, const uint8_t* old_chord, size_t old_chord_len,
                                                  const uint8_t* chord, size_t chord_len,
                                                  uint8_t* dst, size_t cap, size_t* out_len);

#ifdef __cplusplus
}
#endif

#endif
