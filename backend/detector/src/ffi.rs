//! FFI bindings for Perl integration

use crate::state::LANGUAGES;
use crate::types::{Config, DetectionRequest};
use crate::{detector, init};
use libc::{c_char, c_double, c_int, c_uint};
use std::ffi::{CStr, CString};
use std::ptr;
use tracing::{debug, error, warn};

/// Initialize the detector system
/// Returns 0 on success, non-zero on error
#[no_mangle]
pub extern "C" fn detector_init() -> c_int {
    match init() {
        Ok(_) => {
            debug!("Detector initialized via FFI");
            0
        }
        Err(e) => {
            error!("Failed to initialize detector via FFI: {}", e);
            1
        }
    }
}

/// Detect languages in a directory
/// Returns 0 on success, non-zero on error
#[no_mangle]
pub extern "C" fn detector_detect(path: *const c_char) -> c_int {
    if path.is_null() {
        error!("Null path provided to detector_detect");
        return 1;
    }
    
    let path_str = match unsafe { CStr::from_ptr(path) }.to_str() {
        Ok(s) => s,
        Err(e) => {
            error!("Invalid UTF-8 in path: {}", e);
            return 2;
        }
    };
    
    debug!("FFI detect request for path: {}", path_str);
    
    let request = DetectionRequest::new(path_str);
    
    match detector().and_then(|d| d.detect(request)) {
        Ok(_detection) => {
            debug!("FFI detection completed successfully");
            0
        }
        Err(e) => {
            error!("FFI detection failed: {}", e);
            3
        }
    }
}

/// Detect languages with custom configuration
#[no_mangle]
pub extern "C" fn detector_detect_with_config(
    path: *const c_char,
    min_percentage: c_double,
    include_hidden: c_int,
    max_depth: c_uint,
) -> c_int {
    if path.is_null() {
        return 1;
    }
    
    let path_str = match unsafe { CStr::from_ptr(path) }.to_str() {
        Ok(s) => s,
        Err(_) => return 2,
    };
    
    let config = Config {
        min_percentage,
        max_depth: max_depth as usize,
        include_hidden: include_hidden != 0,
        cache_enabled: true,
        cache_ttl_seconds: 3600,
        excluded_dirs: Config::default().excluded_dirs,
        excluded_files: Config::default().excluded_files,
    };
    
    let request = DetectionRequest::new(path_str).with_config(config);
    
    match detector().and_then(|d| d.detect(request)) {
        Ok(_) => 0,
        Err(_) => 3,
    }
}

/// Get the primary detected language
/// Returns null-terminated string or null on error
/// Caller must free the returned string with detector_free_string
#[no_mangle]
pub extern "C" fn detector_get_primary_language() -> *mut c_char {
    match LANGUAGES::primary() {
        Ok(Some(lang)) => {
            match CString::new(lang) {
                Ok(c_str) => c_str.into_raw(),
                Err(e) => {
                    error!("Failed to create CString: {}", e);
                    ptr::null_mut()
                }
            }
        }
        Ok(None) => ptr::null_mut(),
        Err(e) => {
            error!("Failed to get primary language: {}", e);
            ptr::null_mut()
        }
    }
}

/// Get all languages as JSON string
/// Returns null-terminated JSON string or null on error
/// Caller must free the returned string with detector_free_string
#[no_mangle]
pub extern "C" fn detector_get_languages_json() -> *mut c_char {
    match LANGUAGES::json() {
        Ok(json) => {
            match CString::new(json) {
                Ok(c_str) => c_str.into_raw(),
                Err(e) => {
                    error!("Failed to create CString for JSON: {}", e);
                    ptr::null_mut()
                }
            }
        }
        Err(e) => {
            error!("Failed to get languages JSON: {}", e);
            ptr::null_mut()
        }
    }
}

/// Get language percentage by name
/// Returns percentage (0.0-100.0) or -1.0 on error
#[no_mangle]
pub extern "C" fn detector_get_language_percentage(name: *const c_char) -> c_double {
    if name.is_null() {
        return -1.0;
    }
    
    let name_str = match unsafe { CStr::from_ptr(name) }.to_str() {
        Ok(s) => s,
        Err(e) => {
            error!("Invalid UTF-8 in language name: {}", e);
            return -1.0;
        }
    };
    
    match LANGUAGES::percentage(name_str) {
        Ok(percentage) => percentage,
        Err(e) => {
            error!("Failed to get language percentage: {}", e);
            -1.0
        }
    }
}

/// Check if detection is currently running
/// Returns 1 if detecting, 0 if not, -1 on error
#[no_mangle]
pub extern "C" fn detector_is_detecting() -> c_int {
    match LANGUAGES::is_detecting() {
        Ok(true) => 1,
        Ok(false) => 0,
        Err(e) => {
            error!("Failed to check detecting status: {}", e);
            -1
        }
    }
}

/// Clear the current detection state
/// Returns 0 on success, non-zero on error
#[no_mangle]
pub extern "C" fn detector_clear() -> c_int {
    match LANGUAGES::clear() {
        Ok(_) => {
            debug!("Detector state cleared via FFI");
            0
        }
        Err(e) => {
            error!("Failed to clear detector state: {}", e);
            1
        }
    }
}

/// Get the number of detected languages
/// Returns count or -1 on error
#[no_mangle]
pub extern "C" fn detector_get_language_count() -> c_int {
    match LANGUAGES::list() {
        Ok(languages) => languages.len() as c_int,
        Err(e) => {
            error!("Failed to get language count: {}", e);
            -1
        }
    }
}

/// Get language name by index (0-based)
/// Returns null-terminated string or null on error/out of bounds
/// Caller must free the returned string with detector_free_string
#[no_mangle]
pub extern "C" fn detector_get_language_name(index: c_uint) -> *mut c_char {
    match LANGUAGES::list() {
        Ok(languages) => {
            let idx = index as usize;
            if idx < languages.len() {
                match CString::new(languages[idx].clone()) {
                    Ok(c_str) => c_str.into_raw(),
                    Err(e) => {
                        error!("Failed to create CString: {}", e);
                        ptr::null_mut()
                    }
                }
            } else {
                warn!("Language index {} out of bounds (total: {})", idx, languages.len());
                ptr::null_mut()
            }
        }
        Err(e) => {
            error!("Failed to get language list: {}", e);
            ptr::null_mut()
        }
    }
}

/// Free a string allocated by the detector
/// Must be called for all strings returned by detector_* functions
#[no_mangle]
pub extern "C" fn detector_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            let _ = CString::from_raw(ptr);
        }
    }
}

/// Get detector version string
/// Returns null-terminated version string (statically allocated, do not free)
#[no_mangle]
pub extern "C" fn detector_version() -> *const c_char {
    b"0.1.0\0".as_ptr() as *const c_char
}

