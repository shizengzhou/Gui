//! C ABI for the macOS front end models (strings, theme, config, keybinds, status).
//! These functions mirror the former NativeAOT bridge so the Swift layer is unchanged.

use crate::{copy_out, invalid_arg, run_api, text, STATUS_EMPTY};
use gui_core::actions::action_catalog as cat;
use gui_core::mac::config::{self, MacConfig};
use gui_core::mac::config_string;
use gui_core::mac::key_names;
use gui_core::mac::key_remap::{self, KeyModState, MacKeyRemapEntry};
use gui_core::mac::keybind::{self, MacKeybindState};
use gui_core::mac::program_status::{ProgramStatusInfo, ProgramStatusTracker};
use gui_core::mac::strings;
use gui_core::mac::theme::ThemeState;
use serde_json::json;
use std::collections::HashMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{LazyLock, Mutex};

const STATUS_BUFFER_TOO_SMALL: i32 = 2;

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct GuiRgb {
    pub r: u8,
    pub g: u8,
    pub b: u8,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct GuiRgba {
    pub a: u8,
    pub r: u8,
    pub g: u8,
    pub b: u8,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct GuiThemeState {
    pub light: u8,
    pub window_light: u8,
    pub custom: u8,
    pub design: u8,
    pub background: GuiRgb,
    pub foreground: GuiRgb,
    pub accent_normal: GuiRgb,
    pub accent_bright: GuiRgb,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct GuiKeyRemapEntry {
    pub from: i32,
    pub to: i32,
    pub from_right: u8,
    pub to_right: u8,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct GuiKeyModState {
    pub shift: u8,
    pub ctrl: u8,
    pub alt: u8,
    pub super_key: u8,
    pub caps_lock: u8,
    pub num_lock: u8,
    pub shift_right: u8,
    pub ctrl_right: u8,
    pub alt_right: u8,
    pub super_right: u8,
}

fn rgb_from(color: gui_core::theme::color::Rgb) -> GuiRgb {
    GuiRgb {
        r: color.r,
        g: color.g,
        b: color.b,
    }
}

fn color_from(value: GuiRgb) -> gui_core::theme::color::Rgb {
    gui_core::theme::color::Rgb::new(value.r, value.g, value.b)
}

fn rgba_from(color: gui_core::theme::color::Rgba) -> GuiRgba {
    GuiRgba {
        a: color.a,
        r: color.r,
        g: color.g,
        b: color.b,
    }
}

fn theme_state_from(state: &GuiThemeState) -> ThemeState {
    ThemeState {
        light: state.light != 0,
        window_light: state.window_light != 0,
        custom: state.custom != 0,
        design: state.design != 0,
        background: color_from(state.background),
        foreground: color_from(state.foreground),
        accent_normal: color_from(state.accent_normal),
        accent_bright: color_from(state.accent_bright),
    }
}

unsafe fn read_optional(ptr: *const u8, len: usize) -> Result<Option<&'static str>, (i32, String)> {
    if ptr.is_null() {
        return Ok(None);
    }
    Ok(Some(text(ptr, len)?))
}

unsafe fn read_string(ptr: *const u8, len: usize) -> Result<&'static str, (i32, String)> {
    if ptr.is_null() {
        return Ok("");
    }
    text(ptr, len)
}

unsafe fn read_optional_string(ptr: *const u8, len: usize) -> Option<String> {
    if ptr.is_null() {
        return None;
    }
    let slice = if len == 0 {
        &[][..]
    } else {
        std::slice::from_raw_parts(ptr, len)
    };
    String::from_utf8(slice.to_vec()).ok()
}

// ---------------- strings ----------------

#[no_mangle]
pub extern "C" fn gui_strings_get(
    language: i32,
    key: *const u8,
    key_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let name = text(key, key_len)?;
        let Some(value) = strings::get(language, name) else {
            return Err(invalid_arg("unknown string key"));
        };
        copy_out(value.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_strings_go_to_tab(
    language: i32,
    slot: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let value = strings::go_to_tab(language, slot);
        copy_out(value.as_bytes(), dst, cap, out_len)
    })
}

// ---------------- action catalog JSON ----------------

#[no_mangle]
pub extern "C" fn gui_action_catalog_json(
    language: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let _ = language;
        let mut items = Vec::with_capacity(cat::ALL.len());
        for info in cat::ALL {
            let group = match info.group {
                cat::GROUP_TABS => Some("tabs"),
                cat::GROUP_PANES => Some("panes"),
                cat::GROUP_TERMINAL => Some("terminal"),
                cat::GROUP_CLIPBOARD => Some("clipboard"),
                cat::GROUP_SEARCH => Some("search"),
                cat::GROUP_WINDOW => Some("window"),
                cat::GROUP_APP => Some("app"),
                _ => None,
            };
            items.push(json!({
                "id": info.id,
                "en": info.label_localized(false, false),
                "zh": info.label_localized(true, false),
                "enVertical": info.label_localized(false, true),
                "zhVertical": info.label_localized(true, true),
                "group": group,
                "scope": info.scope,
                "precondition": info.precondition,
                "inPalette": info.in_palette,
                "hint": info.hint,
                "verticalHint": "",
            }));
        }
        let encoded = serde_json::to_string(&items).map_err(|e| invalid_arg(e.to_string()))?;
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

// ---------------- theme / colour ----------------

#[no_mangle]
pub extern "C" fn gui_theme_token_rgba(
    token: i32,
    state: *const GuiThemeState,
    arg_int: i32,
    _arg_double: f64,
) -> GuiRgba {
    if state.is_null() {
        return GuiRgba::default();
    }
    let theme = theme_state_from(unsafe { &*state });
    rgba_from(theme.eval_rgba(token, arg_int))
}

#[no_mangle]
pub extern "C" fn gui_theme_token_rgb(
    token: i32,
    state: *const GuiThemeState,
    _arg_int: i32,
    arg_double: f64,
) -> GuiRgb {
    if state.is_null() {
        return GuiRgb::default();
    }
    let theme = theme_state_from(unsafe { &*state });
    rgb_from(theme.eval_rgb(token, arg_double))
}

#[no_mangle]
pub extern "C" fn gui_theme_perceived_luminance(color: GuiRgb) -> f64 {
    ThemeState::perceived_luminance(color_from(color))
}

#[no_mangle]
pub extern "C" fn gui_theme_mix(from: GuiRgb, to: GuiRgb, amount: f64) -> GuiRgb {
    rgb_from(ThemeState::mix_rgb(
        color_from(from),
        color_from(to),
        amount,
    ))
}

#[no_mangle]
pub extern "C" fn gui_theme_tint(alpha: u8, color: GuiRgb) -> GuiRgba {
    rgba_from(ThemeState::tint(alpha, color_from(color)))
}

#[no_mangle]
pub extern "C" fn gui_theme_over(top: GuiRgba, bottom: GuiRgba) -> GuiRgba {
    rgba_from(ThemeState::over(
        gui_core::theme::color::Rgba::new(top.a, top.r, top.g, top.b),
        gui_core::theme::color::Rgba::new(bottom.a, bottom.r, bottom.g, bottom.b),
    ))
}

#[no_mangle]
pub extern "C" fn gui_theme_design_palette(light: i32, out_palette: *mut GuiRgb) -> i32 {
    run_api(|| unsafe {
        if out_palette.is_null() {
            return Err(invalid_arg("out_palette is null"));
        }
        let palette = gui_core::theme::theme::design_palette(light != 0);
        for (index, color) in palette.iter().enumerate() {
            *out_palette.add(index) = rgb_from(*color);
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_theme_palette_default(out_palette: *mut GuiRgb) -> i32 {
    run_api(|| unsafe {
        if out_palette.is_null() {
            return Err(invalid_arg("out_palette is null"));
        }
        let palette = gui_core::theme::color::palette_default();
        for (index, color) in palette.iter().enumerate() {
            *out_palette.add(index) = rgb_from(*color);
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_theme_palette_generate(
    base_colors: *const GuiRgb,
    skip_words: *const u64,
    background: GuiRgb,
    foreground: GuiRgb,
    harmonious: i32,
    out_palette: *mut GuiRgb,
) -> i32 {
    run_api(|| unsafe {
        if base_colors.is_null() || out_palette.is_null() {
            return Err(invalid_arg("palette buffer is null"));
        }
        let mut base = [gui_core::theme::color::Rgb::BLACK; 256];
        for (index, slot) in base.iter_mut().enumerate() {
            *slot = color_from(*base_colors.add(index));
        }
        let skip = if skip_words.is_null() {
            None
        } else {
            let words = std::slice::from_raw_parts(skip_words, 4);
            let mut mask = gui_core::theme::color::ColorPaletteMask::new();
            mask.bits = [words[0], words[1], words[2], words[3]];
            Some(mask)
        };
        let palette = gui_core::theme::color::palette_generate(
            &base,
            skip.as_ref(),
            color_from(background),
            color_from(foreground),
            harmonious != 0,
        );
        for (index, color) in palette.iter().enumerate() {
            *out_palette.add(index) = rgb_from(*color);
        }
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_mac_contrast_luminance(color: GuiRgb) -> f64 {
    gui_core::theme::color::luminance(color_from(color))
}

#[no_mangle]
pub extern "C" fn gui_mac_contrast_ratio(first: GuiRgb, second: GuiRgb) -> f64 {
    gui_core::theme::color::contrast_ratio(color_from(first), color_from(second))
}

#[no_mangle]
pub extern "C" fn gui_mac_contrast_raise(
    foreground: GuiRgb,
    background: GuiRgb,
    minimum: f64,
) -> GuiRgb {
    rgb_from(gui_core::theme::color::raise_contrast(
        color_from(foreground),
        color_from(background),
        minimum as f32,
    ))
}

#[no_mangle]
pub extern "C" fn gui_color_parse(text_ptr: *const u8, len: usize, out_color: *mut GuiRgb) -> i32 {
    run_api(|| unsafe {
        if out_color.is_null() {
            return Err(invalid_arg("out_color is null"));
        }
        let value = text(text_ptr, len)?;
        let Some(color) = gui_core::theme::color::parse_color(value) else {
            return Err((STATUS_EMPTY, "invalid color".to_string()));
        };
        *out_color = rgb_from(color);
        Ok(())
    })
}

// ---------------- config string escapes ----------------

fn map_config_string_error(error: config_string::ConfigStringError) -> (i32, String) {
    match error {
        config_string::ConfigStringError::InvalidEscape => (10, "invalid escape".to_string()),
        config_string::ConfigStringError::InvalidUnicode => (11, "invalid unicode".to_string()),
        config_string::ConfigStringError::InvalidUtf8 => (12, "invalid utf8".to_string()),
    }
}

#[no_mangle]
pub extern "C" fn gui_config_string_parse_bytes(
    text_ptr: *const u8,
    len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let raw = read_string(text_ptr, len)?;
        let bytes = config_string::try_parse_bytes(raw).map_err(map_config_string_error)?;
        copy_out(&bytes, dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_config_string_parse_string(
    text_ptr: *const u8,
    len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let raw = read_string(text_ptr, len)?;
        let value = config_string::try_parse_string(raw).map_err(map_config_string_error)?;
        copy_out(value.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_config_string_parse_codepoints(
    text_ptr: *const u8,
    len: usize,
    dst: *mut u32,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out_len.is_null() {
            return Err(invalid_arg("out_len is null"));
        }
        let raw = read_string(text_ptr, len)?;
        let codepoints =
            config_string::try_parse_codepoints(raw).map_err(map_config_string_error)?;
        *out_len = codepoints.len();
        if dst.is_null() {
            return Ok(());
        }
        if cap < codepoints.len() {
            return Err((STATUS_BUFFER_TOO_SMALL, "buffer too small".to_string()));
        }
        for (i, value) in codepoints.iter().enumerate() {
            *dst.add(i) = *value;
        }
        Ok(())
    })
}

// ---------------- program status ----------------

static PROGRAM_TRACKERS: LazyLock<Mutex<HashMap<u64, ProgramStatusTracker>>> =
    LazyLock::new(|| Mutex::new(HashMap::new()));
static PROGRAM_NEXT_HANDLE: AtomicU64 = AtomicU64::new(1);

#[no_mangle]
pub extern "C" fn gui_program_status_create() -> u64 {
    let mut trackers = PROGRAM_TRACKERS
        .lock()
        .unwrap_or_else(|error| error.into_inner());
    loop {
        let handle = PROGRAM_NEXT_HANDLE.fetch_add(1, Ordering::Relaxed);
        if handle != 0 && !trackers.contains_key(&handle) {
            trackers.insert(handle, ProgramStatusTracker::new());
            return handle;
        }
    }
}

#[no_mangle]
pub extern "C" fn gui_program_status_destroy(handle: u64) {
    if let Ok(mut trackers) = PROGRAM_TRACKERS.lock() {
        trackers.remove(&handle);
    }
}

#[no_mangle]
pub extern "C" fn gui_program_status_count(handle: u64) -> i32 {
    let trackers = PROGRAM_TRACKERS
        .lock()
        .unwrap_or_else(|error| error.into_inner());
    trackers
        .get(&handle)
        .map(|tracker| tracker.count() as i32)
        .unwrap_or(0)
}

#[no_mangle]
pub extern "C" fn gui_program_status_apply(
    handle: u64,
    state: i32,
    kind: i32,
    progress: i32,
    id: *const u8,
    id_len: usize,
    app: *const u8,
    app_len: usize,
    title: *const u8,
    title_len: usize,
    message: *const u8,
    message_len: usize,
    out_changed: *mut i32,
) -> i32 {
    let info = ProgramStatusInfo::new(
        state,
        kind,
        progress,
        unsafe { read_optional_string(id, id_len) }.unwrap_or_default(),
        unsafe { read_optional_string(app, app_len) }.unwrap_or_default(),
        unsafe { read_optional_string(title, title_len) }.unwrap_or_default(),
        unsafe { read_optional_string(message, message_len) }.unwrap_or_default(),
    );
    let mut trackers = PROGRAM_TRACKERS
        .lock()
        .unwrap_or_else(|error| error.into_inner());
    let Some(tracker) = trackers.get_mut(&handle) else {
        return 4;
    };
    let changed = tracker.apply(info);
    unsafe {
        if !out_changed.is_null() {
            *out_changed = if changed { 1 } else { 0 };
        }
    }
    0
}

#[no_mangle]
pub extern "C" fn gui_program_status_clear(
    handle: u64,
    id: *const u8,
    id_len: usize,
    out_changed: *mut i32,
) -> i32 {
    let id = unsafe { read_optional_string(id, id_len) }.unwrap_or_default();
    let mut trackers = PROGRAM_TRACKERS
        .lock()
        .unwrap_or_else(|error| error.into_inner());
    let Some(tracker) = trackers.get_mut(&handle) else {
        return 4;
    };
    let changed = tracker.clear(&id);
    unsafe {
        if !out_changed.is_null() {
            *out_changed = if changed { 1 } else { 0 };
        }
    }
    0
}

#[no_mangle]
pub extern "C" fn gui_program_status_current_json(
    handle: u64,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out_len.is_null() {
            return Err(invalid_arg("out_len is null"));
        }
        let trackers = PROGRAM_TRACKERS
            .lock()
            .unwrap_or_else(|error| error.into_inner());
        let Some(tracker) = trackers.get(&handle) else {
            return Err((4, "invalid handle".to_string()));
        };
        let Some(current) = tracker.visible_current() else {
            return Err((STATUS_EMPTY, "no program status".to_string()));
        };
        let encoded = serde_json::to_string(&json!({
            "state": current.state,
            "kind": current.kind,
            "progress": current.progress,
            "id": current.id,
            "app": current.app,
            "title": current.title,
            "message": current.message,
        }))
        .map_err(|e| invalid_arg(e.to_string()))?;
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

// ---------------- macOS config parsing ----------------

fn parse_theme_directories(value: Option<&str>) -> Result<Option<Vec<String>>, (i32, String)> {
    let Some(value) = value else {
        return Ok(None);
    };
    if value.is_empty() {
        return Ok(None);
    }
    let dirs: Vec<String> = serde_json::from_str(value).map_err(|e| invalid_arg(e.to_string()))?;
    Ok(Some(dirs))
}

#[no_mangle]
pub extern "C" fn gui_mac_config_parse(
    text_ptr: *const u8,
    text_len: usize,
    base_dir: *const u8,
    base_dir_len: usize,
    file: *const u8,
    file_len: usize,
    theme_dirs_json: *const u8,
    theme_dirs_len: usize,
    base_config_json: *const u8,
    base_config_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let source = read_string(text_ptr, text_len)?;
        let base_directory = read_optional(base_dir, base_dir_len)?;
        let file_path = read_optional(file, file_len)?;
        let theme_dirs = parse_theme_directories(read_optional(theme_dirs_json, theme_dirs_len)?)?;
        let base_config = match read_optional(base_config_json, base_config_len)? {
            Some(value) if !value.is_empty() => Some(
                serde_json::from_str::<MacConfig>(value).map_err(|e| invalid_arg(e.to_string()))?,
            ),
            _ => None,
        };
        let result = config::parse_text(
            source,
            base_directory,
            file_path,
            theme_dirs.as_deref(),
            base_config,
        );
        let encoded = serde_json::to_string(&result).map_err(|e| invalid_arg(e.to_string()))?;
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_mac_config_load(
    path: *const u8,
    path_len: usize,
    theme_dirs_json: *const u8,
    theme_dirs_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let file_path = read_string(path, path_len)?;
        let theme_dirs = parse_theme_directories(read_optional(theme_dirs_json, theme_dirs_len)?)?;
        let result = config::load_file(file_path, theme_dirs.as_deref());
        let encoded = serde_json::to_string(&result).map_err(|e| invalid_arg(e.to_string()))?;
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

// ---------------- keybind / key-remap ----------------

#[no_mangle]
pub extern "C" fn gui_keybind_apply_config(
    state_json: *const u8,
    state_len: usize,
    raw: *const u8,
    raw_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let state = match read_optional(state_json, state_len)? {
            Some(value) if !value.is_empty() => Some(
                serde_json::from_str::<MacKeybindState>(value)
                    .map_err(|e| invalid_arg(e.to_string()))?,
            ),
            _ => None,
        };
        let raw_value = read_string(raw, raw_len)?;
        let result = keybind::apply(state.as_ref(), raw_value);
        let encoded = serde_json::to_string(&result).map_err(|e| invalid_arg(e.to_string()))?;
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_keybind_parse_triggers_json(
    input: *const u8,
    input_len: usize,
    separator: *const u8,
    separator_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let input_text = read_string(input, input_len)?;
        let sep = read_optional(separator, separator_len)?
            .filter(|s| !s.is_empty())
            .unwrap_or(">");
        let result = keybind::MacKeybindTriggersResult {
            triggers: keybind::parse_triggers(input_text, sep),
        };
        let encoded = serde_json::to_string(&result).map_err(|e| invalid_arg(e.to_string()))?;
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_keybind_parse_trigger_json(
    input: *const u8,
    input_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let input_text = read_string(input, input_len)?;
        let result = keybind::MacKeybindTriggerResult {
            trigger: keybind::parse_trigger(input_text),
        };
        let encoded = serde_json::to_string(&result).map_err(|e| invalid_arg(e.to_string()))?;
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_keybind_parse_key_json(
    part: *const u8,
    part_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let part_text = read_string(part, part_len)?;
        let key = key_names::parse_key(part_text)
            .map(|key| keybind::MacKeybindTriggerKey::from_trigger_key(&key));
        let result = keybind::MacKeybindKeyResult { key };
        let encoded = serde_json::to_string(&result).map_err(|e| invalid_arg(e.to_string()))?;
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_keybind_fold(codepoint: u32) -> u32 {
    key_names::fold(codepoint)
}

#[no_mangle]
pub extern "C" fn gui_keybind_key_name(
    key: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let Some(name) = key_names::ghostty_name(key) else {
            if !out_len.is_null() {
                *out_len = 0;
            }
            return Err((STATUS_EMPTY, "unknown key".to_string()));
        };
        copy_out(name.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_keybind_w3c_name(
    key: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let Some(name) = key_names::w3c_name(key) else {
            if !out_len.is_null() {
                *out_len = 0;
            }
            return Err((STATUS_EMPTY, "unknown key".to_string()));
        };
        copy_out(name.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_keybind_us_layout_codepoint(key: i32) -> u32 {
    key_names::us_layout_codepoint(key)
}

#[no_mangle]
pub extern "C" fn gui_keyremap_apply_config(
    entries_json: *const u8,
    entries_len: usize,
    raw: *const u8,
    raw_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let existing: Option<Vec<MacKeyRemapEntry>> =
            match read_optional(entries_json, entries_len)? {
                Some(value) if !value.is_empty() => {
                    if value.trim_start().starts_with('[') {
                        Some(serde_json::from_str(value).map_err(|e| invalid_arg(e.to_string()))?)
                    } else {
                        let parsed: key_remap::MacKeyRemapParseResult =
                            serde_json::from_str(value).map_err(|e| invalid_arg(e.to_string()))?;
                        Some(parsed.entries)
                    }
                }
                _ => None,
            };
        let raw_value = read_string(raw, raw_len)?;
        let result = key_remap::apply_config(existing.as_deref(), raw_value);
        let encoded = serde_json::to_string(&result).map_err(|e| invalid_arg(e.to_string()))?;
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_keyremap_apply_state(
    entries: *const GuiKeyRemapEntry,
    count: usize,
    state: *const GuiKeyModState,
    out_state: *mut GuiKeyModState,
) {
    if state.is_null() || out_state.is_null() {
        return;
    }
    let input = unsafe { *state };
    let mut entries_vec = Vec::with_capacity(count);
    if !entries.is_null() {
        for i in 0..count {
            let entry = unsafe { *entries.add(i) };
            entries_vec.push(MacKeyRemapEntry {
                from: entry.from,
                from_right: entry.from_right != 0,
                to: entry.to,
                to_right: entry.to_right != 0,
            });
        }
    }
    let mod_state = KeyModState {
        shift: input.shift != 0,
        ctrl: input.ctrl != 0,
        alt: input.alt != 0,
        super_key: input.super_key != 0,
        caps_lock: input.caps_lock != 0,
        num_lock: input.num_lock != 0,
        shift_right: input.shift_right != 0,
        ctrl_right: input.ctrl_right != 0,
        alt_right: input.alt_right != 0,
        super_right: input.super_right != 0,
    };
    let result = key_remap::apply(&entries_vec, mod_state);
    unsafe {
        *out_state = GuiKeyModState {
            shift: result.shift as u8,
            ctrl: result.ctrl as u8,
            alt: result.alt as u8,
            super_key: result.super_key as u8,
            caps_lock: result.caps_lock as u8,
            num_lock: result.num_lock as u8,
            shift_right: result.shift_right as u8,
            ctrl_right: result.ctrl_right as u8,
            alt_right: result.alt_right as u8,
            super_right: result.super_right as u8,
        };
    }
}
