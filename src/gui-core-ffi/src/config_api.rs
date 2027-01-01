use crate::registry::Table;
use crate::{copy_out, invalid_arg, invalid_handle, run_api, text, ApiResult};
use gui_core::config::config_syntax::RawConfig;
use std::sync::{Arc, RwLock};

pub(crate) static CONFIGS: std::sync::LazyLock<Table<RwLock<RawConfig>>> =
    std::sync::LazyLock::new(Table::new);

pub(crate) fn get_config_arc(handle: u64) -> Option<Arc<RwLock<RawConfig>>> {
    CONFIGS.get(handle)
}

fn lock_config<'a>(guard: &'a Arc<RwLock<RawConfig>>) -> std::sync::RwLockReadGuard<'a, RawConfig> {
    guard.read().unwrap_or_else(|e| e.into_inner())
}

fn lock_config_mut<'a>(
    guard: &'a Arc<RwLock<RawConfig>>,
) -> std::sync::RwLockWriteGuard<'a, RawConfig> {
    guard.write().unwrap_or_else(|e| e.into_inner())
}

unsafe fn get_out_u64(ptr: *mut u64, value: u64) -> ApiResult {
    if ptr.is_null() {
        return Err(invalid_arg("out_handle is null"));
    }
    *ptr = value;
    Ok(())
}

#[no_mangle]
pub extern "C" fn gui_config_create(out_handle: *mut u64) -> i32 {
    run_api(|| unsafe {
        let id = CONFIGS.insert(Arc::new(RwLock::new(RawConfig::new())));
        get_out_u64(out_handle, id)
    })
}

#[no_mangle]
pub extern "C" fn gui_config_parse(input: *const u8, len: usize, out_handle: *mut u64) -> i32 {
    run_api(|| unsafe {
        let doc = RawConfig::parse(text(input, len)?);
        let id = CONFIGS.insert(Arc::new(RwLock::new(doc)));
        get_out_u64(out_handle, id)
    })
}

#[no_mangle]
pub extern "C" fn gui_config_retain(handle: u64) -> i32 {
    run_api(|| {
        if CONFIGS.retain(handle) {
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_config_release(handle: u64) -> i32 {
    run_api(|| {
        if CONFIGS.release(handle) {
            Ok(())
        } else {
            Err(invalid_handle())
        }
    })
}

#[no_mangle]
pub extern "C" fn gui_config_set(
    handle: u64,
    key: *const u8,
    key_len: usize,
    value: *const u8,
    value_len: usize,
) -> i32 {
    run_api(|| unsafe {
        let arc = get_config_arc(handle).ok_or_else(invalid_handle)?;
        let k = text(key, key_len)?;
        let v = text(value, value_len)?;
        lock_config_mut(&arc).set(k, v);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_config_add(
    handle: u64,
    key: *const u8,
    key_len: usize,
    value: *const u8,
    value_len: usize,
) -> i32 {
    run_api(|| unsafe {
        let arc = get_config_arc(handle).ok_or_else(invalid_handle)?;
        let k = text(key, key_len)?;
        let v = text(value, value_len)?;
        lock_config_mut(&arc).add(k, v);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_config_remove(handle: u64, key: *const u8, key_len: usize) -> i32 {
    run_api(|| unsafe {
        let arc = get_config_arc(handle).ok_or_else(invalid_handle)?;
        lock_config_mut(&arc).remove(text(key, key_len)?);
        Ok(())
    })
}

#[no_mangle]
pub extern "C" fn gui_config_get(
    handle: u64,
    key: *const u8,
    key_len: usize,
    index: usize,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let arc = get_config_arc(handle).ok_or_else(invalid_handle)?;
        let k = text(key, key_len)?;
        let guard = lock_config(&arc);
        let value = if index == usize::MAX {
            guard.get(k).map(str::to_owned)
        } else {
            guard.get_all(k).get(index).cloned()
        };
        let value = value.ok_or_else(|| {
            (
                crate::STATUS_EMPTY,
                format!("no value for key '{k}' at index {index}"),
            )
        })?;
        copy_out(value.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_config_encode(
    handle: u64,
    dst: *mut u8,
    cap: usize,
    out_len: *mut usize,
) -> i32 {
    run_api(|| unsafe {
        let arc = get_config_arc(handle).ok_or_else(invalid_handle)?;
        let encoded = lock_config(&arc).encode();
        copy_out(encoded.as_bytes(), dst, cap, out_len)
    })
}

#[no_mangle]
pub extern "C" fn gui_config_apply_overrides(handle: u64, input: *const u8, len: usize) -> i32 {
    run_api(|| unsafe {
        let arc = get_config_arc(handle).ok_or_else(invalid_handle)?;
        let content = text(input, len)?;
        let entries: Vec<String> = content
            .lines()
            .map(str::trim)
            .filter(|line| !line.is_empty())
            .map(str::to_owned)
            .collect();
        lock_config_mut(&arc).apply_overrides(&entries);
        Ok(())
    })
}
