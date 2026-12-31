//! C ABI bridge to the shared `omni_core` crate for Flutter Android.
//!
//! Dart calls these functions through `dart:ffi` (see
//! `lib/core/bridge/omni_core_bridge.dart`). They wrap the same
//! `omni_core::api::dispatch(db, method, args)` used by desktop (Tauri) and web.

use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use std::sync::Mutex;

use omni_core::{api, Db};
use serde_json::{json, Value};

static DB: Mutex<Option<Db>> = Mutex::new(None);

fn cstr(ptr: *const c_char) -> Option<String> {
    if ptr.is_null() {
        return None;
    }
    let raw = unsafe { CStr::from_ptr(ptr) };
    raw.to_str().ok().map(|s| s.to_string())
}

fn json_ptr(value: Value) -> *mut c_char {
    let text = value.to_string();
    CString::new(text)
        .unwrap_or_else(|_| CString::new("{\"error\":\"invalid string\"}").unwrap())
        .into_raw()
}

/// Opens (or creates) the core database at `path`. Returns 0 on success.
#[no_mangle]
pub extern "C" fn omni_core_open(path: *const c_char) -> i32 {
    let Some(path) = cstr(path) else {
        return -1;
    };
    match Db::open(&path) {
        Ok(db) => {
            *DB.lock().unwrap_or_else(|e| e.into_inner()) = Some(db);
            0
        }
        Err(_) => -2,
    }
}

/// Runs one core method. `args` is a JSON object string. Always returns a
/// JSON string: `{ "result": ... }` or `{ "error": "..." }`. Free it with
/// `omni_core_free`.
#[no_mangle]
pub extern "C" fn omni_core_dispatch(method: *const c_char, args: *const c_char) -> *mut c_char {
    let Some(method) = cstr(method) else {
        return json_ptr(json!({ "error": "missing method" }));
    };
    let args_text = cstr(args).unwrap_or_else(|| "{}".to_string());
    let args: Value = serde_json::from_str(&args_text).unwrap_or_else(|_| json!({}));
    let mut guard = DB.lock().unwrap_or_else(|e| e.into_inner());
    let Some(db) = guard.as_mut() else {
        return json_ptr(json!({ "error": "database not open" }));
    };
    match api::dispatch(db, &method, &args) {
        Ok(value) => json_ptr(json!({ "result": value })),
        Err(error) => json_ptr(json!({ "error": error })),
    }
}

/// Closes the database and releases the handle.
#[no_mangle]
pub extern "C" fn omni_core_close() -> i32 {
    *DB.lock().unwrap_or_else(|e| e.into_inner()) = None;
    0
}

/// Frees a string returned by `omni_core_dispatch`.
#[no_mangle]
pub extern "C" fn omni_core_free(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            drop(CString::from_raw(ptr));
        }
    }
}
