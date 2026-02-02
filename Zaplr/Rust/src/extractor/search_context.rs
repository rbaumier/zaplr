use super::fuzzy_matcher::{Rect, calculate_hybrid_score, normalize};
use fuzzy_matcher::skim::SkimMatcherV2;
use crate::common::{aabb_distance, rust_log};

/// Manages contextual search state for parent-child relationships
pub struct SearchContext {}

/// Represents a single search segment (parent, child, etc.)
pub struct SearchSegment {
    pub query: String,
    pub focused_index: Option<usize>,
}

impl SearchContext {
    pub fn new() -> Self {
        SearchContext {}
    }

    pub fn parse_query<'a>(&self, query: &'a str) -> Vec<&'a str> {
        query.split(' ').collect()
    }

    /// Calculate minimum distance between two rectangles (edge to edge)
    /// Uses shared AABB (Axis-Aligned Bounding Box) algorithm
    pub fn euclidean_distance(rect1: &Rect, rect2: &Rect) -> f64 {
        aabb_distance(rect1, rect2)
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

        // Weighted combination - heavily favor DOM tree proximity
        0.4 * pixel_score + 0.5 * tree_score + 0.1 * container_score
    }

    /// Perform contextual search with parent-child relationships
    pub fn search_contextual(
        &self,
        query: &str,
        candidates: &[&str],
        rects: &[Rect],
        parent_focused_index: usize,
    ) -> Vec<(usize, f64)> {
        // Delegate to search_contextual_with_aliases with empty aliases
        let empty_aliases: Vec<Vec<&str>> = vec![Vec::new(); candidates.len()];
        self.search_contextual_with_aliases(query, candidates, &empty_aliases, rects, parent_focused_index)
    }

    /// Perform contextual search with parent-child relationships and search aliases
    pub fn search_contextual_with_aliases(
        &self,
        query: &str,
        candidates: &[&str],
        aliases: &[Vec<&str>],
        rects: &[Rect],
        parent_focused_index: usize,
    ) -> Vec<(usize, f64)> {
        let segments = self.parse_query(query);

        if segments.len() == 1 {
            // Normal search - use fuzzy matcher with aliases
            return self.fuzzy_match_with_aliases(segments[0], candidates, aliases);
        }

        // Contextual search
        let _parent_query = segments[0]; // Not used - parent is already selected by user
        let child_query = segments[1];

        rust_log(&format!("🔍 Contextual search: child='{}'", child_query));

        // Use the parent_focused_index directly as the parent
        // The user has already selected this element before typing the space
        let focused_parent_idx = parent_focused_index;

        if focused_parent_idx >= candidates.len() {
            rust_log(&format!("   ❌ Invalid parent_focused_index={} (candidates.len()={})", focused_parent_idx, candidates.len()));
            return Vec::new();
        }

        // Filter parent_matches to only include the focused parent
        let parent_matches = vec![(focused_parent_idx, 1.0)];
        rust_log(&format!("   Selected parent: [{}] '{}' at ({}, {})",
            focused_parent_idx,
            candidates[focused_parent_idx],
            rects[focused_parent_idx].x,
            rects[focused_parent_idx].y));

        // Find child matches with proximity scoring (use aliases for child search too)
        let child_matches = self.fuzzy_match_with_aliases(child_query, candidates, aliases);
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
                let mut _best_parent_dist = f64::MAX;

                for &(parent_idx, _) in &parent_matches {
                    // REMOVED: Child must be AFTER parent constraint
                    // On HN, upvote comes BEFORE title in DOM, so we need to search both directions
                    // and just find the closest element spatially

                    let parent_rect = &rects[parent_idx];

                    // Spatial proximity: allow elements in both directions (before/after)
                    // but constrain by Y-distance to avoid matching unrelated elements
                    // Allow ±60px vertical distance to handle elements above or below
                    let y_distance = (child_rect.y - parent_rect.y).abs();
                    if y_distance > 60.0 {
                        rust_log(&format!("     [{}] '{}' at ({}, {}) REJECTED: y_distance={:.1}px > 60px from parent",
                            child_idx, candidates[child_idx], child_rect.x, child_rect.y, y_distance));
                        continue;
                    }

                    let pixel_dist = Self::euclidean_distance(child_rect, parent_rect);

                    // Use index distance as proxy for DOM tree distance
                    // Strongly favor elements AFTER parent (on HN, comments come after article)
                    let tree_distance = if child_idx > parent_idx {
                        // Child after parent: normal distance
                        child_idx - parent_idx
                    } else {
                        // Child before parent: heavily penalize (10x penalty)
                        (parent_idx - child_idx) * 10
                    };

                    let proximity_score = Self::calculate_proximity_score(
                        child_rect,
                        parent_rect,
                        tree_distance,
                    );

                    rust_log(&format!("     [{}] '{}' at ({}, {}) ACCEPTED: y_distance={:.1}px, pixel_dist={:.1}px, proximity_score={:.3}",
                        child_idx, candidates[child_idx], child_rect.x, child_rect.y, y_distance, pixel_dist, proximity_score));

                    // Track best parent for this child (closest in pixel distance)
                    if proximity_score > best_parent_score {
                        best_parent_score = proximity_score;
                        best_parent_idx = Some(parent_idx);
                        _best_parent_dist = pixel_dist;
                    }
                }

                // If no valid parent found, skip this child
                let _parent_idx = best_parent_idx?;

                // Combine text score and proximity to best parent
                // Balance text match and proximity (0.4 text, 0.6 proximity)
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

    /// Fuzzy matching with aliases - checks title AND aliases, returns best score
    fn fuzzy_match_with_aliases(&self, query: &str, candidates: &[&str], aliases: &[Vec<&str>]) -> Vec<(usize, f64)> {
        let matcher = SkimMatcherV2::default();
        let norm_query = normalize(query);

        let mut results: Vec<(usize, i64, f64)> = candidates
            .iter()
            .enumerate()
            .filter_map(|(idx, candidate)| {
                // Score the main candidate
                let norm_candidate = normalize(candidate);
                let main_score = calculate_hybrid_score(&matcher, &norm_query, &norm_candidate);

                // Score each alias and find the best
                let alias_score = if idx < aliases.len() {
                    aliases[idx].iter()
                        .map(|alias| {
                            let norm_alias = normalize(alias);
                            calculate_hybrid_score(&matcher, &norm_query, &norm_alias)
                        })
                        .max()
                        .unwrap_or(0)
                } else {
                    0
                };

                // Use the best score between title and aliases
                let best_score = main_score.max(alias_score);

                if best_score > 0 {
                    let normalized = (best_score as f64 / 1000.0).min(1.0).max(0.0);
                    if normalized >= 0.1 {
                        Some((idx, best_score, normalized))
                    } else {
                        None
                    }
                } else {
                    None
                }
            })
            .collect::<Vec<_>>();

        // Sort by RAW score descending (not normalized!) to preserve ranking
        // Normalized scores are capped at 1.0, so sorting by them loses precision
        results.sort_by(|a, b| b.1.cmp(&a.1));

        // Return only index and normalized score
        results.into_iter().map(|(idx, _, norm)| (idx, norm)).collect()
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
        // Test edge-to-edge distance (AABB algorithm)
        // rect1: [0,10] x [0,10], rect2: [30,40] x [40,50]
        // dx = max(0, 30-10, 0-40) = 20
        // dy = max(0, 40-10, 0-50) = 30
        // distance = sqrt(20^2 + 30^2) = sqrt(1300) ≈ 36.06
        let rect1 = Rect { x: 0.0, y: 0.0, width: 10.0, height: 10.0 };
        let rect2 = Rect { x: 30.0, y: 40.0, width: 10.0, height: 10.0 };
        let distance = SearchContext::euclidean_distance(&rect1, &rect2);
        assert!((distance - 36.06).abs() < 0.1);
    }

    #[test]
    fn test_proximity_score() {
        // Adjacent rectangles should have distance = 0 (touching)
        let rect1 = Rect { x: 0.0, y: 0.0, width: 10.0, height: 10.0 };
        let rect2 = Rect { x: 10.0, y: 0.0, width: 10.0, height: 10.0 };
        let distance = SearchContext::euclidean_distance(&rect1, &rect2);
        assert_eq!(distance, 0.0); // Should be 0 for adjacent rectangles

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
        // REAL BUG from HackerNews: selecting wrong article's comments
        // With Y-range constraint of ±60px, only comments within range should match
        let ctx = SearchContext::new();

        let candidates = vec![
            "Other Article",         // idx 0
            "50 comments",          // idx 1 - Comments for idx 0 (too far from idx 2, > 60px)
            "Helm 4.0",             // idx 2 - Target parent
            "2 comments",           // idx 3 - CORRECT comments for idx 2 (within 60px)
        ];

        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 200.0, height: 30.0 },    // Other Article
            Rect { x: 10.0, y: 200.0, width: 100.0, height: 20.0 }, // its comments (far from idx 2, >60px)
            Rect { x: 0.0, y: 50.0, width: 200.0, height: 30.0 },   // Helm 4.0
            Rect { x: 10.0, y: 85.0, width: 100.0, height: 20.0 },  // its comments (within 60px)
        ];

        let results = ctx.search_contextual("Helm comment", &candidates, &rects, 2);

        // MUST return idx 3 (within ±60px of parent idx 2)
        // MUST NOT return idx 1 (beyond ±60px of parent idx 2)
        assert_eq!(results.len(), 1, "Only one comment should match (idx 3)");
        assert_eq!(results[0].0, 3, "Must select 'comments' at idx 3 (within Y-range of parent)");
    }

    #[test]
    fn test_contextual_search_y_range() {
        // REAL BUG from HackerNews: idx=526 "573 comments" (150px away) selected over idx=506 "94 comments" (23px away)
        // because Euclidean distance favored smaller horizontal gap over vertical proximity
        // Y-range constraint: only children within ±60px of parent
        let ctx = SearchContext::new();

        let candidates = vec![
            "Helm 4.0",             // idx 0 - Parent at y=0
            "94 comments",          // idx 1 - Correct child at y=23 (WITHIN 60px range)
            "573 comments",         // idx 2 - Wrong child at y=150 (BEYOND 60px range)
        ];

        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 100.0, height: 21.0 },        // Helm 4.0
            Rect { x: 280.0, y: 23.0, width: 80.0, height: 14.0 },      // 94 comments (far horizontally, close vertically)
            Rect { x: 270.0, y: 150.0, width: 87.0, height: 14.0 },     // 573 comments (closer horizontally, far vertically)
        ];

        let results = ctx.search_contextual("Helm comment", &candidates, &rects, 0);

        // MUST return idx 1 (within 60px Y-range)
        // MUST NOT return idx 2 (beyond 60px Y-range)
        assert_eq!(results.len(), 1, "Only one comment within Y-range should match");
        assert_eq!(results[0].0, 1, "Must select idx 1 (within 60px Y-range), not idx 2 (beyond range)");
    }

    #[test]
    fn test_fuzzy_match_with_aliases() {
        // User searches "john" - should match "Full name" input via placeholder alias "John Doe"
        let ctx = SearchContext::new();

        let candidates = vec!["Full name", "Company name", "Email"];
        let aliases: Vec<Vec<&str>> = vec![
            vec!["John Doe"],      // Full name has placeholder "John Doe"
            vec!["Acme Inc"],      // Company name has placeholder "Acme Inc"
            vec![],                // Email has no alias
        ];

        let results = ctx.fuzzy_match_with_aliases("john", &candidates, &aliases);

        // Should find "Full name" via alias "John Doe"
        assert!(!results.is_empty(), "Should find match via alias");
        assert_eq!(results[0].0, 0, "Full name (idx 0) should be top match via 'John Doe' alias");
    }

    #[test]
    fn test_search_contextual_with_aliases() {
        // Single segment search should use aliases
        let ctx = SearchContext::new();

        let candidates = vec!["Full name", "Company name"];
        let aliases: Vec<Vec<&str>> = vec![
            vec!["John Doe"],
            vec!["Acme Inc"],
        ];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 100.0, height: 20.0 },
            Rect { x: 0.0, y: 30.0, width: 100.0, height: 20.0 },
        ];

        let results = ctx.search_contextual_with_aliases("john", &candidates, &aliases, &rects, 0);

        assert!(!results.is_empty(), "Should find match");
        assert_eq!(results[0].0, 0, "Full name should match via alias");
    }

    // --- Edge case tests ---

    #[test]
    fn test_parse_query_multiple_spaces() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("hello  world");
        // split(' ') produces an empty string between consecutive spaces
        assert_eq!(segments.len(), 3);
        assert_eq!(segments[0], "hello");
        assert_eq!(segments[1], "");
        assert_eq!(segments[2], "world");
    }

    #[test]
    fn test_parse_query_leading_trailing_spaces() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("  hello  ");
        // Leading space produces ["", "", "hello", "", ""]
        assert_eq!(segments.len(), 5);
        assert_eq!(segments[0], "");
        assert_eq!(segments[2], "hello");
        assert_eq!(segments[4], "");
    }

    #[test]
    fn test_parse_query_three_segments() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("a b c");
        assert_eq!(segments.len(), 3);
        assert_eq!(segments[0], "a");
        assert_eq!(segments[1], "b");
        assert_eq!(segments[2], "c");
    }

    #[test]
    fn test_empty_query() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("");
        // split(' ') on empty string returns [""]
        assert_eq!(segments.len(), 1);
        assert_eq!(segments[0], "");
    }

    #[test]
    fn test_search_contextual_empty_candidates() {
        let ctx = SearchContext::new();
        let candidates: Vec<&str> = vec![];
        let rects: Vec<Rect> = vec![];
        // parent_focused_index=0 >= candidates.len()=0 → early return
        let results = ctx.search_contextual("parent child", &candidates, &rects, 0);
        assert!(results.is_empty(), "Empty candidates should yield no results");
    }

    #[test]
    fn test_search_contextual_out_of_bounds_parent() {
        let ctx = SearchContext::new();
        let candidates = vec!["foo", "bar"];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 50.0, height: 20.0 },
            Rect { x: 0.0, y: 30.0, width: 50.0, height: 20.0 },
        ];
        // parent_focused_index=5 > len=2 → should return empty
        let results = ctx.search_contextual("foo bar", &candidates, &rects, 5);
        assert!(results.is_empty(), "Out-of-bounds parent index should yield no results");
    }

    #[test]
    fn test_child_at_same_y_as_parent() {
        let ctx = SearchContext::new();
        let candidates = vec!["parent item", "child item"];
        let rects = vec![
            Rect { x: 0.0, y: 100.0, width: 100.0, height: 20.0 },
            Rect { x: 120.0, y: 100.0, width: 100.0, height: 20.0 },
        ];
        // y_distance = 0 which is <= 60, so child should be included
        let results = ctx.search_contextual("parent child", &candidates, &rects, 0);
        assert_eq!(results.len(), 1);
        assert_eq!(results[0].0, 1, "Child at same Y as parent should be included");
    }

    #[test]
    fn test_all_children_beyond_y_range() {
        let ctx = SearchContext::new();
        let candidates = vec!["parent label", "far child"];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 100.0, height: 20.0 },
            Rect { x: 0.0, y: 200.0, width: 100.0, height: 20.0 }, // 200px away > 60px
        ];
        let results = ctx.search_contextual("parent child", &candidates, &rects, 0);
        assert!(results.is_empty(), "All children beyond 60px Y-range should be filtered out");
    }

    #[test]
    fn test_candidates_with_identical_text() {
        let ctx = SearchContext::new();
        let candidates = vec!["Submit", "Submit", "Submit"];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 80.0, height: 30.0 },   // parent
            Rect { x: 0.0, y: 40.0, width: 80.0, height: 30.0 },   // within range
            Rect { x: 0.0, y: 200.0, width: 80.0, height: 30.0 },  // beyond range
        ];
        let results = ctx.search_contextual("Submit Submit", &candidates, &rects, 0);
        // idx 1 is within 60px, idx 2 is not. idx 0 itself may or may not match depending on fuzzy.
        // idx 0 has y_distance=0 (same as parent), so it could match too.
        assert!(!results.is_empty(), "Should find at least one match among identical texts");
        // Verify no result has idx 2 (beyond range)
        for (idx, _) in &results {
            assert_ne!(*idx, 2, "Index 2 (200px away) should be filtered out");
        }
    }

    #[test]
    fn test_alias_empty_array() {
        let ctx = SearchContext::new();
        let candidates = vec!["Username"];
        let aliases: Vec<Vec<&str>> = vec![vec![]]; // empty alias array
        let results = ctx.fuzzy_match_with_aliases("user", &candidates, &aliases);
        // Should still match via main candidate text
        assert!(!results.is_empty(), "Should match via candidate text even with empty aliases");
        assert_eq!(results[0].0, 0);
    }

    #[test]
    fn test_alias_matching() {
        let ctx = SearchContext::new();
        let candidates = vec!["Input field", "Other field"];
        let aliases: Vec<Vec<&str>> = vec![
            vec!["Enter your email"],  // alias for "Input field"
            vec!["Type name here"],    // alias for "Other field"
        ];
        // "email" should match idx 0 via alias, not via title
        let results = ctx.fuzzy_match_with_aliases("email", &candidates, &aliases);
        assert!(!results.is_empty(), "Should find match via alias");
        assert_eq!(results[0].0, 0, "Input field should match via 'Enter your email' alias");
    }
}
