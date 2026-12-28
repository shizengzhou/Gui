#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "gui_core.h"

#if UINTPTR_MAX == UINT64_MAX
_Static_assert(sizeof(GuiTheme) == 1052, "GuiTheme size");
_Static_assert(sizeof(GuiScrollbar) == 24, "GuiScrollbar size");
_Static_assert(sizeof(GuiFrameRow) == 32, "GuiFrameRow size");
_Static_assert(sizeof(GuiFrameCell) == 32, "GuiFrameCell size");
_Static_assert(offsetof(GuiFrameCell, style_flags) == 20, "GuiFrameCell style_flags offset");
_Static_assert(sizeof(GuiImagePlacement) == 88, "GuiImagePlacement size");
_Static_assert(sizeof(GuiFrameView) == 168, "GuiFrameView size");
_Static_assert(offsetof(GuiFrameView, row_items) == 136, "GuiFrameView row_items offset");
_Static_assert(offsetof(GuiFrameView, cell_items) == 144, "GuiFrameView cell_items offset");
_Static_assert(offsetof(GuiFrameView, strings) == 152, "GuiFrameView strings offset");
_Static_assert(offsetof(GuiFrameView, images) == 160, "GuiFrameView images offset");
_Static_assert(sizeof(GuiEvent) == 40, "GuiEvent size");
_Static_assert(sizeof(GuiEventsView) == 40, "GuiEventsView size");
_Static_assert(sizeof(GuiCallbacks) == 48, "GuiCallbacks size");
_Static_assert(sizeof(GuiPngDecoder) == 24, "GuiPngDecoder size");
_Static_assert(sizeof(GuiFitRect) == 16, "GuiFitRect size");
#endif

static int64_t now_ms(void) {
    struct timespec ts;
    timespec_get(&ts, TIME_UTC);
    return (int64_t)ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

static void print_error(int32_t status, const char* expr);

#define CHECK_STATUS(expr) do { int32_t st_ = (expr); if (st_ != GUI_STATUS_OK) { print_error(st_, #expr); abort(); } } while (0)

static void print_error(int32_t status, const char* expr) {
    size_t needed = 0;
    gui_last_error_copy(NULL, 0, &needed);
    char* buf = (char*)malloc(needed + 1);
    if (buf && gui_last_error_copy((uint8_t*)buf, needed, &needed) == GUI_STATUS_OK) {
        buf[needed] = '\0';
        fprintf(stderr, "FAIL %s: status=%d error=%s\n", expr, (int)status, buf);
    } else {
        fprintf(stderr, "FAIL %s: status=%d\n", expr, (int)status);
    }
    free(buf);
}

static int contains_bytes(const uint8_t* hay, size_t hn, const char* needle, size_t nn) {
    if (nn == 0) return 1;
    if (hn < nn) return 0;
    for (size_t i = 0; i + nn <= hn; i++) if (memcmp(hay + i, needle, nn) == 0) return 1;
    return 0;
}

static uint8_t* copy_buf(const uint8_t* data, size_t len) {
    uint8_t* out = (uint8_t*)malloc(len + 1);
    assert(out != NULL);
    if (data != NULL && len > 0) memcpy(out, data, len);
    out[len] = 0;
    return out;
}

static void config_tests(void) {
    uint64_t cfg = 0;
    CHECK_STATUS(gui_config_create(&cfg));
    assert(cfg != 0);

    const char* text = "# comment\nfont-family = Menlo\npalette = 1=#ff0000\npalette = 2=#00ff00\n";
    CHECK_STATUS(gui_config_parse((const uint8_t*)text, strlen(text), &cfg));
    CHECK_STATUS(gui_config_release(cfg));

    uint64_t parsed = 0;
    CHECK_STATUS(gui_config_parse((const uint8_t*)text, strlen(text), &parsed));
    const char* pal_key = "palette"; const char* pal_val = "3=#0000ff"; CHECK_STATUS(gui_config_add(parsed, (const uint8_t*)pal_key, strlen(pal_key), (const uint8_t*)pal_val, strlen(pal_val)));

    size_t needed = 0;
    int32_t st = gui_config_get(parsed, (const uint8_t*)"palette", strlen("palette"), SIZE_MAX, NULL, 0, &needed);
    assert(st == GUI_STATUS_BUFFER_TOO_SMALL || st == GUI_STATUS_OK);
    uint8_t* value = copy_buf(NULL, needed + 8);
    CHECK_STATUS(gui_config_get(parsed, (const uint8_t*)"palette", strlen("palette"), SIZE_MAX, value, needed, &needed));
    value[needed] = 0;
    assert(strcmp((const char*)value, "3=#0000ff") == 0);
    free(value);

    const char* ov = "font-family=JetBrains Mono\n"; CHECK_STATUS(gui_config_apply_overrides(parsed, (const uint8_t*)ov, strlen(ov)));
    size_t enc_len = 0;
    CHECK_STATUS(gui_config_encode(parsed, NULL, 0, &enc_len));
    uint8_t* enc = copy_buf(NULL, enc_len);
    CHECK_STATUS(gui_config_encode(parsed, enc, enc_len, &enc_len));
    assert(strstr((char*)enc, "font-family") != NULL);
    assert(strstr((char*)enc, "JetBrains Mono") != NULL);
    free(enc);

    CHECK_STATUS(gui_config_retain(parsed));
    CHECK_STATUS(gui_config_release(parsed));
    CHECK_STATUS(gui_config_release(parsed));
    assert(gui_config_release(parsed) == GUI_STATUS_INVALID_HANDLE);
    assert(gui_config_get(42424242, (const uint8_t*)"a", 1, 0, NULL, 0, &needed) == GUI_STATUS_INVALID_HANDLE);
    printf("ok config\n");
}

static void pure_tests(void) {
    uint32_t raised = 0;
    CHECK_STATUS(gui_contrast_raise(0x000000u, 0xFFFFFFu, 7.0f, &raised));
    double ratio = 0.0;
    CHECK_STATUS(gui_contrast_ratio(raised, 0xFFFFFFu, &ratio));
    assert(ratio >= 6.99);

    CHECK_STATUS(gui_contrast_ratio(0x000000u, 0xFFFFFFu, &ratio));
    assert(ratio > 20.99 && ratio < 21.01);

    GuiFitRect fit;
    CHECK_STATUS(gui_kitty_image_fit(5.0f, 6.0f, 200.0f, 400.0f, 50.0f, 100.0f, 2.0f, &fit));
    assert(fit.x == 5.0f && fit.y == 6.0f);
    assert(fit.width <= 25.0f + 0.01f && fit.height <= 50.0f + 0.01f);

    const char* rules = "ctrl=super\nalt=ctrl\nleft_ctrl=alt\n";
    int32_t mapped = -1;
    CHECK_STATUS(gui_key_remap_match((const uint8_t*)rules, strlen(rules), GUI_KEY_MODIFIER_ALT, 0, &mapped));
    assert(mapped == GUI_KEY_MODIFIER_CTRL);
    CHECK_STATUS(gui_key_remap_match((const uint8_t*)rules, strlen(rules), GUI_KEY_MODIFIER_CTRL, 0, &mapped));
    assert(mapped == GUI_KEY_MODIFIER_ALT);
    CHECK_STATUS(gui_key_remap_match((const uint8_t*)rules, strlen(rules), GUI_KEY_MODIFIER_CTRL, 1, &mapped));
    assert(mapped == GUI_KEY_MODIFIER_SUPER);

    int32_t unsafe = 0;
    CHECK_STATUS(gui_clipboard_is_unsafe_paste((const uint8_t*)"a\nb", 3, &unsafe));
    assert(unsafe == 1);
    CHECK_STATUS(gui_clipboard_is_unsafe_paste((const uint8_t*)"plain", 5, &unsafe));
    assert(unsafe == 0);
    printf("ok pure\n");
}

static uint8_t host_output[8192];
static size_t host_output_len = 0;
static volatile uint64_t wake_count = 0;

static void host_on_wake(void* userdata, uint64_t revision) {
    (void)userdata;
    (void)revision;
    wake_count++;
}

static void host_write_output(void* userdata, const uint8_t* data, size_t len) {
    (void)userdata;
    if (host_output_len + len <= sizeof(host_output)) {
        memcpy(host_output + host_output_len, data, len);
        host_output_len += len;
    }
}

static uint64_t self_clear_handle = 0;
static int32_t self_clear_status = -1;
static volatile int self_clear_calls = 0;

static void host_on_wake_self_clear(void* userdata, uint64_t revision) {
    (void)userdata;
    (void)revision;
    self_clear_calls++;
    self_clear_status = gui_session_clear_callbacks(self_clear_handle);
}

static void headless_session_tests(void) {
    GuiCallbacks cb = {0};
    cb.struct_size = sizeof(cb);
    cb.on_wake = host_on_wake;
    cb.write_output = host_write_output;
    host_output_len = 0;

    uint64_t s = 0;
    CHECK_STATUS(gui_session_create(0, NULL, 0, 80, 24, &cb, &s));
    assert(s != 0);

    const char* colored = "hello \u4e16\u754c\r\n\033[38;2;255;0;0;1mRED\033[0m "; CHECK_STATUS(gui_session_feed_vt(s, (const uint8_t*)colored, strlen(colored)));
    const char* rest = "\x1b]0;SmokeTitle\x07\x1b]8;;https://example.test/a\x07LINK\x1b]8;;\x07\x1b[5n";
    CHECK_STATUS(gui_session_feed_vt(s, (const uint8_t*)rest, strlen(rest)));

    assert(host_output_len >= 4);
    assert(memchr(host_output, 0x1b, host_output_len) != NULL);
    int status_replies = 0;
    for (size_t i = 0; i + 3 < host_output_len; i++) {
        if (host_output[i] == 0x1b && host_output[i + 1] == '[' && host_output[i + 2] == '0' && host_output[i + 3] == 'n') {
            status_replies++;
        }
    }
    assert(status_replies == 1);

    uint64_t frame = 0;
    CHECK_STATUS(gui_session_acquire_frame(s, &frame));
    GuiFrameView view = {0};
    CHECK_STATUS(gui_frame_view(frame, &view));
    assert(view.cols == 80 && view.rows == 24);
    assert(view.cell_count == 80 * 24);

    int found_hello = 0;
    int found_red_bold = 0;
    for (size_t i = 0; i < view.row_count; i++) {
        uint32_t y = (uint32_t)view.row_items[i].viewport_y;
        if (y >= 24) continue;
        size_t row_bytes = 0;
        char row_buf[1024];
        for (uint32_t x = 0; x < view.cols && row_bytes < sizeof(row_buf) - 8; x++) {
            GuiFrameCell cell = view.cell_items[(size_t)y * view.cols + x];
            if (cell.grapheme_len > 0 && cell.grapheme_offset + cell.grapheme_len <= view.strings_len) {
                memcpy(row_buf + row_bytes, view.strings + cell.grapheme_offset, cell.grapheme_len);
                row_bytes += cell.grapheme_len;
            }
            if (cell.style_flags & (1u << 0)) {
                uint32_t expected_red = 0xFF0000u;
                if (cell.fg_rgb == expected_red) found_red_bold = 1;
            }
        }
        row_buf[row_bytes] = 0;
        if (strstr(row_buf, "hello") != NULL) found_hello = 1;
    }
    assert(found_hello);
    assert(found_red_bold);
    CHECK_STATUS(gui_frame_release(frame));

    CHECK_STATUS(gui_session_set_selection(s, 0, 0, 5, 0));
    int32_t has_sel = 0;
    CHECK_STATUS(gui_session_has_selection(s, &has_sel));
    assert(has_sel == 1);
    size_t copy_len = 0;
    CHECK_STATUS(gui_session_copy_selection(s, NULL, 0, &copy_len));
    uint8_t* copy = copy_buf(NULL, copy_len);
    CHECK_STATUS(gui_session_copy_selection(s, copy, copy_len, &copy_len));
    assert(strstr((char*)copy, "hello") != NULL);
    free(copy);
    CHECK_STATUS(gui_session_clear_selection(s));

    size_t snap_len = 0;
    CHECK_STATUS(gui_session_snapshot_encode(s, NULL, 0, &snap_len));
    assert(snap_len > 0);
    uint8_t* snap = copy_buf(NULL, snap_len);
    CHECK_STATUS(gui_session_snapshot_encode(s, snap, snap_len, &snap_len));

    size_t vt_len = 0;
    CHECK_STATUS(gui_snapshot_to_vt(snap, snap_len, NULL, 0, &vt_len));
    uint8_t* vt = copy_buf(NULL, vt_len);
    CHECK_STATUS(gui_snapshot_to_vt(snap, snap_len, vt, vt_len, &vt_len));
    assert(contains_bytes(vt, vt_len, "hello", 5));

    uint64_t restored = 0;
    CHECK_STATUS(gui_session_create(0, snap, snap_len, 80, 24, NULL, &restored));
    uint64_t rf = 0;
    CHECK_STATUS(gui_session_acquire_frame(restored, &rf));
    GuiFrameView rv = {0};
    CHECK_STATUS(gui_frame_view(rf, &rv));
    char all[32768];
    size_t used = 0;
    for (size_t i = 0; i < rv.cell_count && used + 16 < sizeof(all); i++) {
        GuiFrameCell c = rv.cell_items[i];
        if (c.grapheme_len > 0 && c.grapheme_offset + c.grapheme_len <= rv.strings_len) {
            memcpy(all + used, rv.strings + c.grapheme_offset, c.grapheme_len);
            used += c.grapheme_len;
        }
    }
    all[used] = 0;
    assert(strstr(all, "hello") != NULL);
    free(snap);
    free(vt);

    CHECK_STATUS(gui_session_release(restored));
    size_t after_release_text = 0;
    for (size_t i = 0; i < rv.cell_count; i++) after_release_text += rv.cell_items[i].grapheme_len;
    assert(after_release_text > 0);
    CHECK_STATUS(gui_frame_release(rf));

    const char* kitty = "\x1b_Ga=T,f=32,s=2,v=2,t=d,i=42;/wAA/wD/AP8AAP///////w==\x1b\\";
    CHECK_STATUS(gui_session_feed_vt(s, (const uint8_t*)kitty, strlen(kitty)));
    uint64_t kf = 0;
    CHECK_STATUS(gui_session_acquire_frame(s, &kf));
    GuiFrameView kv = {0};
    CHECK_STATUS(gui_frame_view(kf, &kv));
    assert(kv.image_count >= 1);
    uint64_t img_id = kv.images[0].image_id;
    uint32_t iw = 0, ih = 0, fmt = 0;
    uint64_t gen = 0;
    size_t pix_len = 0;
    CHECK_STATUS(gui_session_kitty_image_info(s, img_id, &iw, &ih, &fmt, &gen, &pix_len));
    assert(iw == 2 && ih == 2 && pix_len >= 16);
    uint8_t* pixels = (uint8_t*)malloc(pix_len);
    CHECK_STATUS(gui_session_copy_kitty_image_pixels(s, img_id, pixels, pix_len, &pix_len));
    if (fmt == 1) {
        assert(pixels[0] == 255 && pixels[1] == 0 && pixels[2] == 0 && pixels[3] == 255);
        assert(pixels[4] == 0 && pixels[5] == 255);
    }
    free(pixels);
    CHECK_STATUS(gui_frame_release(kf));

    CHECK_STATUS(gui_session_clear_callbacks(s));
    uint64_t wakes_before = wake_count;
    const char* tail_text = "after clear"; CHECK_STATUS(gui_session_feed_vt(s, (const uint8_t*)tail_text, strlen(tail_text)));
    assert(wake_count == wakes_before);
    CHECK_STATUS(gui_session_release(s));
    assert(gui_session_acquire_frame(s, &kf) == GUI_STATUS_INVALID_HANDLE);

    // Callback-internal clear reports PENDING; completion is observed by a later
    // outside clear returning OK and by no further callbacks entering the host.
    self_clear_handle = 0;
    self_clear_status = -1;
    self_clear_calls = 0;
    GuiCallbacks self_cb = {0};
    self_cb.struct_size = sizeof(self_cb);
    self_cb.on_wake = host_on_wake_self_clear;
    uint64_t sc = 0;
    CHECK_STATUS(gui_session_create(0, NULL, 0, 80, 24, &self_cb, &sc));
    self_clear_handle = sc;
    CHECK_STATUS(gui_session_feed_vt(sc, (const uint8_t*)"first", 5));
    assert(self_clear_calls == 1);
    assert(self_clear_status == GUI_STATUS_PENDING);
    CHECK_STATUS(gui_session_clear_callbacks(sc));
    CHECK_STATUS(gui_session_feed_vt(sc, (const uint8_t*)"second", 6));
    assert(self_clear_calls == 1);
    CHECK_STATUS(gui_session_release(sc));
    printf("ok headless session, kitty, snapshot, callbacks\n");
}

static void real_pty_tests(void) {
    uint64_t s = 0;
    CHECK_STATUS(gui_session_create(0, NULL, 0, 80, 24, NULL, &s));
    const char* cmd = "/bin/zsh -f";
    const char* term = "xterm-256color";
    int32_t st = gui_session_start_pty(s, (const uint8_t*)cmd, strlen(cmd), NULL, 0,
                                       (const uint8_t*)term, strlen(term), 80, 24, 8, 16, 0, NULL, 0);
    if (st != GUI_STATUS_OK) {
        print_error(st, "start_pty");
        abort();
    }
    uint64_t rev = 0;
    gui_session_revision(s, &rev);
    gui_session_wait_change(s, 1500, &rev);

    const char* line = "printf 'C_SHELL=%s\\n' \"$((12345+67890))\"\n";
    CHECK_STATUS(gui_session_write_input(s, (const uint8_t*)line, strlen(line)));

    int found_sum = 0;
    int64_t deadline = now_ms() + 8000;
    while (now_ms() < deadline && !found_sum) {
        uint64_t cur = 0;
        gui_session_revision(s, &cur);
        gui_session_wait_change(s, 250, &cur);
        uint64_t f = 0;
        if (gui_session_acquire_frame(s, &f) == GUI_STATUS_OK) {
            GuiFrameView v = {0};
            gui_frame_view(f, &v);
            char screen[65536];
            size_t u = 0;
            for (size_t i = 0; i < v.cell_count && u + 32 < sizeof(screen); i++) {
                GuiFrameCell c = v.cell_items[i];
                if (c.grapheme_len > 0 && c.grapheme_offset + c.grapheme_len <= v.strings_len) {
                    memcpy(screen + u, v.strings + c.grapheme_offset, c.grapheme_len);
                    u += c.grapheme_len;
                }
            }
            screen[u] = 0;
            if (strstr(screen, "C_SHELL=80235") != NULL) found_sum = 1;
            gui_frame_release(f);
        }
    }
    if (!found_sum) {
        fprintf(stderr, "FAIL real zsh PTY did not produce C_SHELL=80235\n");
        abort();
    }

    CHECK_STATUS(gui_session_resize(s, 100, 30, 8, 16));
    const char* stty_cmd = "stty size\n";
    CHECK_STATUS(gui_session_write_input(s, (const uint8_t*)stty_cmd, strlen(stty_cmd)));
    int found_winsize = 0;
    deadline = now_ms() + 5000;
    while (now_ms() < deadline && !found_winsize) {
        uint64_t cur = 0;
        gui_session_revision(s, &cur);
        gui_session_wait_change(s, 200, &cur);
        uint64_t f = 0;
        if (gui_session_acquire_frame(s, &f) == GUI_STATUS_OK) {
            GuiFrameView v = {0};
            gui_frame_view(f, &v);
            char screen[65536];
            size_t u = 0;
            for (size_t i = 0; i < v.cell_count && u + 32 < sizeof(screen); i++) {
                GuiFrameCell c = v.cell_items[i];
                if (c.grapheme_len > 0 && c.grapheme_offset + c.grapheme_len <= v.strings_len) {
                    memcpy(screen + u, v.strings + c.grapheme_offset, c.grapheme_len);
                    u += c.grapheme_len;
                }
            }
            screen[u] = 0;
            if (strstr(screen, "30 100") != NULL) found_winsize = 1;
            gui_frame_release(f);
        }
    }
    assert(found_winsize);

    const char* exit_cmd = "exit 7\n";
    CHECK_STATUS(gui_session_write_input(s, (const uint8_t*)exit_cmd, strlen(exit_cmd)));
    int32_t running = 1;
    deadline = now_ms() + 5000;
    while (now_ms() < deadline && running) {
        uint64_t cur = 0;
        gui_session_revision(s, &cur);
        gui_session_wait_change(s, 200, &cur);
        CHECK_STATUS(gui_session_is_running(s, &running));
    }
    int32_t code = -1;
    CHECK_STATUS(gui_session_exit_code(s, &code));
    assert(code == 7);
    CHECK_STATUS(gui_session_stop(s));
    CHECK_STATUS(gui_session_release(s));
    printf("ok real zsh PTY arithmetic, stty winsize, exit code\n");
}

int main(void) {
    assert(gui_core_abi_version() == GUI_CORE_ABI_VERSION);
    char ver[32];
    size_t vlen = 0;
    CHECK_STATUS(gui_core_ghostty_version((uint8_t*)ver, sizeof(ver), &vlen));
    ver[vlen] = 0;
    printf("ghostty version: %s\n", ver);
    assert(strcmp(ver, "1.0.2") == 0);

    config_tests();
    pure_tests();
    headless_session_tests();
    real_pty_tests();
    printf("C SMOKE PASSED\n");
    return 0;
}
