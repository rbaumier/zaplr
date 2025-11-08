//! UI element extraction from macOS accessibility API
//!
//! This module provides functionality to extract UI elements from running applications
//! using the macOS Accessibility (AX) API. It handles the complex process of traversing
//! the accessibility tree, filtering relevant elements, and deduplicating results.
//!
//! # Architecture
//!
//! The extraction process follows these steps:
//! 1. Create AX element for target process (PID)
//! 2. Get focused window from the application
//! 3. Retrieve child elements recursively
//! 4. Filter out containers and hidden elements
//! 5. Extract element attributes (title, role, frame)
//! 6. Deduplicate based on position and content
//!
//! # Examples
//!
//! ## Basic extraction
//!
//! ```ignore
//! use zaplr_ax::extractor::extract_elements;
//!
//! let pid = 1234; // Target application PID
//! match extract_elements(pid) {
//!     Ok((elements, metrics)) => {
//!         debug_println!("Extracted {} elements in {:.1}ms",
//!                  elements.len(), metrics.total_time);
//!         for element in elements {
//!             debug_println!("{}: {} at ({}, {})",
//!                      element.role, element.title,
//!                      element.frame_x, element.frame_y);
//!         }
//!     }
//!     Err(e) => eprintln!("Extraction failed: {}", e),
//! }
//! ```
//!
//! ## Performance monitoring
//!
//! ```ignore
//! use zaplr_ax::extractor::{extract_elements, print_metrics};
//!
//! let (elements, metrics) = extract_elements(1234)?;
//! print_metrics(&metrics, elements.len(), 1);
//! // Prints detailed timing breakdown
//! ```
//!
//! # Performance
//!
//! - Typical extraction: 20-100ms for simple apps, 100-500ms for complex browsers
//! - Element deduplication: ~0.1-1ms depending on element count
//! - Recursive traversal: Limited to MAX_DEPTH (10) to prevent infinite loops
//! - Memory-efficient: Uses streaming extraction, no large intermediate buffers

// Debug logging macro - only prints when debug-logging feature is enabled
#[cfg(feature = "debug-logging")]
macro_rules! debug_println {
    ($($arg:tt)*) => {
        debug_println!($($arg)*);
    };
}

#[cfg(not(feature = "debug-logging"))]
macro_rules! debug_println {
    ($($arg:tt)*) => {{}};
}

use crate::extractor::ax_bindings::*;
use crate::extractor::ax_objc::{AXElement, with_autorelease_pool};
use crate::extractor::errors::ExtractionError;
use std::collections::HashSet;
use std::time::Instant;
use core_foundation::base::TCFType;
use core_foundation::string::CFString;

// Type alias for clarity
type AXUIElementRef = *const std::os::raw::c_void;

const MAX_DEPTH: usize = 10;
const MIN_ELEMENT_SIZE: f64 = 4.0;

#[derive(Clone)]
pub struct UIElement {
    pub title: String,
    pub role: String,
    pub frame_x: f64,
    pub frame_y: f64,
    pub frame_width: f64,
    pub frame_height: f64,
}

pub struct Metrics {
    pub total_time: f64,
    pub get_window_time: f64,
    pub get_children_time: f64,
    pub extraction_time: f64,
    pub deduplication_time: f64,
}

pub fn print_metrics(_m: &Metrics, _count: usize, _threads: usize) {
    debug_println!("┌─────────────────────────────────────────────────┐");
    debug_println!("│ 🦀 Rust Extraction Metrics                      │");
    debug_println!("├─────────────────────────────────────────────────┤");
    debug_println!("│ Total time:        {:8.1} ms                │", _m.total_time);
    debug_println!("│   Get window:      {:8.1} ms ({:5.1}%)      │", _m.get_window_time, _m.get_window_time / _m.total_time * 100.0);
    debug_println!("│   Get children:    {:8.1} ms ({:5.1}%)      │", _m.get_children_time, _m.get_children_time / _m.total_time * 100.0);
    debug_println!("│   Extraction:      {:8.1} ms ({:5.1}%)      │", _m.extraction_time, _m.extraction_time / _m.total_time * 100.0);
    debug_println!("│   Deduplication:   {:8.1} ms ({:5.1}%)      │", _m.deduplication_time, _m.deduplication_time / _m.total_time * 100.0);
    debug_println!("├─────────────────────────────────────────────────┤");
    debug_println!("│ Elements extracted: {:6}                      │", _count);
    debug_println!("│ Threads used:       {:6}                      │", _threads);
    debug_println!("│ Throughput:         {:6.0} elem/sec           │", _count as f64 / _m.total_time * 1000.0);
    debug_println!("└─────────────────────────────────────────────────┘");
}

unsafe fn get_focused_window(app_element: &AXElement) -> Option<AXElement> {
    use core_foundation::base::CFTypeRef;

    let attr_name = CFString::new(K_AX_FOCUSED_WINDOW_ATTRIBUTE);
    let mut value: CFTypeRef = std::ptr::null();

    let result = AXUIElementCopyAttributeValue(
        app_element.as_ptr(),
        attr_name.as_concrete_TypeRef() as CFStringRef,
        &mut value,
    );

    if result == AXError::Success as i32 && !value.is_null() {
        // AXUIElementCopyAttributeValue returns a retained reference (+1 retain count)
        // Use from_retained() to take ownership without additional retain
        AXElement::from_retained(value as *const std::os::raw::c_void)
    } else {
        None
    }
}

unsafe fn should_skip_container(role: &str) -> bool {
    matches!(
        role,
        "AXScrollArea" | "AXGroup" | "AXSplitGroup" | "AXList" | "AXTable" | "AXOutline"
    )
}

unsafe fn extract_recursive(
    element_ptr: AXUIElementRef,
    depth: usize,
    elements: &mut Vec<UIElement>,
) {
    if depth >= MAX_DEPTH {
        return;
    }

    // Check if hidden early
    if get_bool_attribute(element_ptr, K_AX_HIDDEN_ATTRIBUTE) {
        return;
    }

    // Get role first to decide if we should extract this element
    let role = match get_string_attribute(element_ptr, K_AX_ROLE_ATTRIBUTE) {
        Some(r) => r,
        None => return,
    };

    // Skip pure container elements but recurse into their children
    let should_extract = !should_skip_container(&role);

    if should_extract {
        // Get title
        let title = get_string_attribute(element_ptr, K_AX_TITLE_ATTRIBUTE)
            .or_else(|| get_string_attribute(element_ptr, K_AX_VALUE_ATTRIBUTE))
            .or_else(|| get_string_attribute(element_ptr, K_AX_DESCRIPTION_ATTRIBUTE))
            .unwrap_or_default();

        // Skip if no title
        if !title.is_empty() {
            // Get frame
            if let Some((x, y, width, height)) = get_frame(element_ptr) {
                // Skip tiny elements
                if width >= MIN_ELEMENT_SIZE && height >= MIN_ELEMENT_SIZE {
                    elements.push(UIElement {
                        title,
                        role,
                        frame_x: x,
                        frame_y: y,
                        frame_width: width,
                        frame_height: height,
                    });
                }
            }
        }
    }

    // Recurse into children - work with raw pointers, don't wrap
    if let Some(children_ptrs) = get_array_attribute(element_ptr, K_AX_CHILDREN_ATTRIBUTE) {
        for child_ptr in children_ptrs {
            extract_recursive(child_ptr, depth + 1, elements);
        }
    }
}

pub fn extract_elements(pid: i32) -> Result<(Vec<UIElement>, Metrics), ExtractionError> {
    // Wrap ENTIRE extraction in autorelease pool to prevent Objective-C leaks
    with_autorelease_pool(|| {
        debug_println!("🦀 extract_elements: Starting extraction for PID {}", pid);
        let total_start = Instant::now();

        unsafe {
            debug_println!("🦀 Creating AX element for PID {}", pid);
            let app_element_ptr = AXUIElementCreateApplication(pid);
            // AXUIElementCreateApplication returns a NEW retained reference
            // Use from_retained() to take ownership without extra retain
            let app_element = AXElement::from_retained(app_element_ptr)
                .ok_or(ExtractionError::InvalidProcess {
                    pid,
                    reason: "Failed to create AX element".to_string(),
                })?;
            debug_println!("🦀 AX element created successfully");

            debug_println!("🦀 Getting focused window...");
            let window_start = Instant::now();
            let window = get_focused_window(&app_element)
                .ok_or(ExtractionError::NoFocusedWindow { pid })?;
            let window_time = window_start.elapsed().as_secs_f64() * 1000.0;
            debug_println!("🦀 Got focused window in {:.1}ms", window_time);

            debug_println!("🦀 Getting window children...");
            let children_start = Instant::now();
            let children_ptrs = get_array_attribute(window.as_ptr(), K_AX_CHILDREN_ATTRIBUTE)
                .ok_or(ExtractionError::ChildrenAccessFailed {
                    pid,
                    reason: "Failed to get window children attribute".to_string(),
                })?;
            let children_time = children_start.elapsed().as_secs_f64() * 1000.0;
            debug_println!("🦀 Got {} children in {:.1}ms", children_ptrs.len(), children_time);

            debug_println!("🦀 Starting recursive extraction...");
            let extraction_start = Instant::now();
            let mut elements = Vec::new();
            for (i, child_ptr) in children_ptrs.iter().enumerate() {
                if i % 10 == 0 {
                    debug_println!("🦀 Processing child {}/{}", i, children_ptrs.len());
                }
                extract_recursive(*child_ptr, 0, &mut elements);
            }
            let extraction_time = extraction_start.elapsed().as_secs_f64() * 1000.0;
            debug_println!("🦀 Recursive extraction complete: {} elements in {:.1}ms", elements.len(), extraction_time);

            debug_println!("🦀 Deduplicating...");
            let dedupe_start = Instant::now();
            let unique = deduplicate(elements);
            let dedupe_time = dedupe_start.elapsed().as_secs_f64() * 1000.0;
            debug_println!("🦀 Deduplication complete: {} unique elements in {:.1}ms", unique.len(), dedupe_time);

            let total_time = total_start.elapsed().as_secs_f64() * 1000.0;

            let metrics = Metrics {
                total_time,
                get_window_time: window_time,
                get_children_time: children_time,
                extraction_time,
                deduplication_time: dedupe_time,
            };

            debug_println!("🦀 Extraction complete! Total time: {:.1}ms", total_time);
            Ok((unique, metrics))
        }
    })
}

fn deduplicate(elements: Vec<UIElement>) -> Vec<UIElement> {
    let mut seen = HashSet::new();
    let mut unique = Vec::new();
    let mut duplicate_count = 0;

    for element in elements {
        // Round frame values to 1 decimal place to match Swift implementation
        // Swift code: round(value * 10) / 10
        let x = (element.frame_x * 10.0).round() / 10.0;
        let y = (element.frame_y * 10.0).round() / 10.0;
        let w = (element.frame_width * 10.0).round() / 10.0;
        let h = (element.frame_height * 10.0).round() / 10.0;

        // Use same key format as Swift: "title|role|x|y|w|h"
        // This ensures Rust and Swift deduplication behave identically
        let key = format!("{}|{}|{:.1}|{:.1}|{:.1}|{:.1}",
            element.title,
            element.role,
            x, y, w, h
        );

        if seen.insert(key) {
            unique.push(element);
        } else {
            duplicate_count += 1;
        }
    }

    if duplicate_count > 0 {
        debug_println!("🔄 Deduplication: {} -> {} (removed {} duplicates)",
            original_count, unique.len(), duplicate_count);
    }

    unique
}
