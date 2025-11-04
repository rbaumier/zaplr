mod ax_bindings;
mod ax_objc;
mod extractor;
mod fuzzy_matcher;
pub mod label_placement;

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
    InvalidElement = 5,
    AttributeAccessFailed = 6,
    SystemError = 7,
    MemoryPressure = 8,
    TargetAppNotRunning = 9,
    TargetAppTerminated = 10,
    UnknownError = 99,
}

#[repr(C)]
pub enum ErrorSeverity {
    Low = 0,
    Medium = 1,
    High = 2,
    Critical = 3,
}

#[repr(C)]
pub struct ExtractionResult {
    pub elements: *mut UIElementC,
    pub count: usize,
    pub metrics: PerformanceMetrics,
    pub error: ExtractionError,
    pub error_message: *const c_char,
    pub error_severity: ErrorSeverity,
    pub is_recoverable: bool,
    pub error_details: *const c_char,  // Additional error context
}

/// Classify error message into specific error type with metadata
fn classify_error(msg: &str) -> (ExtractionError, ErrorSeverity, bool) {
    // Match error patterns and return (error_type, severity, is_recoverable)
    if msg.contains("Failed to create AX element") || msg.contains("Invalid PID") {
        (ExtractionError::InvalidPid, ErrorSeverity::Critical, false)
    } else if msg.contains("No focused window") {
        (ExtractionError::NoWindow, ErrorSeverity::Medium, true)
    } else if msg.contains("accessibility") || msg.contains("permission") {
        (ExtractionError::AccessibilityDenied, ErrorSeverity::Critical, false)
    } else if msg.contains("timeout") || msg.contains("timed out") {
        (ExtractionError::Timeout, ErrorSeverity::High, true)
    } else if msg.contains("children") {
        (ExtractionError::AttributeAccessFailed, ErrorSeverity::Low, true)
    } else if msg.contains("memory") {
        (ExtractionError::MemoryPressure, ErrorSeverity::High, true)
    } else if msg.contains("not running") {
        (ExtractionError::TargetAppNotRunning, ErrorSeverity::Medium, true)
    } else if msg.contains("terminated") {
        (ExtractionError::TargetAppTerminated, ErrorSeverity::High, true)
    } else {
        (ExtractionError::UnknownError, ErrorSeverity::Medium, true)
    }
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
                error_severity: ErrorSeverity::Low,
                is_recoverable: true,
                error_details: std::ptr::null(),
            });

            Box::into_raw(result)
        }
        Err(msg) => {
            // Classify error to get specific error type, severity, and recoverability
            let (error_type, severity, recoverable) = classify_error(&msg);

            let error_msg = CString::new(msg.clone()).unwrap();

            // Create detailed error context
            let details = format!(
                "PID: {}, Error: {}, Recoverable: {}",
                pid, msg, recoverable
            );
            let error_details = CString::new(details).unwrap();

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
                error: error_type,
                error_message: error_msg.into_raw(),
                error_severity: severity,
                is_recoverable: recoverable,
                error_details: error_details.into_raw(),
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

        // Free error details if present
        if !result.error_details.is_null() {
            let _ = CString::from_raw(result.error_details as *mut c_char);
        }
    }
}

// ============================================================================
// Label Placement FFI
// ============================================================================

use label_placement::{LabelPlacer, LabelInput, LabelPosition};

/// Opaque pointer to LabelPlacer
pub enum LabelPlacerOpaque {}

#[repr(C)]
pub struct LabelInputC {
    pub anchor_x: f64,
    pub anchor_y: f64,
    pub icon_width: f64,
    pub icon_height: f64,
    pub label_width: f64,
    pub label_height: f64,
    pub text_ptr: *const u8,
    pub text_len: usize,
}

#[repr(C)]
pub struct LabelPositionC {
    pub x: f64,
    pub y: f64,
    pub is_default_position: bool,
}

#[no_mangle]
pub extern "C" fn zaplr_label_placer_create(screen_width: f64, screen_height: f64) -> *mut LabelPlacerOpaque {
    let placer = Box::new(LabelPlacer::new(screen_width, screen_height));
    Box::into_raw(placer) as *mut LabelPlacerOpaque
}

#[no_mangle]
pub extern "C" fn zaplr_label_placer_add(placer_ptr: *mut LabelPlacerOpaque, label: LabelInputC) {
    if placer_ptr.is_null() {
        return;
    }

    unsafe {
        let placer = &mut *(placer_ptr as *mut LabelPlacer);

        let text = if label.text_ptr.is_null() {
            String::new()
        } else {
            let slice = std::slice::from_raw_parts(label.text_ptr, label.text_len);
            String::from_utf8_lossy(slice).to_string()
        };

        placer.add_label(LabelInput {
            anchor_x: label.anchor_x,
            anchor_y: label.anchor_y,
            icon_width: label.icon_width,
            icon_height: label.icon_height,
            label_width: label.label_width,
            label_height: label.label_height,
            text,
        });
    }
}

#[no_mangle]
pub extern "C" fn zaplr_label_placer_compute(
    placer_ptr: *mut LabelPlacerOpaque,
    out_count: *mut usize
) -> *mut LabelPositionC {
    if placer_ptr.is_null() || out_count.is_null() {
        return std::ptr::null_mut();
    }

    unsafe {
        let placer = &mut *(placer_ptr as *mut LabelPlacer);
        let positions = placer.compute_positions();

        unsafe {
            *out_count = positions.len();
        }

        let c_positions: Vec<LabelPositionC> = positions
            .into_iter()
            .map(|p| LabelPositionC { x: p.x, y: p.y, is_default_position: p.is_default_position })
            .collect();

        let ptr = Box::into_raw(c_positions.into_boxed_slice()) as *mut LabelPositionC;
        ptr
    }
}

#[no_mangle]
pub extern "C" fn zaplr_label_placer_free(placer_ptr: *mut LabelPlacerOpaque) {
    if placer_ptr.is_null() {
        return;
    }
    unsafe {
        let _ = Box::from_raw(placer_ptr as *mut LabelPlacer);
    }
}

#[no_mangle]
pub extern "C" fn zaplr_label_positions_free(positions: *mut LabelPositionC, count: usize) {
    if positions.is_null() {
        return;
    }
    unsafe {
        let _ = Vec::from_raw_parts(positions, count, count);
    }
}
