//! Zaplr Accessibility Extractor
//!
//! This library provides high-performance UI element extraction and label placement
//! for macOS applications using the Accessibility (AX) API. It's designed to be called
//! from Swift via FFI for integration with the Zaplr application.
//!
//! # Modules
//!
//! - [`extractor`] - Core element extraction from accessibility tree
//! - [`label_placement`] - Optimal label positioning with collision avoidance
//! - `errors` - Structured error types for robust error handling
//! - `fuzzy_matcher` - String fuzzy matching for search functionality
//!
//! # FFI Interface
//!
//! The library exposes C-compatible functions for use from Swift:
//!
//! ## Element Extraction
//!
//! ```c
//! ExtractionResult* zaplr_extract_elements(int32_t pid, int32_t window_id);
//! void zaplr_free_result(ExtractionResult* result);
//! ```
//!
//! ## Label Placement
//!
//! ```c
//! LabelPlacerOpaque* zaplr_label_placer_create(double width, double height);
//! void zaplr_label_placer_add(LabelPlacerOpaque* placer, LabelInputC label);
//! LabelPositionC* zaplr_label_placer_compute(LabelPlacerOpaque* placer, size_t* count);
//! void zaplr_label_placer_free(LabelPlacerOpaque* placer);
//! void zaplr_label_positions_free(LabelPositionC* positions, size_t count);
//! ```
//!
//! ## Fuzzy Matching
//!
//! ```c
//! int32_t fuzzy_match_hybrid(const char* pattern, const char* text);
//! ```
//!
//! # Performance
//!
//! - Element extraction: 20-500ms depending on application complexity
//! - Label placement: <1ms for typical UI (50-100 elements)
//! - Fuzzy matching: <0.1ms per match
//! - Memory-efficient: Automatic cleanup via FFI free functions
//!
//! # Safety
//!
//! All FFI functions handle null pointers safely and validate inputs.
//! Memory management follows "who allocates, frees" principle - Rust allocates,
//! caller must call corresponding free functions.

mod ax_bindings;
mod ax_objc;
mod errors;
mod extractor;
mod ffi_safety;
mod fuzzy_matcher;
pub mod label_placement;

use errors::ExtractionError as ExtractorError;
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

/// Builder for constructing UIElementC instances with type safety and validation
///
/// Provides a fluent API for creating UIElementC structs while ensuring:
/// - All required fields are provided
/// - Frame dimensions are valid (non-negative, finite)
/// - Strings don't contain interior null bytes
/// - Proper CString memory management
///
/// # Examples
///
/// ```ignore
/// let element = UIElementCBuilder::new()
///     .title("Button")
///     .role("AXButton")
///     .frame(10.0, 20.0, 100.0, 30.0)
///     .build()?;
/// ```
pub struct UIElementCBuilder {
    title: Option<String>,
    role: Option<String>,
    frame_x: Option<f64>,
    frame_y: Option<f64>,
    frame_width: Option<f64>,
    frame_height: Option<f64>,
}

impl UIElementCBuilder {
    /// Create a new builder instance
    pub fn new() -> Self {
        Self {
            title: None,
            role: None,
            frame_x: None,
            frame_y: None,
            frame_width: None,
            frame_height: None,
        }
    }

    /// Set the element title (required)
    pub fn title(mut self, title: impl Into<String>) -> Self {
        self.title = Some(title.into());
        self
    }

    /// Set the element role (required)
    pub fn role(mut self, role: impl Into<String>) -> Self {
        self.role = Some(role.into());
        self
    }

    /// Set the element frame coordinates and dimensions (required)
    pub fn frame(mut self, x: f64, y: f64, width: f64, height: f64) -> Self {
        self.frame_x = Some(x);
        self.frame_y = Some(y);
        self.frame_width = Some(width);
        self.frame_height = Some(height);
        self
    }

    /// Build the UIElementC instance with validation
    ///
    /// Returns an error if:
    /// - Required fields are missing
    /// - Frame dimensions are negative or not finite
    /// - Strings contain interior null bytes
    pub fn build(self) -> Result<UIElementC, String> {
        // Validate required fields
        let title = self.title.ok_or("title is required")?;
        let role = self.role.ok_or("role is required")?;
        let frame_x = self.frame_x.ok_or("frame is required")?;
        let frame_y = self.frame_y.ok_or("frame is required")?;
        let frame_width = self.frame_width.ok_or("frame is required")?;
        let frame_height = self.frame_height.ok_or("frame is required")?;

        // Validate frame dimensions
        if frame_width < 0.0 || frame_height < 0.0 ||
           !frame_width.is_finite() || !frame_height.is_finite() ||
           !frame_x.is_finite() || !frame_y.is_finite() {
            return Err(format!(
                "Invalid frame: x={}, y={}, width={}, height={} (must be finite and dimensions non-negative)",
                frame_x, frame_y, frame_width, frame_height
            ));
        }

        // Convert strings to CString with validation
        let title_cstring = CString::new(title)
            .map_err(|e| format!("Title contains interior null byte: {}", e))?;
        let role_cstring = CString::new(role)
            .map_err(|e| format!("Role contains interior null byte: {}", e))?;

        let title_len = title_cstring.as_bytes().len();
        let role_len = role_cstring.as_bytes().len();

        Ok(UIElementC {
            title_ptr: title_cstring.into_raw() as *const u8,
            title_len,
            role_ptr: role_cstring.into_raw() as *const u8,
            role_len,
            frame_x,
            frame_y,
            frame_width,
            frame_height,
        })
    }
}

impl Default for UIElementCBuilder {
    fn default() -> Self {
        Self::new()
    }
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
    // Validate PID
    if pid <= 0 {
        let error_msg = CString::new(format!("Invalid PID: {}. PID must be positive.", pid)).unwrap();
        let error_details = CString::new(format!("PID: {}, Validation failed", pid)).unwrap();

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
            error: ExtractionError::InvalidPid,
            error_message: error_msg.into_raw(),
            error_severity: ErrorSeverity::Critical,
            is_recoverable: false,
            error_details: error_details.into_raw(),
        });

        return Box::into_raw(result);
    }

    match extract_elements(pid) {
        Ok((elements, metrics)) => {
            let count = elements.len();

            // Print detailed metrics (thread_count = 1 for serial extraction)
            print_metrics(&metrics, count, 1);

            // Convert to C types using builder pattern for type safety and validation
            // Builder handles CString conversion and transfers ownership to caller
            let c_elements: Vec<UIElementC> = elements.into_iter().filter_map(|e| {
                UIElementCBuilder::new()
                    .title(e.title)
                    .role(e.role)
                    .frame(e.frame_x, e.frame_y, e.frame_width, e.frame_height)
                    .build()
                    .ok()  // Skip elements that fail validation (e.g., interior null bytes, invalid dimensions)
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
        Err(extractor_error) => {
            // Use structured error information from ExtractorError
            let msg = extractor_error.to_string();
            let (error_type, severity, _recoverable) = classify_error(&msg);

            let error_msg = CString::new(msg.clone()).unwrap();

            // Create detailed error context with structured error information
            let details = format!(
                "PID: {}, Error: {}, Recoverable: {}, Severity: {:?}",
                pid, msg, extractor_error.is_recoverable(), extractor_error.severity()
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
                is_recoverable: extractor_error.is_recoverable(),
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
        let result_box = Box::from_raw(result);

        // Free element array and the strings inside each element
        if !result_box.elements.is_null() {
            // Re-construct the Vec from the raw parts.
            let elements = Vec::from_raw_parts(
                result_box.elements,
                result_box.count,
                result_box.count
            );

            // FIXED: Iterate through the elements to free the CStrings
            for element in elements.iter() {
                // Re-take ownership of the CString from the raw pointer and drop it,
                // freeing the memory.
                drop(CString::from_raw(element.title_ptr as *mut c_char));
                drop(CString::from_raw(element.role_ptr as *mut c_char));
            }
            // `elements` Vec is dropped here, freeing its memory.
        }

        // Free error message if present
        if !result_box.error_message.is_null() {
            drop(CString::from_raw(result_box.error_message as *mut c_char));
        }

        // Free error details if present
        if !result_box.error_details.is_null() {
            drop(CString::from_raw(result_box.error_details as *mut c_char));
        }

        // result_box is dropped here, freeing the ExtractionResult struct itself.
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
    // Validate screen dimensions
    if screen_width <= 0.0 || screen_height <= 0.0 || !screen_width.is_finite() || !screen_height.is_finite() {
        eprintln!("Invalid screen dimensions: {}x{}. Dimensions must be positive and finite.", screen_width, screen_height);
        return std::ptr::null_mut();
    }

    let placer = Box::new(LabelPlacer::new(screen_width, screen_height));
    Box::into_raw(placer) as *mut LabelPlacerOpaque
}

#[no_mangle]
pub extern "C" fn zaplr_label_placer_add(placer_ptr: *mut LabelPlacerOpaque, label: LabelInputC) {
    // Validate label dimensions
    if label.icon_width < 0.0 || label.icon_height < 0.0 ||
       label.label_width < 0.0 || label.label_height < 0.0 ||
       !label.icon_width.is_finite() || !label.icon_height.is_finite() ||
       !label.label_width.is_finite() || !label.label_height.is_finite() ||
       !label.anchor_x.is_finite() || !label.anchor_y.is_finite() {
        eprintln!("Invalid label dimensions: icon={}x{}, label={}x{}, anchor=({}, {})",
                  label.icon_width, label.icon_height,
                  label.label_width, label.label_height,
                  label.anchor_x, label.anchor_y);
        return;
    }

    // Use safety wrapper for opaque pointer dereferencing
    unsafe {
        let placer = match ffi_safety::deref_opaque::<LabelPlacer>(placer_ptr as *mut std::ffi::c_void) {
            Some(p) => p,
            None => {
                eprintln!("Null placer pointer in zaplr_label_placer_add");
                return;
            }
        };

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
    // Use safety wrapper for opaque pointer dereferencing
    unsafe {
        let placer = match ffi_safety::deref_opaque::<LabelPlacer>(placer_ptr as *mut std::ffi::c_void) {
            Some(p) => p,
            None => {
                eprintln!("Null placer pointer in zaplr_label_placer_compute");
                return std::ptr::null_mut();
            }
        };

        let positions = placer.compute_positions();

        // Use safety wrapper for writing to output pointer
        if let Err(e) = ffi_safety::write_output(out_count, positions.len()) {
            eprintln!("Failed to write output count: {}", e);
            return std::ptr::null_mut();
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
    // Use safety wrapper for freeing Vec
    unsafe {
        ffi_safety::free_vec(positions, count);
    }
}
