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
        // Flattened API due to swift-bridge 0.1 Vec<CustomStruct> limitation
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

        // Flattened API due to swift-bridge 0.1 Vec<CustomStruct> limitation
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
    #[cfg(feature = "debug-logging")]
    {
        eprintln!("🦀 Rust: search_with_context_bridge called");
        eprintln!("🦀 Query: '{}' (length={})", query, query.len());
        eprintln!("🦀 Candidates: {} items", candidates.len());
        eprintln!("🦀 Aliases: {} items", aliases.len());
        eprintln!("🦀 Rects: {} items", rects_x.len());
        eprintln!("🦀 Focused index: {}", focused_index);

        for (i, (c, a)) in candidates.iter().zip(aliases.iter()).enumerate().take(10) {
            if !a.is_empty() {
                eprintln!("🦀   [{}] '{}' aliases='{}'", i, c, a);
            }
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

    #[cfg(feature = "debug-logging")]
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

    // Reconstruct rects from flat arrays
    let rects: Vec<SpatialRect> = match reconstruct_rects(&rects_x, &rects_y, &rects_width, &rects_height) {
        Some(r) => r,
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

#[cfg(test)]
mod tests {
    use super::*;
    use crate::state::StateDiff;

    // ========================================================================
    // reconstruct_rects
    // ========================================================================

    #[test]
    fn reconstruct_rects_valid() {
        let x = vec![0.0, 100.0];
        let y = vec![10.0, 20.0];
        let w = vec![50.0, 60.0];
        let h = vec![30.0, 40.0];

        let rects = reconstruct_rects(&x, &y, &w, &h).unwrap();
        assert_eq!(rects.len(), 2);
        assert_eq!(rects[0].x, 0.0);
        assert_eq!(rects[0].y, 10.0);
        assert_eq!(rects[0].width, 50.0);
        assert_eq!(rects[0].height, 30.0);
        assert_eq!(rects[1].x, 100.0);
        assert_eq!(rects[1].width, 60.0);
    }

    #[test]
    fn reconstruct_rects_empty() {
        let rects = reconstruct_rects(&[], &[], &[], &[]).unwrap();
        assert!(rects.is_empty());
    }

    #[test]
    fn reconstruct_rects_mismatched_y() {
        assert!(reconstruct_rects(&[1.0], &[], &[1.0], &[1.0]).is_none());
    }

    #[test]
    fn reconstruct_rects_mismatched_w() {
        assert!(reconstruct_rects(&[1.0], &[1.0], &[], &[1.0]).is_none());
    }

    #[test]
    fn reconstruct_rects_mismatched_h() {
        assert!(reconstruct_rects(&[1.0], &[1.0], &[1.0], &[]).is_none());
    }

    // ========================================================================
    // reconstruct_elements
    // ========================================================================

    #[test]
    fn reconstruct_elements_valid() {
        let x = vec![0.0];
        let y = vec![10.0];
        let w = vec![50.0];
        let h = vec![30.0];
        let titles = vec!["File".to_string()];
        let labels = vec!["File ⌘1".to_string()];

        let elems = reconstruct_elements(&x, &y, &w, &h, &titles, &labels).unwrap();
        assert_eq!(elems.len(), 1);
        assert_eq!(elems[0].x, 0.0);
        assert_eq!(elems[0].title, "File");
        assert_eq!(elems[0].label, "File ⌘1");
    }

    #[test]
    fn reconstruct_elements_empty() {
        let elems = reconstruct_elements(&[], &[], &[], &[], &[], &[]).unwrap();
        assert!(elems.is_empty());
    }

    #[test]
    fn reconstruct_elements_mismatched_titles() {
        let x = vec![0.0];
        let y = vec![0.0];
        let w = vec![0.0];
        let h = vec![0.0];
        let titles: Vec<String> = vec![];
        let labels = vec!["L".to_string()];
        assert!(reconstruct_elements(&x, &y, &w, &h, &titles, &labels).is_none());
    }

    #[test]
    fn reconstruct_elements_mismatched_labels() {
        let x = vec![0.0];
        let y = vec![0.0];
        let w = vec![0.0];
        let h = vec![0.0];
        let titles = vec!["T".to_string()];
        let labels: Vec<String> = vec![];
        assert!(reconstruct_elements(&x, &y, &w, &h, &titles, &labels).is_none());
    }

    #[test]
    fn reconstruct_elements_mismatched_coords() {
        let x = vec![0.0, 1.0];
        let y = vec![0.0];
        let w = vec![0.0];
        let h = vec![0.0];
        let titles = vec!["T".to_string()];
        let labels = vec!["L".to_string()];
        assert!(reconstruct_elements(&x, &y, &w, &h, &titles, &labels).is_none());
    }

    // ========================================================================
    // spatial_navigation_bridge
    // ========================================================================

    #[test]
    fn spatial_nav_direction_up() {
        // Two rects stacked vertically, start at bottom (index 1), go up
        let x = vec![0.0, 0.0];
        let y = vec![0.0, 100.0];
        let w = vec![50.0, 50.0];
        let h = vec![50.0, 50.0];

        let result = spatial_navigation_bridge(x, y, w, h, 1, 0); // direction 0 = Up
        assert_eq!(result, 0);
    }

    #[test]
    fn spatial_nav_direction_down() {
        let x = vec![0.0, 0.0];
        let y = vec![0.0, 100.0];
        let w = vec![50.0, 50.0];
        let h = vec![50.0, 50.0];

        let result = spatial_navigation_bridge(x, y, w, h, 0, 1); // direction 1 = Down
        assert_eq!(result, 1);
    }

    #[test]
    fn spatial_nav_direction_left() {
        let x = vec![0.0, 100.0];
        let y = vec![0.0, 0.0];
        let w = vec![50.0, 50.0];
        let h = vec![50.0, 50.0];

        let result = spatial_navigation_bridge(x, y, w, h, 1, 2); // direction 2 = Left
        assert_eq!(result, 0);
    }

    #[test]
    fn spatial_nav_direction_right() {
        let x = vec![0.0, 100.0];
        let y = vec![0.0, 0.0];
        let w = vec![50.0, 50.0];
        let h = vec![50.0, 50.0];

        let result = spatial_navigation_bridge(x, y, w, h, 0, 3); // direction 3 = Right
        assert_eq!(result, 1);
    }

    #[test]
    fn spatial_nav_invalid_direction() {
        let x = vec![0.0];
        let y = vec![0.0];
        let w = vec![50.0];
        let h = vec![50.0];

        assert_eq!(spatial_navigation_bridge(x, y, w, h, 0, 4), -1);
    }

    #[test]
    fn spatial_nav_empty_rects() {
        assert_eq!(spatial_navigation_bridge(vec![], vec![], vec![], vec![], -1, 0), -1);
    }

    #[test]
    fn spatial_nav_mismatched_arrays() {
        let x = vec![0.0, 1.0];
        let y = vec![0.0];
        let w = vec![50.0];
        let h = vec![50.0];

        assert_eq!(spatial_navigation_bridge(x, y, w, h, 0, 0), -1);
    }

    #[test]
    fn spatial_nav_no_current_index() {
        // current_index = -1 means None
        let x = vec![0.0, 100.0];
        let y = vec![0.0, 0.0];
        let w = vec![50.0, 50.0];
        let h = vec![50.0, 50.0];

        let result = spatial_navigation_bridge(x, y, w, h, -1, 3); // Right, no current
        // With no current index, spatial nav picks the first element in that direction
        assert!(result >= 0);
    }

    // ========================================================================
    // convert_diff_to_bridge
    // ========================================================================

    #[test]
    fn convert_diff_full_render() {
        let bridge = convert_diff_to_bridge(StateDiff::FullRender);
        assert_eq!(bridge.tag, 0);
        assert_eq!(bridge.old_index, 0);
        assert_eq!(bridge.new_index, 0);
    }

    #[test]
    fn convert_diff_update_selection() {
        let bridge = convert_diff_to_bridge(StateDiff::UpdateSelection {
            old_index: 2,
            new_index: 5,
        });
        assert_eq!(bridge.tag, 1);
        assert_eq!(bridge.old_index, 2);
        assert_eq!(bridge.new_index, 5);
    }

    #[test]
    fn convert_diff_hide() {
        let bridge = convert_diff_to_bridge(StateDiff::Hide);
        assert_eq!(bridge.tag, 2);
        assert_eq!(bridge.old_index, 0);
        assert_eq!(bridge.new_index, 0);
    }

    // ========================================================================
    // ZaplrState wrapper
    // ========================================================================

    #[test]
    fn zaplr_state_new_defaults() {
        let state = ZaplrState::new();
        assert_eq!(state.selected_index(), 0);
        assert_eq!(state.shortcut_start_index(), 0);
        assert!(!state.is_showing());
    }

    #[test]
    fn zaplr_state_dispatch_show() {
        let mut state = ZaplrState::new();

        let diff = state.dispatch_show_bridge(
            vec![0.0, 100.0],
            vec![0.0, 0.0],
            vec![50.0, 50.0],
            vec![30.0, 30.0],
            vec!["File".to_string(), "Edit".to_string()],
            vec!["File ⌘1".to_string(), "Edit ⌘2".to_string()],
            1,
            0,
        );

        assert_eq!(diff.tag, 0); // FullRender
        assert!(state.is_showing());
        assert_eq!(state.selected_index(), 1);
        assert_eq!(state.shortcut_start_index(), 0);
    }

    #[test]
    fn zaplr_state_dispatch_show_mismatched_arrays() {
        let mut state = ZaplrState::new();

        let diff = state.dispatch_show_bridge(
            vec![0.0, 100.0], // 2 elements
            vec![0.0],        // 1 element — mismatch
            vec![50.0],
            vec![30.0],
            vec!["A".to_string()],
            vec!["A".to_string()],
            0,
            0,
        );

        // Should return Hide (tag=2) on error
        assert_eq!(diff.tag, 2);
        assert!(!state.is_showing());
    }

    #[test]
    fn zaplr_state_dispatch_select_index() {
        let mut state = ZaplrState::new();

        // First show
        state.dispatch_show_bridge(
            vec![0.0, 100.0],
            vec![0.0, 0.0],
            vec![50.0, 50.0],
            vec![30.0, 30.0],
            vec!["A".to_string(), "B".to_string()],
            vec!["A".to_string(), "B".to_string()],
            0,
            0,
        );

        let diff = state.dispatch_select_index_bridge(1);
        assert_eq!(diff.tag, 1); // UpdateSelection
        assert_eq!(diff.old_index, 0);
        assert_eq!(diff.new_index, 1);
        assert_eq!(state.selected_index(), 1);
    }

    #[test]
    fn zaplr_state_dispatch_hide() {
        let mut state = ZaplrState::new();

        // Show first
        state.dispatch_show_bridge(
            vec![0.0],
            vec![0.0],
            vec![50.0],
            vec![30.0],
            vec!["A".to_string()],
            vec!["A".to_string()],
            0,
            0,
        );
        assert!(state.is_showing());

        let diff = state.dispatch_hide_bridge();
        assert_eq!(diff.tag, 2); // Hide
        assert!(!state.is_showing());
    }
}
