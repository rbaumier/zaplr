use super::fuzzy_matcher::{Rect, MatchResult, calculate_hybrid_score, normalize};
use std::os::raw::c_char;
use fuzzy_matcher::skim::SkimMatcherV2;
use std::fs::OpenOptions;
use std::io::Write;

fn rust_log(msg: &str) {
    if let Ok(mut file) = OpenOptions::new()
        .create(true)
        .append(true)
        .open("/tmp/zaplr-rust-debug.log")
    {
        let _ = writeln!(file, "{}", msg);
    }
}

/// Manages contextual search state for parent-child relationships
pub struct SearchContext {
    segments: Vec<SearchSegment>,
}

/// Represents a single search segment (parent, child, etc.)
pub struct SearchSegment {
    pub query: String,
    pub focused_index: Option<usize>,
}

impl SearchContext {
    pub fn new() -> Self {
        SearchContext {
            segments: Vec::new(),
        }
    }

    pub fn parse_query<'a>(&self, query: &'a str) -> Vec<&'a str> {
        query.split(' ').collect()
    }

    /// Calculate euclidean distance between two rectangles (center to center)
    pub fn euclidean_distance(rect1: &Rect, rect2: &Rect) -> f64 {
        let center1_x = rect1.x + rect1.width / 2.0;
        let center1_y = rect1.y + rect1.height / 2.0;
        let center2_x = rect2.x + rect2.width / 2.0;
        let center2_y = rect2.y + rect2.height / 2.0;

        let dx = center2_x - center1_x;
        let dy = center2_y - center1_y;
        (dx * dx + dy * dy).sqrt()
    }

    /// Calculate proximity score between child and parent
    /// Returns value between 0 and 1 (1 = very close, 0 = far)
    pub fn calculate_proximity_score(
        child_rect: &Rect,
        parent_rect: &Rect,
        tree_distance: usize,
    ) -> f64 {
        // Pixel distance component (normalized)
        let pixel_dist = Self::euclidean_distance(child_rect, parent_rect);
        let pixel_score = 1.0 / (1.0 + pixel_dist / 100.0);

        // Tree distance component
        let tree_score = 1.0 / (1.0 + tree_distance as f64);

        // Check if they share visual container (simplified: overlapping or very close)
        let container_score = if pixel_dist < 200.0 { 0.2 } else { 0.0 };

        // Weighted combination
        0.5 * pixel_score + 0.3 * tree_score + 0.2 * container_score
    }

    /// Perform contextual search with parent-child relationships
    pub fn search_contextual(
        &self,
        query: &str,
        candidates: &[&str],
        rects: &[Rect],
        parent_focused_index: usize,
    ) -> Vec<(usize, f64)> {
        rust_log(&format!("🔍 Rust received query: '{}' (length={})", query, query.len()));
        let segments = self.parse_query(query);
        rust_log(&format!("   Parsed into {} segments: {:?}", segments.len(), segments));

        if segments.len() == 1 {
            // Normal search - use fuzzy matcher directly
            return self.fuzzy_match_simple(segments[0], candidates);
        }

        // Contextual search
        let parent_query = segments[0];
        let child_query = segments[1];

        rust_log(&format!("🔍 Contextual search: parent='{}', child='{}'", parent_query, child_query));

        // First find parent matches
        let parent_matches = self.fuzzy_match_simple(parent_query, candidates);
        rust_log(&format!("   Found {} parent matches for '{}'", parent_matches.len(), parent_query));
        for (idx, score) in parent_matches.iter().take(5) {
            rust_log(&format!("     - [{}] '{}' (score={})", idx, candidates[*idx], score));
        }

        if parent_matches.is_empty() {
            rust_log("   ❌ No parent matches found, returning empty");
            return Vec::new();
        }

        // CRITICAL FIX 3: Use focused element to disambiguate when multiple parents match
        // Find the parent match closest to the focused element
        let focused_parent_idx = if parent_matches.len() > 1 {
            // Multiple parents match - find the one closest to focusedIndex
            parent_matches
                .iter()
                .min_by_key(|(idx, _)| {
                    (*idx as i64 - parent_focused_index as i64).abs()
                })
                .map(|(idx, _)| *idx)
                .unwrap_or(parent_matches[0].0)
        } else {
            // Only one parent - use it
            parent_matches[0].0
        };

        // Filter parent_matches to only include the focused parent
        let parent_matches = vec![(focused_parent_idx, 1.0)];
        rust_log(&format!("   Selected parent: [{}] '{}' at ({}, {})",
            focused_parent_idx,
            candidates[focused_parent_idx],
            rects[focused_parent_idx].x,
            rects[focused_parent_idx].y));

        // Find child matches with proximity scoring
        let child_matches = self.fuzzy_match_simple(child_query, candidates);
        rust_log(&format!("   Found {} child matches for '{}'", child_matches.len(), child_query));
        for (idx, score) in child_matches.iter().take(5) {
            rust_log(&format!("     - [{}] '{}' (score={})", idx, candidates[*idx], score));
        }

        // NEW ALGORITHM: For each child, find the BEST parent (closest one)
        // CRITICAL: Child must come AFTER parent in DOM order (child_idx > parent_idx)
        rust_log(&format!("   Checking proximity for {} child candidates...", child_matches.len()));
        let mut results: Vec<(usize, f64)> = child_matches
            .into_iter()
            .filter_map(|(child_idx, text_score)| {
                let child_rect = &rects[child_idx];

                // Find best parent for this child
                let mut best_parent_score = 0.0;
                let mut best_parent_idx = None;
                let mut best_parent_dist = f64::MAX;

                for &(parent_idx, _) in &parent_matches {
                    // REMOVED: Child must be AFTER parent constraint
                    // On HN, upvote comes BEFORE title in DOM, so we need to search both directions
                    // and just find the closest element spatially

                    let parent_rect = &rects[parent_idx];

                    // Spatial proximity: allow elements in both directions (before/after)
                    // but constrain by Y-distance to avoid matching unrelated elements
                    // Allow ±100px vertical distance to handle elements above or below
                    let y_distance = (child_rect.y - parent_rect.y).abs();
                    if y_distance > 100.0 {
                        rust_log(&format!("     [{}] '{}' at ({}, {}) REJECTED: y_distance={:.1}px > 100px from parent",
                            child_idx, candidates[child_idx], child_rect.x, child_rect.y, y_distance));
                        continue;
                    }

                    let pixel_dist = Self::euclidean_distance(child_rect, parent_rect);
                    let proximity_score = Self::calculate_proximity_score(
                        child_rect,
                        parent_rect,
                        1, // Simplified: assume tree distance of 1
                    );

                    rust_log(&format!("     [{}] '{}' at ({}, {}) ACCEPTED: y_distance={:.1}px, pixel_dist={:.1}px, proximity_score={:.3}",
                        child_idx, candidates[child_idx], child_rect.x, child_rect.y, y_distance, pixel_dist, proximity_score));

                    // Track best parent for this child (closest in pixel distance)
                    if proximity_score > best_parent_score {
                        best_parent_score = proximity_score;
                        best_parent_idx = Some(parent_idx);
                        best_parent_dist = pixel_dist;
                    }
                }

                // If no valid parent found, skip this child
                let _parent_idx = best_parent_idx?;

                // Combine text score and proximity to best parent
                let combined_score = 0.4 * text_score + 0.6 * best_parent_score;

                rust_log(&format!("   ✅ Final result: [{}] '{}' combined_score={:.3} (text={:.3}, proximity={:.3})",
                    child_idx, candidates[child_idx], combined_score, text_score, best_parent_score));

                Some((child_idx, combined_score))
            })
            .collect();

        rust_log(&format!("   Total results after proximity filtering: {}", results.len()));

        // Sort by combined score (descending)
        results.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap());

        results
    }

    /// Fuzzy matching wrapper using the same hybrid scoring as normal search
    /// This ensures "zlx" matches "zlex", "fgpa" matches "FPGA", etc.
    fn fuzzy_match_simple(&self, query: &str, candidates: &[&str]) -> Vec<(usize, f64)> {
        let matcher = SkimMatcherV2::default();
        let norm_query = normalize(query);

        candidates
            .iter()
            .enumerate()
            .filter_map(|(idx, candidate)| {
                let norm_candidate = normalize(candidate);
                let score = calculate_hybrid_score(&matcher, &norm_query, &norm_candidate);

                // Only include matches with positive score
                if score > 0 {
                    // Normalize score to 0-1 range for proximity calculations
                    let normalized = (score as f64 / 1000.0).min(1.0).max(0.0);
                    Some((idx, normalized))
                } else {
                    None
                }
            })
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_query_segments() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("zombies comments");
        assert_eq!(segments.len(), 2);
        assert_eq!(segments[0], "zombies");
        assert_eq!(segments[1], "comments");
    }

    #[test]
    fn test_single_segment_returns_normal_search() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("zombies");
        assert_eq!(segments.len(), 1);
        assert_eq!(segments[0], "zombies");
    }

    #[test]
    fn test_euclidean_distance() {
        let rect1 = Rect { x: 0.0, y: 0.0, width: 10.0, height: 10.0 };
        let rect2 = Rect { x: 30.0, y: 40.0, width: 10.0, height: 10.0 };
        let distance = SearchContext::euclidean_distance(&rect1, &rect2);
        assert!((distance - 50.0).abs() < 0.01); // sqrt(30^2 + 40^2) = 50
    }

    #[test]
    fn test_proximity_score() {
        let rect1 = Rect { x: 0.0, y: 0.0, width: 10.0, height: 10.0 };
        let rect2 = Rect { x: 10.0, y: 0.0, width: 10.0, height: 10.0 };
        let score = SearchContext::calculate_proximity_score(&rect1, &rect2, 1);
        assert!(score > 0.5); // Should be high score for adjacent elements
    }

    #[test]
    fn test_contextual_search() {
        let ctx = SearchContext::new();

        // Mock candidates
        let candidates = vec!["zombies article", "comments", "other comments"];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 100.0, height: 20.0 },    // zombies
            Rect { x: 10.0, y: 30.0, width: 80.0, height: 20.0 },   // comments (within 50px Y-range)
            Rect { x: 500.0, y: 500.0, width: 80.0, height: 20.0 }, // other comments (beyond 50px Y-range, filtered out)
        ];

        let results = ctx.search_contextual("zombies comments", &candidates, &rects, 0);

        // Should return only comments within Y-range (50px)
        assert_eq!(results.len(), 1); // Only idx=1 is within 50px range
        assert_eq!(results[0].0, 1); // Index 1 (closer comments) should be first
    }

    #[test]
    fn test_contextual_search_dom_order() {
        // REAL BUG from HackerNews: idx=486 "2 comments" selected for idx=490 "Helm 4.0"
        // Child index MUST be > parent index (DOM order: parent comes first)
        let ctx = SearchContext::new();

        let candidates = vec![
            "Other Article",         // idx 0
            "50 comments",          // idx 1 - Comments for idx 0 (WRONG if matched to idx 2)
            "Helm 4.0",             // idx 2 - Target parent
            "2 comments",           // idx 3 - CORRECT comments for idx 2
        ];

        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 200.0, height: 30.0 },    // Other Article
            Rect { x: 10.0, y: 35.0, width: 100.0, height: 20.0 },  // its comments (close to idx 2!)
            Rect { x: 0.0, y: 50.0, width: 200.0, height: 30.0 },   // Helm 4.0
            Rect { x: 10.0, y: 85.0, width: 100.0, height: 20.0 },  // its comments
        ];

        let results = ctx.search_contextual("Helm comment", &candidates, &rects, 0);

        // MUST return idx 3 (comes AFTER parent idx 2 in DOM)
        // MUST NOT return idx 1 (comes BEFORE parent idx 2)
        assert_eq!(results.len(), 1, "Only one comment should match (idx 3)");
        assert_eq!(results[0].0, 3, "Must select 'comments' at idx 3 (AFTER parent in DOM)");
    }

    #[test]
    fn test_contextual_search_y_range() {
        // REAL BUG from HackerNews: idx=526 "573 comments" (67px away) selected over idx=506 "94 comments" (23px away)
        // because Euclidean distance favored smaller horizontal gap over vertical proximity
        // Y-range constraint: only children within 50px below parent
        let ctx = SearchContext::new();

        let candidates = vec![
            "Helm 4.0",             // idx 0 - Parent at y=0
            "94 comments",          // idx 1 - Correct child at y=23 (WITHIN 50px range)
            "573 comments",         // idx 2 - Wrong child at y=67 (BEYOND 50px range)
        ];

        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 100.0, height: 21.0 },        // Helm 4.0
            Rect { x: 280.0, y: 23.0, width: 80.0, height: 14.0 },      // 94 comments (far horizontally, close vertically)
            Rect { x: 270.0, y: 67.0, width: 87.0, height: 14.0 },      // 573 comments (closer horizontally, far vertically)
        ];

        let results = ctx.search_contextual("Helm comment", &candidates, &rects, 0);

        // MUST return idx 1 (within 50px Y-range)
        // MUST NOT return idx 2 (beyond 50px Y-range)
        assert_eq!(results.len(), 1, "Only one comment within Y-range should match");
        assert_eq!(results[0].0, 1, "Must select idx 1 (within 50px Y-range), not idx 2 (beyond range)");
    }
}
