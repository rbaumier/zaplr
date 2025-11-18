//! Zaplr Search and Matching
//!
//! This module provides fuzzy matching, label placement, and contextual search functionality.
//!
//! # Modules
//!
//! - `fuzzy_matcher` - String fuzzy matching for search functionality
//! - `label_placement` - Optimal label positioning with collision avoidance
//! - `search_context` - Contextual parent-child search

pub mod fuzzy_matcher;
pub mod label_placement;
pub mod search_context;

// Re-export fuzzy matcher FFI function
pub use fuzzy_matcher::fuzzy_match_hybrid;

// ============================================================================
// Label Placement FFI
// ============================================================================

use label_placement::{LabelPlacer, LabelInput};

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

    unsafe {
        if placer_ptr.is_null() {
            eprintln!("Null placer pointer in zaplr_label_placer_add");
            return;
        }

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
    unsafe {
        if placer_ptr.is_null() {
            eprintln!("Null placer pointer in zaplr_label_placer_compute");
            return std::ptr::null_mut();
        }

        if out_count.is_null() {
            eprintln!("Null output count pointer in zaplr_label_placer_compute");
            return std::ptr::null_mut();
        }

        let placer = &mut *(placer_ptr as *mut LabelPlacer);
        let positions = placer.compute_positions();

        *out_count = positions.len();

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
