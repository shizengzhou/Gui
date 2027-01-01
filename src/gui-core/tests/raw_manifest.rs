#![cfg(feature = "vt")]

use gui_core::terminal::vt::bridge::*;
use gui_core::terminal::vt::frame::*;
use gui_core::terminal::vt::raw::*;
use serde_json::Value;

fn manifest() -> Value {
    unsafe {
        let ptr = ghostty_type_json();
        assert!(!ptr.is_null());
        let text = std::ffi::CStr::from_ptr(ptr).to_str().unwrap();
        serde_json::from_str(text).unwrap()
    }
}

unsafe extern "C" {
    fn ghostty_type_json() -> *const std::ffi::c_char;
}

fn check_type(
    root: &Value,
    name: &str,
    size: usize,
    align: usize,
    fields: &[(&str, usize, usize)],
) {
    let entry = root["types"]
        .get(name)
        .unwrap_or_else(|| panic!("missing type {name}"));
    assert_eq!(entry["kind"].as_str().unwrap(), "struct", "{name} kind");
    assert_eq!(
        entry["size"].as_u64().unwrap() as usize,
        size,
        "{name} size"
    );
    assert_eq!(
        entry["align"].as_u64().unwrap() as usize,
        align,
        "{name} align"
    );
    for (field, expected_offset, expected_size) in fields {
        let actual = &entry["fields"][field];
        assert!(!actual.is_null(), "missing field {name}.{field}");
        assert_eq!(
            actual["offset"].as_u64().unwrap() as usize,
            *expected_offset,
            "{name}.{field} offset"
        );
        assert_eq!(
            actual["size"].as_u64().unwrap() as usize,
            *expected_size,
            "{name}.{field} size"
        );
    }
}

fn enum_val(root: &Value, type_name: &str, key: &str) -> i32 {
    root["types"][type_name]["values"][key]
        .as_i64()
        .unwrap_or_else(|| panic!("missing enum {type_name}.{key}")) as i32
}

#[test]
fn raw_abi_matches_libghostty_type_json() {
    let m = manifest();
    assert_eq!(m["library_version"].as_str().unwrap(), "1.0.2");

    check_type(
        &m,
        "GhosttyColorRgb",
        std::mem::size_of::<GhosttyColorRgb>(),
        1,
        &[
            ("r", std::mem::offset_of!(GhosttyColorRgb, r), 1),
            ("g", std::mem::offset_of!(GhosttyColorRgb, g), 1),
            ("b", std::mem::offset_of!(GhosttyColorRgb, b), 1),
        ],
    );
    check_type(
        &m,
        "GhosttyBuffer",
        std::mem::size_of::<GhosttyBuffer>(),
        8,
        &[
            ("ptr", std::mem::offset_of!(GhosttyBuffer, ptr), 8),
            ("cap", std::mem::offset_of!(GhosttyBuffer, cap), 8),
            ("len", std::mem::offset_of!(GhosttyBuffer, len), 8),
        ],
    );
    check_type(
        &m,
        "GhosttyStyleColor",
        std::mem::size_of::<GhosttyStyleColor>(),
        1,
        &[
            ("tag", std::mem::offset_of!(GhosttyStyleColor, tag), 1),
            ("value", std::mem::offset_of!(GhosttyStyleColor, value), 3),
        ],
    );
    check_type(
        &m,
        "GhosttyStyle",
        std::mem::size_of::<GhosttyStyle>(),
        2,
        &[
            ("fg_color", std::mem::offset_of!(GhosttyStyle, fg_color), 4),
            ("bg_color", std::mem::offset_of!(GhosttyStyle, bg_color), 4),
            (
                "underline_color",
                std::mem::offset_of!(GhosttyStyle, underline_color),
                4,
            ),
            ("flags", std::mem::offset_of!(GhosttyStyle, flags), 2),
            ("reserved", std::mem::offset_of!(GhosttyStyle, reserved), 2),
        ],
    );
    check_type(
        &m,
        "GhosttyGridRef",
        std::mem::size_of::<RawGridRef>(),
        8,
        &[
            ("node", std::mem::offset_of!(RawGridRef, node), 8),
            ("x", std::mem::offset_of!(RawGridRef, x), 2),
            ("y", std::mem::offset_of!(RawGridRef, y), 2),
        ],
    );
    check_type(
        &m,
        "GhosttyPointCoordinate",
        std::mem::size_of::<RawPointCoord>(),
        4,
        &[
            ("x", std::mem::offset_of!(RawPointCoord, x), 2),
            ("y", std::mem::offset_of!(RawPointCoord, y), 4),
        ],
    );
    check_type(
        &m,
        "GhosttyPoint",
        std::mem::size_of::<RawPoint>(),
        8,
        &[
            ("tag", std::mem::offset_of!(RawPoint, tag), 4),
            ("value", std::mem::offset_of!(RawPoint, value), 16),
        ],
    );
    check_type(
        &m,
        "GhosttySelection",
        std::mem::size_of::<RawSelection>(),
        8,
        &[
            ("start", std::mem::offset_of!(RawSelection, start), 16),
            ("end", std::mem::offset_of!(RawSelection, end), 16),
            (
                "rectangle",
                std::mem::offset_of!(RawSelection, rectangle),
                1,
            ),
        ],
    );
    check_type(
        &m,
        "GhosttyTerminalModeConfig",
        std::mem::size_of::<RawModeConfig>(),
        2,
        &[
            ("mode", std::mem::offset_of!(RawModeConfig, mode), 2),
            ("value", std::mem::offset_of!(RawModeConfig, value), 1),
        ],
    );
    check_type(
        &m,
        "GhosttyMousePosition",
        std::mem::size_of::<RawMousePosition>(),
        4,
        &[
            ("x", std::mem::offset_of!(RawMousePosition, x), 4),
            ("y", std::mem::offset_of!(RawMousePosition, y), 4),
        ],
    );
    check_type(
        &m,
        "GhosttyMouseEncoderSize",
        std::mem::size_of::<RawMouseEncoderSize>(),
        8,
        &[
            ("size", std::mem::offset_of!(RawMouseEncoderSize, size), 8),
            (
                "screen_width",
                std::mem::offset_of!(RawMouseEncoderSize, screen_width),
                4,
            ),
            (
                "screen_height",
                std::mem::offset_of!(RawMouseEncoderSize, screen_height),
                4,
            ),
            (
                "cell_width",
                std::mem::offset_of!(RawMouseEncoderSize, cell_width),
                4,
            ),
            (
                "cell_height",
                std::mem::offset_of!(RawMouseEncoderSize, cell_height),
                4,
            ),
        ],
    );
    check_type(
        &m,
        "GhosttyTerminalScrollViewport",
        std::mem::size_of::<RawScrollViewport>(),
        8,
        &[
            ("tag", std::mem::offset_of!(RawScrollViewport, tag), 4),
            ("value", std::mem::offset_of!(RawScrollViewport, value), 16),
        ],
    );
    check_type(
        &m,
        "GhosttyTerminalScrollbar",
        std::mem::size_of::<GuiScrollbar>(),
        8,
        &[
            ("total", std::mem::offset_of!(GuiScrollbar, total), 8),
            ("offset", std::mem::offset_of!(GuiScrollbar, offset), 8),
            ("len", std::mem::offset_of!(GuiScrollbar, len), 8),
        ],
    );
    check_type(
        &m,
        "GhosttyString",
        std::mem::size_of::<RawString>(),
        8,
        &[
            ("ptr", std::mem::offset_of!(RawString, ptr), 8),
            ("len", std::mem::offset_of!(RawString, len), 8),
        ],
    );
    check_type(
        &m,
        "GhosttySizeReportSize",
        std::mem::size_of::<RawSizeReport>(),
        4,
        &[
            ("rows", std::mem::offset_of!(RawSizeReport, rows), 2),
            ("columns", std::mem::offset_of!(RawSizeReport, columns), 2),
            (
                "cell_width",
                std::mem::offset_of!(RawSizeReport, cell_width),
                4,
            ),
            (
                "cell_height",
                std::mem::offset_of!(RawSizeReport, cell_height),
                4,
            ),
        ],
    );
    check_type(
        &m,
        "GhosttyTerminalSemanticPrompt",
        std::mem::size_of::<RawSemanticPrompt>(),
        8,
        &[
            ("kind", std::mem::offset_of!(RawSemanticPrompt, kind), 4),
            (
                "prompt_kind",
                std::mem::offset_of!(RawSemanticPrompt, prompt_kind),
                4,
            ),
            (
                "has_exit_code",
                std::mem::offset_of!(RawSemanticPrompt, has_exit_code),
                1,
            ),
            (
                "exit_code",
                std::mem::offset_of!(RawSemanticPrompt, exit_code),
                4,
            ),
            (
                "command",
                std::mem::offset_of!(RawSemanticPrompt, command),
                16,
            ),
            ("error", std::mem::offset_of!(RawSemanticPrompt, error), 16),
        ],
    );
    check_type(
        &m,
        "GhosttyClipboardWrite",
        std::mem::size_of::<RawClipboardWrite>(),
        8,
        &[
            (
                "location",
                std::mem::offset_of!(RawClipboardWrite, location),
                4,
            ),
            (
                "contents",
                std::mem::offset_of!(RawClipboardWrite, contents),
                8,
            ),
            (
                "contents_len",
                std::mem::offset_of!(RawClipboardWrite, contents_len),
                8,
            ),
            ("name", std::mem::offset_of!(RawClipboardWrite, name), 16),
            (
                "granted",
                std::mem::offset_of!(RawClipboardWrite, granted),
                1,
            ),
            (
                "can_remember",
                std::mem::offset_of!(RawClipboardWrite, can_remember),
                1,
            ),
            ("ctx", std::mem::offset_of!(RawClipboardWrite, ctx), 8),
            ("reply", std::mem::offset_of!(RawClipboardWrite, reply), 8),
        ],
    );
    check_type(
        &m,
        "GhosttyClipboardRead",
        std::mem::size_of::<RawClipboardRead>(),
        8,
        &[
            (
                "location",
                std::mem::offset_of!(RawClipboardRead, location),
                4,
            ),
            ("mimes", std::mem::offset_of!(RawClipboardRead, mimes), 8),
            (
                "mimes_len",
                std::mem::offset_of!(RawClipboardRead, mimes_len),
                8,
            ),
            ("list", std::mem::offset_of!(RawClipboardRead, list), 1),
            ("name", std::mem::offset_of!(RawClipboardRead, name), 16),
            (
                "granted",
                std::mem::offset_of!(RawClipboardRead, granted),
                1,
            ),
            (
                "can_remember",
                std::mem::offset_of!(RawClipboardRead, can_remember),
                1,
            ),
            ("ctx", std::mem::offset_of!(RawClipboardRead, ctx), 8),
            ("reply", std::mem::offset_of!(RawClipboardRead, reply), 8),
        ],
    );
    check_type(
        &m,
        "GhosttyClipboardWriteReply",
        std::mem::size_of::<RawClipboardWriteReply>(),
        8,
        &[
            (
                "size",
                std::mem::offset_of!(RawClipboardWriteReply, size),
                8,
            ),
            (
                "result",
                std::mem::offset_of!(RawClipboardWriteReply, result),
                4,
            ),
            (
                "remember",
                std::mem::offset_of!(RawClipboardWriteReply, remember),
                1,
            ),
        ],
    );
    check_type(
        &m,
        "GhosttyClipboardReadReply",
        std::mem::size_of::<RawClipboardReadReply>(),
        8,
        &[
            ("size", std::mem::offset_of!(RawClipboardReadReply, size), 8),
            (
                "result",
                std::mem::offset_of!(RawClipboardReadReply, result),
                4,
            ),
            (
                "contents",
                std::mem::offset_of!(RawClipboardReadReply, contents),
                8,
            ),
            (
                "contents_len",
                std::mem::offset_of!(RawClipboardReadReply, contents_len),
                8,
            ),
            (
                "available",
                std::mem::offset_of!(RawClipboardReadReply, available),
                8,
            ),
            (
                "available_len",
                std::mem::offset_of!(RawClipboardReadReply, available_len),
                8,
            ),
            (
                "remember",
                std::mem::offset_of!(RawClipboardReadReply, remember),
                1,
            ),
        ],
    );

    assert_eq!(
        OPT_USERDATA,
        enum_val(&m, "GhosttyTerminalOption", "USERDATA")
    );
    assert_eq!(
        OPT_WRITE_PTY,
        enum_val(&m, "GhosttyTerminalOption", "WRITE_PTY")
    );
    assert_eq!(OPT_SIZE, enum_val(&m, "GhosttyTerminalOption", "SIZE"));
    assert_eq!(
        OPT_SEMANTIC_PROMPT,
        enum_val(&m, "GhosttyTerminalOption", "SEMANTIC_PROMPT")
    );
    assert_eq!(OPT_BELL, enum_val(&m, "GhosttyTerminalOption", "BELL"));
    assert_eq!(
        OPT_TITLE_CHANGED,
        enum_val(&m, "GhosttyTerminalOption", "TITLE_CHANGED")
    );
    assert_eq!(
        OPT_PWD_CHANGED,
        enum_val(&m, "GhosttyTerminalOption", "PWD_CHANGED")
    );
    assert_eq!(
        OPT_CLIPBOARD_WRITE,
        enum_val(&m, "GhosttyTerminalOption", "CLIPBOARD_WRITE")
    );
    assert_eq!(
        OPT_CLIPBOARD_READ,
        enum_val(&m, "GhosttyTerminalOption", "CLIPBOARD_READ")
    );
    assert_eq!(
        OPT_COLOR_FOREGROUND,
        enum_val(&m, "GhosttyTerminalOption", "COLOR_FOREGROUND")
    );
    assert_eq!(
        OPT_COLOR_BACKGROUND,
        enum_val(&m, "GhosttyTerminalOption", "COLOR_BACKGROUND")
    );
    assert_eq!(
        OPT_COLOR_CURSOR,
        enum_val(&m, "GhosttyTerminalOption", "COLOR_CURSOR")
    );
    assert_eq!(
        OPT_COLOR_PALETTE,
        enum_val(&m, "GhosttyTerminalOption", "COLOR_PALETTE")
    );
    assert_eq!(
        OPT_SCROLLBACK_MAX_BYTES,
        enum_val(&m, "GhosttyTerminalOption", "SCROLLBACK_MAX_BYTES")
    );
    assert_eq!(
        OPT_SCROLLBACK_MAX_LINES,
        enum_val(&m, "GhosttyTerminalOption", "SCROLLBACK_MAX_LINES")
    );
    assert_eq!(
        OPT_KITTY_IMAGE_STORAGE_LIMIT,
        enum_val(&m, "GhosttyTerminalOption", "KITTY_IMAGE_STORAGE_LIMIT")
    );
    assert_eq!(
        OPT_SELECTION,
        enum_val(&m, "GhosttyTerminalOption", "SELECTION")
    );
    assert_eq!(
        OPT_TITLE_REPORT,
        enum_val(&m, "GhosttyTerminalOption", "TITLE_REPORT")
    );

    assert_eq!(TDATA_COLS, enum_val(&m, "GhosttyTerminalData", "COLS"));
    assert_eq!(TDATA_ROWS, enum_val(&m, "GhosttyTerminalData", "ROWS"));
    assert_eq!(
        TDATA_SCROLLBAR,
        enum_val(&m, "GhosttyTerminalData", "SCROLLBAR")
    );
    assert_eq!(
        TDATA_SELECTION,
        enum_val(&m, "GhosttyTerminalData", "SELECTION")
    );
    assert_eq!(TDATA_MODE, enum_val(&m, "GhosttyTerminalData", "MODE"));
    assert_eq!(
        TDATA_KITTY_GRAPHICS,
        enum_val(&m, "GhosttyTerminalData", "KITTY_GRAPHICS")
    );

    assert_eq!(POINT_VIEWPORT, enum_val(&m, "GhosttyPointTag", "VIEWPORT"));
    assert_eq!(
        FORMAT_PLAIN,
        enum_val(&m, "GhosttyFormatterFormat", "PLAIN")
    );
    assert_eq!(FORMAT_VT, enum_val(&m, "GhosttyFormatterFormat", "VT"));
    assert_eq!(FMT_OPT_EMIT, enum_val(&m, "GhosttyFormatterOption", "EMIT"));
    assert_eq!(
        FMT_OPT_SELECTION,
        enum_val(&m, "GhosttyFormatterOption", "SELECTION")
    );
    assert_eq!(
        FMT_OPT_EXTRAS,
        enum_val(&m, "GhosttyFormatterOption", "EXTRAS")
    );
    assert_eq!(
        FMT_OPT_UNWRAP,
        enum_val(&m, "GhosttyFormatterOption", "UNWRAP")
    );
    assert_eq!(OUT_OF_SPACE, enum_val(&m, "GhosttyResult", "OUT_OF_SPACE"));
    assert_eq!(NO_VALUE, enum_val(&m, "GhosttyResult", "NO_VALUE"));
    assert_eq!(SUCCESS, enum_val(&m, "GhosttyResult", "SUCCESS"));

    assert_eq!(
        SCROLL_TOP,
        enum_val(&m, "GhosttyTerminalScrollViewportTag", "TOP")
    );
    assert_eq!(
        SCROLL_BOTTOM,
        enum_val(&m, "GhosttyTerminalScrollViewportTag", "BOTTOM")
    );
    assert_eq!(
        SCROLL_DELTA,
        enum_val(&m, "GhosttyTerminalScrollViewportTag", "DELTA")
    );
    assert_eq!(
        SCROLL_ROW,
        enum_val(&m, "GhosttyTerminalScrollViewportTag", "ROW")
    );
    assert_eq!(
        SCROLL_DELTA_PROMPT,
        enum_val(&m, "GhosttyTerminalScrollViewportTag", "DELTA_PROMPT")
    );

    assert_eq!(
        MOUSE_ENCODER_OPT_SIZE,
        enum_val(&m, "GhosttyMouseEncoderOption", "SIZE")
    );
    assert_eq!(
        KITTY_IMAGE_DATA_PIXELS,
        enum_val(&m, "GhosttyKittyGraphicsImageData", "PIXELS")
    );
    assert_eq!(
        KITTY_IMAGE_DATA_FORMAT,
        enum_val(&m, "GhosttyKittyGraphicsImageData", "FORMAT")
    );
}
