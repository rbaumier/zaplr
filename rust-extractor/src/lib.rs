mod ax_bindings;
mod ax_objc;
mod extractor;
mod fuzzy_matcher;

use extractor::{extract_elements, print_metrics};
use std::os::raw::c_char;
use std::ffi::CString;

// Re-export fuzzy matcher FFI function
pub use fuzzy_matcher::fuzzy_match_hybrid;

#[repr(C)]
pub struct UIElementC {
    pub title_ptr: *const u8,
    pub title_len: usize,
    pub role_ptr: *const u8,
    pub role_len: usize,
    pub frame_x: f64,
    pub frame_y: f64,
    pub frame_width: f64,
    pub frame_height: f64,
}

#[repr(C)]
pub struct PerformanceMetrics {
    pub total_time_ms: f64,
    pub get_window_ms: f64,
    pub get_children_ms: f64,
    pub parallel_extraction_ms: f64,
    pub deduplication_ms: f64,
    pub element_count: usize,
    pub thread_count: usize,
}

#[repr(C)]
pub enum ExtractionError {
    Success = 0,
    InvalidPid = 1,
    NoWindow = 2,
    AccessibilityDenied = 3,
    Timeout = 4,
    UnknownError = 5,
}

#[repr(C)]
pub struct ExtractionResult {
    pub elements: *mut UIElementC,
    pub count: usize,
    pub metrics: PerformanceMetrics,
    pub error: ExtractionError,
    pub error_message: *const c_char,
}

#[no_mangle]
pub extern "C" fn zaplr_test_connection() -> i32 {
    println!("🦀 Rust library connected successfully!");
    42
}

#[no_mangle]
pub extern "C" fn zaplr_extract_elements(
    pid: i32,
    _window_id: i32,
) -> *mut ExtractionResult {
    match extract_elements(pid) {
        Ok((elements, metrics)) => {
            let count = elements.len();

            // Print detailed metrics (thread_count = 1 for serial extraction)
            print_metrics(&metrics, count, 1);

            // Convert to C types
            // Leak strings to keep them valid for Swift across FFI boundary
            let c_elements: Vec<UIElementC> = elements.into_iter().map(|e| {
                // Box::leak() converts owned String to 'static &str
                // This intentionally leaks memory but keeps strings valid
                let title_str = Box::leak(e.title.into_boxed_str());
                let role_str = Box::leak(e.role.into_boxed_str());

                UIElementC {
                    title_ptr: title_str.as_ptr(),
                    title_len: title_str.len(),
                    role_ptr: role_str.as_ptr(),
                    role_len: role_str.len(),
                    frame_x: e.frame_x,
                    frame_y: e.frame_y,
                    frame_width: e.frame_width,
                    frame_height: e.frame_height,
                }
            }).collect();

            let elements_ptr = Box::into_raw(c_elements.into_boxed_slice()) as *mut UIElementC;

            let result = Box::new(ExtractionResult {
                elements: elements_ptr,
                count,
                metrics: PerformanceMetrics {
                    total_time_ms: metrics.total_time,
                    get_window_ms: metrics.get_window_time,
                    get_children_ms: metrics.get_children_time,
                    parallel_extraction_ms: metrics.extraction_time,
                    deduplication_ms: metrics.deduplication_time,
                    element_count: count,
                    thread_count: 1,  // Serial extraction = 1 thread
                },
                error: ExtractionError::Success,
                error_message: std::ptr::null(),
            });

            Box::into_raw(result)
        }
        Err(msg) => {
            let error_msg = CString::new(msg).unwrap();
            let result = Box::new(ExtractionResult {
                elements: std::ptr::null_mut(),
                count: 0,
                metrics: PerformanceMetrics {
                    total_time_ms: 0.0,
                    get_window_ms: 0.0,
                    get_children_ms: 0.0,
                    parallel_extraction_ms: 0.0,
                    deduplication_ms: 0.0,
                    element_count: 0,
                    thread_count: 0,
                },
                error: ExtractionError::UnknownError,
                error_message: error_msg.into_raw(),
            });

            Box::into_raw(result)
        }
    }
}

#[no_mangle]
pub extern "C" fn zaplr_free_result(result: *mut ExtractionResult) {
    if result.is_null() {
        return;
    }
    unsafe {
        let result = Box::from_raw(result);

        // Free element array
        // Note: Strings inside elements were leaked with Box::leak() to keep them
        // valid across FFI boundary. We intentionally do NOT free them here.
        if !result.elements.is_null() {
            let _ = Vec::from_raw_parts(result.elements, result.count, result.count);
        }

        // Free error message if present
        if !result.error_message.is_null() {
            let _ = CString::from_raw(result.error_message as *mut c_char);
        }
    }
}
