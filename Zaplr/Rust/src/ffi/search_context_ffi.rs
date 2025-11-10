use std::os::raw::{c_char, c_void};
use std::ffi::{CStr, CString};
use crate::extractor::search_context::SearchContext;
use crate::extractor::fuzzy_matcher::{Rect, MatchResult};

/// FFI result structure for contextual search
#[repr(C)]
pub struct ContextualSearchResult {
    pub matches: *mut MatchResult,
    pub matches_count: usize,
    pub parent_index: i32, // -1 if no parent
}

/// Perform contextual search with space-separated segments
#[no_mangle]
pub extern "C" fn search_with_context(
    query: *const c_char,
    candidates: *const *const c_char,
    candidates_len: usize,
    rects: *const Rect,
    rects_len: usize,
    focused_indices: *const usize,
    focused_indices_len: usize,
    results_out: *mut MatchResult,
    results_capacity: usize,
) -> usize {
    if query.is_null() || candidates.is_null() || results_out.is_null() {
        return 0;
    }

    // Convert C strings to Rust
    let query_str = unsafe {
        match CStr::from_ptr(query).to_str() {
            Ok(s) => s,
            Err(_) => return 0,
        }
    };

    let candidates_vec: Vec<&str> = unsafe {
        std::slice::from_raw_parts(candidates, candidates_len)
            .iter()
            .filter_map(|&ptr| {
                if ptr.is_null() {
                    None
                } else {
                    CStr::from_ptr(ptr).to_str().ok()
                }
            })
            .collect()
    };

    let rects_vec: Vec<Rect> = if !rects.is_null() && rects_len == candidates_len {
        unsafe { std::slice::from_raw_parts(rects, rects_len).to_vec() }
    } else {
        // Create dummy rects if not provided
        vec![Rect { x: 0.0, y: 0.0, width: 1.0, height: 1.0 }; candidates_len]
    };

    let focused_indices_vec: Vec<usize> = if !focused_indices.is_null() {
        unsafe { std::slice::from_raw_parts(focused_indices, focused_indices_len).to_vec() }
    } else {
        vec![0]
    };

    // Perform contextual search
    let ctx = SearchContext::new();
    let parent_idx = if focused_indices_vec.is_empty() { 0 } else { focused_indices_vec[0] };
    let results = ctx.search_contextual(query_str, &candidates_vec, &rects_vec, parent_idx);

    // Copy results to output buffer
    let count = results.len().min(results_capacity);
    unsafe {
        for (i, (idx, score)) in results.iter().take(count).enumerate() {
            let result = results_out.add(i);
            (*result).candidate_index = *idx as u32;
            (*result).score = (score * 1000.0) as i32; // Convert to integer score
        }
    }

    count
}

/// Free memory allocated by Rust (if needed in future)
#[no_mangle]
pub extern "C" fn free_contextual_results(_results: *mut ContextualSearchResult) {
    // Currently not needed as Swift manages the memory
}
