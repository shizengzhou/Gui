use std::collections::HashSet;
use std::sync::{Arc, LazyLock};

use crate::registry::Table;
use crate::{bytes, copy_out, invalid_arg, invalid_handle, run_api, text, ApiResult, STATUS_EMPTY};
use gui_core::actions::action_catalog as cat;
use gui_core::input::keys::key_table as kt;
use gui_core::input::keys::keybind_edit as edit;
use gui_core::input::keys::keybinds::{KeybindMatchInfo, Keybinds};

static KEYBINDS_TABLE: LazyLock<Table<Keybinds>> = LazyLock::new(Table::new);

#[repr(C)]
pub struct GuiActionRowMeta {
    pub group: i32,
    pub scope: i32,
    pub precondition: i32,
    pub in_palette: i32,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, Default)]
pub struct GuiKeybindOutcome {
    pub kind: i32,
    pub performable: i32,
    pub all: i32,
    pub unconsumed: i32,
    pub has_table: i32,
    pub has_action: i32,
    pub reserved: i32,
    pub reserved2: i32,
}

const _: () = assert!(std::mem::size_of::<GuiActionRowMeta>() == 16);
const _: () = assert!(std::mem::size_of::<GuiKeybindOutcome>() == 32);

unsafe fn write_bool(out: *mut i32, value: bool) -> ApiResult {
    if out.is_null() {
        return Err(invalid_arg("out_bool is null"));
    }
    *out = value as i32;
    Ok(())
}

fn encode_string_list(items: &[String]) -> Vec<u8> {
    let mut out = Vec::new();
    for item in items {
        out.extend_from_slice(item.as_bytes());
        out.push(0);
    }
    out
}

fn encode_pairs(pairs: &[(String, String)]) -> Vec<u8> {
    let mut out = Vec::new();
    for (a, b) in pairs {
        out.extend_from_slice(a.as_bytes());
        out.push(0);
        out.extend_from_slice(b.as_bytes());
        out.push(0);
    }
    out
}

unsafe fn decode_string_list(ptr: *const u8, len: usize) -> Result<Vec<String>, (i32, String)> {
    let raw = bytes(ptr, len)?;
    if raw.is_empty() {
        return Ok(Vec::new());
    }
    if raw.last() != Some(&0) {
        return Err(invalid_arg("NUL-terminated string list must end with NUL"));
    }
    let body = &raw[..raw.len() - 1];
    if body.is_empty() {
        return Ok(vec![String::new()]);
    }
    body.split(|&b| b == 0)
        .map(|part| {
            std::str::from_utf8(part)
                .map(str::to_owned)
                .map_err(|_| invalid_arg("string list item is not UTF-8"))
        })
        .collect()
}

unsafe fn parse_tables(
    tables_ptr: *const u8,
    tables_len: usize,
    has_tables: i32,
) -> Result<Option<Vec<String>>, (i32, String)> {
    if has_tables == 0 {
        Ok(None)
    } else if has_tables == 1 {
        Ok(Some(decode_string_list(tables_ptr, tables_len)?))
    } else {
        Err(invalid_arg("has_tables must be 0 or 1"))
    }
}

unsafe fn parse_can_perform(
    can_mode: i32,
    can_list: *const u8,
    can_list_len: usize,
) -> Result<Option<Box<dyn Fn(&str) -> bool>>, (i32, String)> {
    match can_mode {
        0 => Ok(None),
        1 => Ok(Some(Box::new(|_| true))),
        2 => Ok(Some(Box::new(|_| false))),
        3 => {
            let set: HashSet<String> = decode_string_list(can_list, can_list_len)?
                .into_iter()
                .collect();
            Ok(Some(Box::new(move |action: &str| set.contains(action))))
        }
        _ => Err(invalid_arg("can_mode must be 0..=3")),
    }
}

fn get_keybinds(handle: u64) -> Result<Arc<Keybinds>, (i32, String)> {
    KEYBINDS_TABLE.get(handle).ok_or_else(invalid_handle)
}

fn fill_meta(row: &cat::ActionMeta) -> GuiActionRowMeta {
    GuiActionRowMeta {
        group: row.group,
        scope: row.scope,
        precondition: row.precondition,
        in_palette: row.in_palette as i32,
    }
}

// ---------------- KeyMap ----------------

#[no_mangle]
pub extern "C" fn gui_key_to_ghostty(terminal_key: i32, out_ghostty_key: *mut i32) -> i32 {
    run_api(|| unsafe {
        if out_ghostty_key.is_null() {
            return Err(invalid_arg("out_ghostty_key is null"));
        }
        *out_ghostty_key = kt::from_terminal_key(terminal_key);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_terminal_key_from_ghostty(
    ghostty_key: i32,
    out_terminal_key: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        if out_terminal_key.is_null() {
            return Err(invalid_arg("out_terminal_key is null"));
        }
        *out_terminal_key = ghostty_key;
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_key_is_text_key(key: i32, out_bool: *mut i32) -> i32 {
    run_api(|| unsafe { write_bool(out_bool, kt::is_text_key(key)) })
}

#[no_mangle]
pub extern "C" fn gui_key_is_modifier_key(key: i32, out_bool: *mut i32) -> i32 {
    run_api(|| unsafe { write_bool(out_bool, kt::is_modifier_key(key)) })
}

// ---------------- ActionCatalog ----------------

#[no_mangle]
pub extern "C" fn gui_action_catalog_count() -> usize {
    cat::ALL.len()
}

#[no_mangle]
pub extern "C" fn gui_action_catalog_meta(index: usize, out: *mut GuiActionRowMeta) -> i32 {
    run_api(|| unsafe {
        if out.is_null() {
            return Err(invalid_arg("out meta is null"));
        }
        let row = cat::ALL
            .get(index)
            .ok_or_else(|| invalid_arg("action index out of range"))?;
        *out = fill_meta(row);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_action_catalog_field(
    index: usize,
    field_id: i32,
    vertical_tabs: i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let row = cat::ALL
            .get(index)
            .ok_or_else(|| invalid_arg("action index out of range"))?;
        let value: &str = match field_id {
            0 => row.id,
            1 => row.label(vertical_tabs != 0),
            2 => row.hint,
            _ => {
                return Err(invalid_arg(
                    "field_id must be 0 (id), 1 (label), or 2 (hint)",
                ))
            }
        };
        copy_out(value.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_action_catalog_group_count() -> usize {
    cat::GROUPS.len()
}

#[no_mangle]
pub extern "C" fn gui_action_catalog_group(
    index: usize,
    out_group: *mut i32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out_group.is_null() {
            return Err(invalid_arg("out_group is null"));
        }
        let (group, title) = cat::GROUPS
            .get(index)
            .ok_or_else(|| invalid_arg("group index out of range"))?;
        copy_out(title.as_bytes(), dst, cap, out_len)?;
        *out_group = *group;
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_action_find(id: *const u8, id_len: usize, out_index: *mut usize) -> i32 {
    run_api(|| unsafe {
        if out_index.is_null() {
            return Err(invalid_arg("out_index is null"));
        }
        let needle = text(id, id_len)?;
        match cat::find_index(needle) {
            Some(idx) => {
                *out_index = idx;
                Ok(())
            }
            None => Err((STATUS_EMPTY, "action not in catalog".to_owned())),
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_action_is_surface(action: *const u8, len: usize, out_bool: *mut i32) -> i32 {
    run_api(|| unsafe { write_bool(out_bool, cat::is_surface(text(action, len)?)) })
}

// ---------------- Keybinds ----------------

#[no_mangle]
pub extern "C" fn gui_keybinds_format(
    mods: i32,
    terminal_key: i32,
    codepoint: u32,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        match Keybinds::format(mods, terminal_key, codepoint) {
            Some(s) => copy_out(s.as_bytes(), dst, cap, out_len),
            None => {
                if !out_len.is_null() {
                    *out_len = 0;
                }
                Err((STATUS_EMPTY, "unmapped key chord".to_owned()))
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_display(
    chord: *const u8,
    chord_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        copy_out(
            Keybinds::display(text(chord, chord_len)?).as_bytes(),
            dst,
            cap,
            out_len,
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_is_default_chord(
    chord: *const u8,
    chord_len: usize,
    out_bool: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        write_bool(
            out_bool,
            Keybinds::is_default_chord(text(chord, chord_len)?),
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_default_action_ids(
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| {
        let ids: Vec<String> = Keybinds::default_action_ids()
            .into_iter()
            .map(str::to_owned)
            .collect();
        unsafe { copy_out(&encode_string_list(&ids), dst, cap, out_len) }
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_create_from_lines(
    lines_blob: *const u8,
    lines_len: usize,
    out_handle: *mut u64,
) -> i32 {
    run_api(|| unsafe {
        if out_handle.is_null() {
            return Err(invalid_arg("out_handle is null"));
        }
        let content = text(lines_blob, lines_len)?;
        let lines: Vec<String> = if content.is_empty() {
            Vec::new()
        } else {
            content.split('\n').map(str::to_owned).collect()
        };
        let handle = KEYBINDS_TABLE.insert(Arc::new(Keybinds::from_lines(&lines)));
        *out_handle = handle;
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_retain(handle: u64) -> i32 {
    run_api(|| {
        if KEYBINDS_TABLE.retain(handle) {
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_release(handle: u64) -> i32 {
    run_api(|| {
        if KEYBINDS_TABLE.release(handle) {
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

macro_rules! keybinds_bool_getter {
    ($name:ident, $method:expr) => {
        #[no_mangle]
        pub extern "C" fn $name(handle: u64, out_bool: *mut i32) -> i32 {
            run_api(|| unsafe {
                let kb = get_keybinds(handle)?;
                let value: bool = $method(&kb);
                write_bool(out_bool, value)
            })
        }
    };
}

keybinds_bool_getter!(gui_keybinds_has_codepoints, |kb: &Keybinds| kb
    .has_codepoints());
keybinds_bool_getter!(gui_keybinds_cleared, |kb: &Keybinds| kb.cleared());
keybinds_bool_getter!(gui_keybinds_has_all, |kb: &Keybinds| kb.has_all());
keybinds_bool_getter!(gui_keybinds_has_performable, |kb: &Keybinds| kb
    .has_performable());

#[no_mangle]
pub extern "C" fn gui_keybinds_has_table(
    handle: u64,
    name: *const u8,
    name_len: usize,
    out_bool: *mut i32,
) -> i32 {
    run_api(|| unsafe {
        let kb = get_keybinds(handle)?;
        write_bool(out_bool, kb.has_table(text(name, name_len)?))
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_label(
    handle: u64,
    action_id: *const u8,
    action_id_len: usize,
    fallback: *const u8,
    fallback_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let kb = get_keybinds(handle)?;
        let label = kb.label(
            text(action_id, action_id_len)?,
            text(fallback, fallback_len)?,
        );
        copy_out(label.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_canonical_chords(
    handle: u64,
    action_id: *const u8,
    action_id_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let kb = get_keybinds(handle)?;
        copy_out(
            &encode_string_list(&kb.canonical_chords(text(action_id, action_id_len)?)),
            dst,
            cap,
            out_len,
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_chords(
    handle: u64,
    action_id: *const u8,
    action_id_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let kb = get_keybinds(handle)?;
        copy_out(
            &encode_string_list(&kb.chords(text(action_id, action_id_len)?)),
            dst,
            cap,
            out_len,
        )
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_action_for_chord(
    handle: u64,
    chord: *const u8,
    chord_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let kb = get_keybinds(handle)?;
        match kb.action_for_chord(text(chord, chord_len)?) {
            Some(action) => copy_out(action.as_bytes(), dst, cap, out_len),
            None => {
                if !out_len.is_null() {
                    *out_len = 0;
                }
                Err((STATUS_EMPTY, "no binding for chord".to_owned()))
            }
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_effective(
    handle: u64,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| {
        let kb = get_keybinds(handle)?;
        unsafe { copy_out(&encode_pairs(&kb.effective()), dst, cap, out_len) }
    })
}

#[no_mangle]
pub extern "C" fn gui_keybinds_global(
    handle: u64,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| {
        let kb = get_keybinds(handle)?;
        unsafe { copy_out(&encode_pairs(&kb.global_list()), dst, cap, out_len) }
    })
}

fn fill_outcome_info(info: &KeybindMatchInfo, has_action: bool) -> GuiKeybindOutcome {
    GuiKeybindOutcome {
        performable: info.performable as i32,
        all: info.all as i32,
        unconsumed: info.unconsumed as i32,
        has_table: info.table.is_some() as i32,
        has_action: has_action as i32,
        ..GuiKeybindOutcome::default()
    }
}

#[allow(clippy::too_many_arguments)]
#[no_mangle]
pub extern "C" fn gui_keybinds_resolve(
    handle: u64,
    mods: i32,
    terminal_key: i32,
    codepoint: u32,
    tables: *const u8,
    tables_len: usize,
    has_tables: i32,
    can_mode: i32,
    can_list: *const u8,
    can_list_len: usize,
    out: *mut GuiKeybindOutcome,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out.is_null() {
            return Err(invalid_arg("out outcome is null"));
        }
        let kb = get_keybinds(handle)?;
        let tables_vec = parse_tables(tables, tables_len, has_tables)?;
        let can_perform = parse_can_perform(can_mode, can_list, can_list_len)?;
        let result = kb.resolve(
            mods,
            terminal_key,
            codepoint,
            tables_vec.as_deref(),
            can_perform.as_deref(),
        );

        let has_action = result.action.is_some();
        let mut outcome = fill_outcome_info(&result.info, has_action);
        outcome.kind = result.kind as i32;
        let packed = format!(
            "{}\0{}",
            result.action.as_deref().unwrap_or(""),
            result.info.table.as_deref().unwrap_or("")
        );
        copy_out(packed.as_bytes(), dst, cap, out_len)?;
        *out = outcome;
        Ok(())
    })
}

#[allow(clippy::too_many_arguments)]
#[no_mangle]
pub extern "C" fn gui_keybinds_step(
    handle: u64,
    has_pending: i32,
    pending: *const u8,
    pending_len: usize,
    mods: i32,
    terminal_key: i32,
    codepoint: u32,
    tables: *const u8,
    tables_len: usize,
    has_tables: i32,
    can_mode: i32,
    can_list: *const u8,
    can_list_len: usize,
    out: *mut GuiKeybindOutcome,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        if out.is_null() {
            return Err(invalid_arg("out outcome is null"));
        }
        if has_pending != 0 && has_pending != 1 {
            return Err(invalid_arg("has_pending must be 0 or 1"));
        }
        let kb = get_keybinds(handle)?;
        let pending_str = if has_pending == 1 {
            Some(text(pending, pending_len)?)
        } else {
            None
        };
        let tables_vec = parse_tables(tables, tables_len, has_tables)?;
        let can_perform = parse_can_perform(can_mode, can_list, can_list_len)?;
        let result = kb.step(
            pending_str,
            mods,
            terminal_key,
            codepoint,
            tables_vec.as_deref(),
            can_perform.as_deref(),
        );

        let has_action = result.action.is_some();
        let mut outcome = fill_outcome_info(&result.info, has_action);
        outcome.kind = result.kind as i32;
        let packed = format!(
            "{}\0{}\0{}",
            result.action.as_deref().unwrap_or(""),
            result.next,
            result.info.table.as_deref().unwrap_or("")
        );
        copy_out(packed.as_bytes(), dst, cap, out_len)?;
        *out = outcome;
        Ok(())
    })
}

// ---------------- KeybindEdit ----------------

#[allow(clippy::too_many_arguments)]
#[no_mangle]
pub extern "C" fn gui_keybind_edit_set_binding(
    lines: *const u8,
    lines_len: usize,
    action: *const u8,
    action_len: usize,
    has_old: i32,
    old_chord: *const u8,
    old_chord_len: usize,
    has_chord: i32,
    chord: *const u8,
    chord_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let line_list = decode_string_list(lines, lines_len)?;
        let action_s = text(action, action_len)?;
        let old_s = if has_old != 0 {
            Some(text(old_chord, old_chord_len)?)
        } else {
            None
        };
        let new_s = if has_chord != 0 {
            Some(text(chord, chord_len)?)
        } else {
            None
        };
        let result = edit::set_binding(&line_list, action_s, old_s, new_s);
        copy_out(&encode_string_list(&result), dst, cap, out_len)
    })
}

#[allow(clippy::too_many_arguments)]
#[no_mangle]
pub extern "C" fn gui_keybind_edit_steal_binding(
    lines: *const u8,
    lines_len: usize,
    owner: *const u8,
    owner_len: usize,
    action: *const u8,
    action_len: usize,
    has_old: i32,
    old_chord: *const u8,
    old_chord_len: usize,
    chord: *const u8,
    chord_len: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let line_list = decode_string_list(lines, lines_len)?;
        let old_s = if has_old != 0 {
            Some(text(old_chord, old_chord_len)?)
        } else {
            None
        };
        let result = edit::steal_binding(
            &line_list,
            text(owner, owner_len)?,
            text(action, action_len)?,
            old_s,
            text(chord, chord_len)?,
        );
        copy_out(&encode_string_list(&result), dst, cap, out_len)
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keybinds_ffi_handle_lifecycle_and_resolve() {
        let mut h = 0u64;
        let lines_nl = "ctrl+shift+y=new_tab";
        assert_eq!(
            gui_keybinds_create_from_lines(lines_nl.as_ptr(), lines_nl.len(), &mut h),
            crate::STATUS_OK
        );
        assert_ne!(h, 0);
        assert_eq!(gui_keybinds_retain(h), crate::STATUS_OK);

        let mut outcome = GuiKeybindOutcome::default();
        let mut buf = [0u8; 128];
        let mut written = 0usize;
        assert_eq!(
            gui_keybinds_resolve(
                h,
                2 | 1,
                kt::Y,
                0,
                std::ptr::null(),
                0,
                0,
                0,
                std::ptr::null(),
                0,
                &mut outcome,
                buf.as_mut_ptr(),
                buf.len(),
                &mut written,
            ),
            crate::STATUS_OK
        );
        assert_eq!(outcome.kind, 1);
        let packed = std::str::from_utf8(&buf[..written]).unwrap();
        assert_eq!(packed, "new_tab\0");

        assert_eq!(gui_keybinds_release(h), crate::STATUS_OK);
        let mut flag = 0i32;
        assert_eq!(gui_keybinds_cleared(h, &mut flag), crate::STATUS_OK);
        assert_eq!(gui_keybinds_release(h), crate::STATUS_OK);
        assert_eq!(
            gui_keybinds_cleared(h, &mut flag),
            crate::STATUS_INVALID_HANDLE
        );
        assert_eq!(gui_keybinds_retain(h), crate::STATUS_INVALID_HANDLE);
    }
}
