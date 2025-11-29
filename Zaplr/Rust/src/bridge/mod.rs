use crate::extractor::search_context::SearchContext;
use crate::extractor::fuzzy_matcher::Rect;
use crate::state::State as InternalState;
use crate::state::Element;

// ============================================================================
// Helper Functions for Array Reconstruction
// ============================================================================

/// Reconstruct Vec<Rect> from flattened coordinate arrays.
/// Returns None if arrays have mismatched lengths.
fn reconstruct_rects(x: &[f64], y: &[f64], w: &[f64], h: &[f64]) -> Option<Vec<Rect>> {
    let len = x.len();
    if y.len() != len || w.len() != len || h.len() != len {
        return None;
    }
    Some((0..len).map(|i| Rect { x: x[i], y: y[i], width: w[i], height: h[i] }).collect())
}

/// Reconstruct Vec<Element> from flattened arrays.
/// Returns None if arrays have mismatched lengths.
fn reconstruct_elements(
    x: &[f64], y: &[f64], w: &[f64], h: &[f64],
    titles: &[String], labels: &[String]
) -> Option<Vec<Element>> {
    let len = x.len();
    if y.len() != len || w.len() != len || h.len() != len || titles.len() != len || labels.len() != len {
        return None;
    }
    Some((0..len).map(|i| Element {
        x: x[i], y: y[i], width: w[i], height: h[i],
        title: titles[i].clone(), label: labels[i].clone()
    }).collect())
}

#[swift_bridge::bridge]
mod ffi {
    // ============================================================================
    // Contextual Search Types
    // ============================================================================

    // Declare custom structs in bridge so they can be used with Vec<T>
    #[swift_bridge(swift_repr = "struct")]
    pub struct ContextRect {
        pub x: f64,
        pub y: f64,
        pub width: f64,
        pub height: f64,
    }

    #[swift_bridge(swift_repr = "struct")]
    pub struct ContextMatchResult {
        pub candidate_index: u32,
        pub score: i32,
    }

    extern "Rust" {
        // Original function - requires Vectorizable conformance (not available in swift-bridge 0.1)
        // fn search_with_context_bridge(
        //     query: String,
        //     candidates: Vec<String>,
        //     rects: Vec<ContextRect>,
        //     focused_index: usize,
        // ) -> Vec<ContextMatchResult>;

        // WORKAROUND: Flatten both inputs and outputs to primitive types
        // swift-bridge 0.1 doesn't support Vec<CustomStruct> because it requires
        // Vectorizable conformance which is only available in newer versions.
        // TODO: When upgrading to swift-bridge 0.2+, restore the original function
        // signature above and remove this flattened version.
        fn search_with_context_bridge(
            query: String,
            candidates: Vec<String>,
            aliases: Vec<String>,  // Aliases for each candidate, separated by "|" (empty string = no aliases)
            rects_x: Vec<f64>,
            rects_y: Vec<f64>,
            rects_width: Vec<f64>,
            rects_height: Vec<f64>,
            focused_index: usize,
        ) -> Vec<u32>;  // Return just the indices instead of ContextMatchResult structs

        // Spatial navigation - AABB + Angle algorithm
        // direction: 0=Up, 1=Down, 2=Left, 3=Right
        fn spatial_navigation_bridge(
            rects_x: Vec<f64>,
            rects_y: Vec<f64>,
            rects_width: Vec<f64>,
            rects_height: Vec<f64>,
            current_index: i32,  // -1 if none selected
            direction: u8,
        ) -> i32;  // Returns index or -1 if none found
    }

    // ============================================================================
    // State Machine Types
    // ============================================================================

    #[swift_bridge(swift_repr = "struct")]
    pub struct StateDiffBridge {
        pub tag: u8,
        pub old_index: usize,
        pub new_index: usize,
    }

    extern "Rust" {
        // Opaque ZaplrState type - Swift cannot see inside it
        // Renamed to avoid conflict with SwiftUI's @State property wrapper
        type ZaplrState;

        // State constructor
        #[swift_bridge(init)]
        fn new() -> ZaplrState;

        // State methods
        fn selected_index(&self) -> usize;
        fn shortcut_start_index(&self) -> usize;
        fn is_showing(&self) -> bool;

        // State dispatch methods - using flattened Element arrays
        // WORKAROUND: Flatten Vec<Element> to parallel arrays (swift-bridge 0.1 limitation)
        fn dispatch_show_bridge(
            &mut self,
            x: Vec<f64>,
            y: Vec<f64>,
            width: Vec<f64>,
            height: Vec<f64>,
            titles: Vec<String>,
            labels: Vec<String>,
            selected_index: usize,
            shortcut_start_index: usize,
        ) -> StateDiffBridge;

        fn dispatch_select_index_bridge(&mut self, index: usize) -> StateDiffBridge;

        fn dispatch_hide_bridge(&mut self) -> StateDiffBridge;
    }
}

// ============================================================================
// ZaplrState Wrapper
// ============================================================================

/// Wrapper around State to avoid name collision with SwiftUI's @State
pub struct ZaplrState {
    state: InternalState,
}

impl ZaplrState {
    pub fn new() -> Self {
        ZaplrState {
            state: InternalState::new(),
        }
    }

    pub fn selected_index(&self) -> usize {
        self.state.selected_index()
    }

    pub fn shortcut_start_index(&self) -> usize {
        self.state.shortcut_start_index()
    }

    pub fn is_showing(&self) -> bool {
        self.state.is_showing()
    }
}

pub fn search_with_context_bridge(
    query: String,
    candidates: Vec<String>,
    aliases: Vec<String>,  // Aliases for each candidate, separated by "|" (empty string = no aliases)
    rects_x: Vec<f64>,
    rects_y: Vec<f64>,
    rects_width: Vec<f64>,
    rects_height: Vec<f64>,
    focused_index: usize,
) -> Vec<u32> {
    eprintln!("🦀 Rust: search_with_context_bridge called");
    eprintln!("🦀 Query: '{}' (length={})", query, query.len());
    eprintln!("🦀 Candidates: {} items", candidates.len());
    eprintln!("🦀 Aliases: {} items", aliases.len());
    eprintln!("🦀 Rects: {} items", rects_x.len());
    eprintln!("🦀 Focused index: {}", focused_index);

    // Debug: print first 10 candidates with their aliases
    for (i, (c, a)) in candidates.iter().zip(aliases.iter()).enumerate().take(10) {
        if !a.is_empty() {
            eprintln!("🦀   [{}] '{}' aliases='{}'", i, c, a);
        }
    }

    // Reconstruct rects from flat arrays
    let rust_rects = match reconstruct_rects(&rects_x, &rects_y, &rects_width, &rects_height) {
        Some(r) => r,
        None => {
            eprintln!("🦀 ERROR: Rect arrays have mismatched lengths");
            return Vec::new();
        }
    };

    // Convert Vec<String> to Vec<&str>
    let candidates_refs: Vec<&str> = candidates.iter().map(|s| s.as_str()).collect();

    // Parse aliases: each string contains aliases separated by "|"
    let aliases_parsed: Vec<Vec<&str>> = aliases.iter()
        .map(|s| {
            if s.is_empty() {
                Vec::new()
            } else {
                s.split('|').collect()
            }
        })
        .collect();

    // Perform contextual search with aliases
    let ctx = SearchContext::new();
    let results = ctx.search_contextual_with_aliases(&query, &candidates_refs, &aliases_parsed, &rust_rects, focused_index);

    eprintln!("🦀 Rust: Found {} results", results.len());

    // Return just the candidate indices (scores are not used on Swift side anyway)
    results
        .iter()
        .map(|(idx, _score)| *idx as u32)
        .collect()
}

// ============================================================================
// State Machine Bridge Implementations
// ============================================================================

impl ZaplrState {
    /// Dispatch Show action using flattened arrays
    pub fn dispatch_show_bridge(
        &mut self,
        x: Vec<f64>,
        y: Vec<f64>,
        width: Vec<f64>,
        height: Vec<f64>,
        titles: Vec<String>,
        labels: Vec<String>,
        selected_index: usize,
        shortcut_start_index: usize,
    ) -> ffi::StateDiffBridge {
        use crate::state::Action;

        // Reconstruct elements from flat arrays
        let elements = match reconstruct_elements(&x, &y, &width, &height, &titles, &labels) {
            Some(e) => e,
            None => {
                eprintln!("🦀 ERROR: Element arrays have mismatched lengths");
                return ffi::StateDiffBridge { tag: 2, old_index: 0, new_index: 0 };
            }
        };

        // Dispatch action
        let diff = self.state.dispatch(Action::Show {
            elements,
            selected_index,
            shortcut_start_index,
        });

        // Convert to bridge type
        convert_diff_to_bridge(diff)
    }

    /// Dispatch SelectIndex action
    pub fn dispatch_select_index_bridge(&mut self, index: usize) -> ffi::StateDiffBridge {
        use crate::state::Action;
        let diff = self.state.dispatch(Action::SelectIndex(index));
        convert_diff_to_bridge(diff)
    }

    /// Dispatch Hide action
    pub fn dispatch_hide_bridge(&mut self) -> ffi::StateDiffBridge {
        use crate::state::Action;
        let diff = self.state.dispatch(Action::Hide);
        convert_diff_to_bridge(diff)
    }
}

/// Convert StateDiff to bridge type
fn convert_diff_to_bridge(diff: crate::state::StateDiff) -> ffi::StateDiffBridge {
    use crate::state::StateDiff;
    match diff {
        StateDiff::FullRender => ffi::StateDiffBridge {
            tag: 0,
            old_index: 0,
            new_index: 0,
        },
        StateDiff::UpdateSelection { old_index, new_index } => ffi::StateDiffBridge {
            tag: 1,
            old_index,
            new_index,
        },
        StateDiff::Hide => ffi::StateDiffBridge {
            tag: 2,
            old_index: 0,
            new_index: 0,
        },
    }
}

// ============================================================================
// Spatial Navigation Bridge
// ============================================================================

pub fn spatial_navigation_bridge(
    rects_x: Vec<f64>,
    rects_y: Vec<f64>,
    rects_width: Vec<f64>,
    rects_height: Vec<f64>,
    current_index: i32,
    direction: u8,
) -> i32 {
    use crate::spatial_navigation::{Direction, find_next_element};
    use crate::common::Rect as SpatialRect;

    // Reconstruct rects from flat arrays using helper, then convert to spatial Rect
    let rects: Vec<SpatialRect> = match reconstruct_rects(&rects_x, &rects_y, &rects_width, &rects_height) {
        Some(r) => r.into_iter().map(|rect| SpatialRect::new(rect.x, rect.y, rect.width, rect.height)).collect(),
        None => {
            eprintln!("🦀 ERROR: Spatial navigation rect arrays have mismatched lengths");
            return -1;
        }
    };

    // Convert direction from u8 to enum
    let dir = match direction {
        0 => Direction::Up,
        1 => Direction::Down,
        2 => Direction::Left,
        3 => Direction::Right,
        _ => {
            eprintln!("🦀 ERROR: Invalid direction: {}", direction);
            return -1;
        }
    };

    // Convert current_index from i32 to Option<usize>
    let current_idx = if current_index >= 0 {
        Some(current_index as usize)
    } else {
        None
    };

    // Call spatial navigation
    match find_next_element(&rects, current_idx, dir) {
        Some(idx) => idx as i32,
        None => -1,
    }
}
