#ifndef GUI_CORE_TEXT_THEME_H
#define GUI_CORE_TEXT_THEME_H

#include "gui_core.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Wave-3 Text & Theme pure rules.
 * - gui_text_surrogates_join takes and returns UTF-16 code units; its dst/cap/out_len
 *   are counted in uint16_t elements (not bytes), and *out_len is the element count.
 * - Other variable-length text inputs/outputs are UTF-8 byte buffers using the shared
 *   (dst, cap, out_len) size-query convention, with no trailing NUL.
 * - gui_theme_backdrop_resolve returns GUI_STATUS_EMPTY (1) when the warning is null;
 *   *out_kind and *out_len are still written (-1 for no backdrop kind, 0 for *out_len).
 */

#define GUI_WIDE_NARROW 0
#define GUI_WIDE_WIDE 1
#define GUI_WIDE_SPACER_TAIL 2
#define GUI_WIDE_SPACER_HEAD 3

#define GUI_BACKDROP_KIND_NONE (-1)
#define GUI_BACKDROP_KIND_ACRYLIC 0
#define GUI_BACKDROP_KIND_MICA 1
#define GUI_BACKDROP_KIND_MICA_ALT 2

typedef struct GuiTextSlice {
    const uint8_t* data;
    size_t len;
} GuiTextSlice;

GUI_EXPORT int32_t gui_text_surrogates_join(const uint16_t* units, size_t units_len,
                                            uint16_t pending, uint16_t* out_pending,
                                            uint16_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_text_emoji_asks(const uint8_t* text, size_t text_len, int32_t* out_asks);
GUI_EXPORT int32_t gui_text_wide_is_wide(const uint16_t* units, size_t units_len, int32_t* out_wide);
GUI_EXPORT int32_t gui_text_wide_span(int32_t kind, int32_t x,
                                      int32_t* out_start, int32_t* out_end);
GUI_EXPORT int32_t gui_text_wide_step(int32_t kind, int32_t x, int32_t direction, int32_t* out_step);
GUI_EXPORT int32_t gui_text_font_style_parse(const uint8_t* value, size_t value_len,
                                             int32_t bold, int32_t italic,
                                             int32_t* out_disabled, uint16_t* out_weight,
                                             int32_t* out_italic);
GUI_EXPORT int32_t gui_text_font_locale_for_fallback(const GuiTextSlice* languages,
                                                     size_t languages_len,
                                                     const uint8_t* otherwise,
                                                     size_t otherwise_len,
                                                     uint8_t* dst, size_t cap, size_t* out_len);
GUI_EXPORT int32_t gui_theme_names_equal(const uint8_t* configured, size_t configured_len,
                                         const uint8_t* name, size_t name_len,
                                         int32_t* out_equal);
GUI_EXPORT int32_t gui_theme_backdrop_resolve(const uint8_t* wanted, size_t wanted_len,
                                              int32_t windows11, int32_t mica_supported,
                                              int32_t acrylic_supported, int32_t* out_kind,
                                              uint8_t* dst, size_t cap, size_t* out_len);

#ifdef __cplusplus
}
#endif

#endif
