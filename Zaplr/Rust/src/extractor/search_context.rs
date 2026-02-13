use super::fuzzy_matcher::{Rect, calculate_hybrid_score, normalize};
use fuzzy_matcher::skim::SkimMatcherV2;
use crate::common::{aabb_distance, rust_log};

const Y_DISTANCE_THRESHOLD: f64 = 60.0;
const BEFORE_PARENT_PENALTY: usize = 10;
const CONTAINER_PROXIMITY_THRESHOLD: f64 = 200.0;
const PIXEL_SCORE_WEIGHT: f64 = 0.4;
const TREE_SCORE_WEIGHT: f64 = 0.5;
const CONTAINER_SCORE_WEIGHT: f64 = 0.1;
const TEXT_SCORE_WEIGHT: f64 = 0.4;
const PROXIMITY_SCORE_WEIGHT: f64 = 0.6;

/// Contextual search utilities for parent-child relationships
pub struct SearchContext;

/// Represents a single search segment (parent, child, etc.)
pub struct SearchSegment {
    pub query: String,
    pub focused_index: Option<usize>,
}

impl SearchContext {
    pub fn parse_query(query: &str) -> Vec<&str> {
        query.split(' ').collect()
    }

    /// Calculate minimum distance between two rectangles (edge to edge)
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
        let pixel_dist = Self::euclidean_distance(child_rect, parent_rect);
        let pixel_score = 1.0 / (1.0 + pixel_dist / 100.0);
        let tree_score = 1.0 / (1.0 + tree_distance as f64);
        let container_score = if pixel_dist < CONTAINER_PROXIMITY_THRESHOLD { 0.2 } else { 0.0 };

        PIXEL_SCORE_WEIGHT * pixel_score + TREE_SCORE_WEIGHT * tree_score + CONTAINER_SCORE_WEIGHT * container_score
    }

    /// Perform contextual search with parent-child relationships
    pub fn search_contextual(
        query: &str,
        candidates: &[&str],
        rects: &[Rect],
        parent_focused_index: usize,
    ) -> Vec<(usize, f64)> {
        let empty_aliases: Vec<Vec<&str>> = vec![Vec::new(); candidates.len()];
        Self::search_contextual_with_aliases(query, candidates, &empty_aliases, rects, parent_focused_index)
    }

    /// Perform contextual search with parent-child relationships and search aliases
    pub fn search_contextual_with_aliases(
        query: &str,
        candidates: &[&str],
        aliases: &[Vec<&str>],
        rects: &[Rect],
        parent_focused_index: usize,
    ) -> Vec<(usize, f64)> {
        let segments = Self::parse_query(query);

        if segments.len() == 1 {
            return Self::fuzzy_match_with_aliases(segments[0], candidates, aliases);
        }

        // Contextual search
        let child_query = segments[1];

        rust_log(&format!("🔍 Contextual search: child='{}'", child_query));

        let focused_parent_idx = parent_focused_index;

        if focused_parent_idx >= candidates.len() {
            rust_log(&format!("   ❌ Invalid parent_focused_index={} (candidates.len()={})", focused_parent_idx, candidates.len()));
            return Vec::new();
        }

        let parent_matches = vec![(focused_parent_idx, 1.0)];
        rust_log(&format!("   Selected parent: [{}] '{}' at ({}, {})",
            focused_parent_idx,
            candidates[focused_parent_idx],
            rects[focused_parent_idx].x,
            rects[focused_parent_idx].y));

        let child_matches = Self::fuzzy_match_with_aliases(child_query, candidates, aliases);
        rust_log(&format!("   Found {} child matches for '{}'", child_matches.len(), child_query));
        for (idx, score) in child_matches.iter().take(5) {
            rust_log(&format!("     - [{}] '{}' (score={})", idx, candidates[*idx], score));
        }

        rust_log(&format!("   Checking proximity for {} child candidates...", child_matches.len()));
        let mut results: Vec<(usize, f64)> = child_matches
            .into_iter()
            .filter_map(|(child_idx, text_score)| {
                let child_rect = &rects[child_idx];

                let mut best_parent_score = 0.0;
                let mut best_parent_idx = None;

                for &(parent_idx, _) in &parent_matches {
                    let parent_rect = &rects[parent_idx];

                    let y_distance = (child_rect.y - parent_rect.y).abs();
                    if y_distance > Y_DISTANCE_THRESHOLD {
                        rust_log(&format!("     [{}] '{}' at ({}, {}) REJECTED: y_distance={:.1}px > 60px from parent",
                            child_idx, candidates[child_idx], child_rect.x, child_rect.y, y_distance));
                        continue;
                    }

                    let pixel_dist = Self::euclidean_distance(child_rect, parent_rect);

                    let tree_distance = if child_idx > parent_idx {
                        child_idx - parent_idx
                    } else {
                        (parent_idx - child_idx) * BEFORE_PARENT_PENALTY
                    };

                    let proximity_score = Self::calculate_proximity_score(
                        child_rect,
                        parent_rect,
                        tree_distance,
                    );

                    rust_log(&format!("     [{}] '{}' at ({}, {}) ACCEPTED: y_distance={:.1}px, pixel_dist={:.1}px, proximity_score={:.3}",
                        child_idx, candidates[child_idx], child_rect.x, child_rect.y, y_distance, pixel_dist, proximity_score));

                    if proximity_score > best_parent_score {
                        best_parent_score = proximity_score;
                        best_parent_idx = Some(parent_idx);
                    }
                }

                best_parent_idx?;

                let combined_score = TEXT_SCORE_WEIGHT * text_score + PROXIMITY_SCORE_WEIGHT * best_parent_score;

                rust_log(&format!("   ✅ Final result: [{}] '{}' combined_score={:.3} (text={:.3}, proximity={:.3})",
                    child_idx, candidates[child_idx], combined_score, text_score, best_parent_score));

                Some((child_idx, combined_score))
            })
            .collect();

        rust_log(&format!("   Total results after proximity filtering: {}", results.len()));

        results.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap());

        results
    }

    /// Fuzzy matching with aliases - checks title AND aliases, returns best score
    fn fuzzy_match_with_aliases(query: &str, candidates: &[&str], aliases: &[Vec<&str>]) -> Vec<(usize, f64)> {
        let matcher = SkimMatcherV2::default();
        let norm_query = normalize(query);

        let mut results: Vec<(usize, i64, f64)> = candidates
            .iter()
            .enumerate()
            .filter_map(|(idx, candidate)| {
                let norm_candidate = normalize(candidate);
                let main_score = calculate_hybrid_score(&matcher, &norm_query, &norm_candidate);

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

                let best_score = main_score.max(alias_score);

                if best_score > 0 {
                    let normalized = (best_score as f64 / 1000.0).clamp(0.0, 1.0);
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

        results.sort_by(|a, b| b.1.cmp(&a.1));

        results.into_iter().map(|(idx, _, norm)| (idx, norm)).collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_query_segments() {
        let segments = SearchContext::parse_query("zombies comments");
        assert_eq!(segments.len(), 2);
        assert_eq!(segments[0], "zombies");
        assert_eq!(segments[1], "comments");
    }

    #[test]
    fn test_single_segment_returns_normal_search() {
        let segments = SearchContext::parse_query("zombies");
        assert_eq!(segments.len(), 1);
        assert_eq!(segments[0], "zombies");
    }

    #[test]
    fn test_euclidean_distance() {
        let rect1 = Rect { x: 0.0, y: 0.0, width: 10.0, height: 10.0 };
        let rect2 = Rect { x: 30.0, y: 40.0, width: 10.0, height: 10.0 };
        let distance = SearchContext::euclidean_distance(&rect1, &rect2);
        assert!((distance - 36.06).abs() < 0.1);
    }

    #[test]
    fn test_proximity_score() {
        let rect1 = Rect { x: 0.0, y: 0.0, width: 10.0, height: 10.0 };
        let rect2 = Rect { x: 10.0, y: 0.0, width: 10.0, height: 10.0 };
        let distance = SearchContext::euclidean_distance(&rect1, &rect2);
        assert_eq!(distance, 0.0);

        let score = SearchContext::calculate_proximity_score(&rect1, &rect2, 1);
        assert!(score > 0.5);
    }

    #[test]
    fn test_contextual_search() {
        let candidates = vec!["zombies article", "comments", "other comments"];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 100.0, height: 20.0 },
            Rect { x: 10.0, y: 30.0, width: 80.0, height: 20.0 },
            Rect { x: 500.0, y: 500.0, width: 80.0, height: 20.0 },
        ];

        let results = SearchContext::search_contextual("zombies comments", &candidates, &rects, 0);

        assert_eq!(results.len(), 1);
        assert_eq!(results[0].0, 1);
    }

    #[test]
    fn test_contextual_search_dom_order() {
        let candidates = vec![
            "Other Article",
            "50 comments",
            "Helm 4.0",
            "2 comments",
        ];

        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 200.0, height: 30.0 },
            Rect { x: 10.0, y: 200.0, width: 100.0, height: 20.0 },
            Rect { x: 0.0, y: 50.0, width: 200.0, height: 30.0 },
            Rect { x: 10.0, y: 85.0, width: 100.0, height: 20.0 },
        ];

        let results = SearchContext::search_contextual("Helm comment", &candidates, &rects, 2);

        assert_eq!(results.len(), 1, "Only one comment should match (idx 3)");
        assert_eq!(results[0].0, 3, "Must select 'comments' at idx 3 (within Y-range of parent)");
    }

    #[test]
    fn test_contextual_search_y_range() {
        let candidates = vec![
            "Helm 4.0",
            "94 comments",
            "573 comments",
        ];

        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 100.0, height: 21.0 },
            Rect { x: 280.0, y: 23.0, width: 80.0, height: 14.0 },
            Rect { x: 270.0, y: 150.0, width: 87.0, height: 14.0 },
        ];

        let results = SearchContext::search_contextual("Helm comment", &candidates, &rects, 0);

        assert_eq!(results.len(), 1, "Only one comment within Y-range should match");
        assert_eq!(results[0].0, 1, "Must select idx 1 (within 60px Y-range), not idx 2 (beyond range)");
    }

    #[test]
    fn test_fuzzy_match_with_aliases() {
        let candidates = vec!["Full name", "Company name", "Email"];
        let aliases: Vec<Vec<&str>> = vec![
            vec!["John Doe"],
            vec!["Acme Inc"],
            vec![],
        ];

        let results = SearchContext::fuzzy_match_with_aliases("john", &candidates, &aliases);

        assert!(!results.is_empty(), "Should find match via alias");
        assert_eq!(results[0].0, 0, "Full name (idx 0) should be top match via 'John Doe' alias");
    }

    #[test]
    fn test_search_contextual_with_aliases() {
        let candidates = vec!["Full name", "Company name"];
        let aliases: Vec<Vec<&str>> = vec![
            vec!["John Doe"],
            vec!["Acme Inc"],
        ];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 100.0, height: 20.0 },
            Rect { x: 0.0, y: 30.0, width: 100.0, height: 20.0 },
        ];

        let results = SearchContext::search_contextual_with_aliases("john", &candidates, &aliases, &rects, 0);

        assert!(!results.is_empty(), "Should find match");
        assert_eq!(results[0].0, 0, "Full name should match via alias");
    }

    // --- Edge case tests ---

    #[test]
    fn test_parse_query_multiple_spaces() {
        let segments = SearchContext::parse_query("hello  world");
        assert_eq!(segments.len(), 3);
        assert_eq!(segments[0], "hello");
        assert_eq!(segments[1], "");
        assert_eq!(segments[2], "world");
    }

    #[test]
    fn test_parse_query_leading_trailing_spaces() {
        let segments = SearchContext::parse_query("  hello  ");
        assert_eq!(segments.len(), 5);
        assert_eq!(segments[0], "");
        assert_eq!(segments[2], "hello");
        assert_eq!(segments[4], "");
    }

    #[test]
    fn test_parse_query_three_segments() {
        let segments = SearchContext::parse_query("a b c");
        assert_eq!(segments.len(), 3);
        assert_eq!(segments[0], "a");
        assert_eq!(segments[1], "b");
        assert_eq!(segments[2], "c");
    }

    #[test]
    fn test_empty_query() {
        let segments = SearchContext::parse_query("");
        assert_eq!(segments.len(), 1);
        assert_eq!(segments[0], "");
    }

    #[test]
    fn test_search_contextual_empty_candidates() {
        let candidates: Vec<&str> = vec![];
        let rects: Vec<Rect> = vec![];
        let results = SearchContext::search_contextual("parent child", &candidates, &rects, 0);
        assert!(results.is_empty(), "Empty candidates should yield no results");
    }

    #[test]
    fn test_search_contextual_out_of_bounds_parent() {
        let candidates = vec!["foo", "bar"];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 50.0, height: 20.0 },
            Rect { x: 0.0, y: 30.0, width: 50.0, height: 20.0 },
        ];
        let results = SearchContext::search_contextual("foo bar", &candidates, &rects, 5);
        assert!(results.is_empty(), "Out-of-bounds parent index should yield no results");
    }

    #[test]
    fn test_child_at_same_y_as_parent() {
        let candidates = vec!["parent item", "child item"];
        let rects = vec![
            Rect { x: 0.0, y: 100.0, width: 100.0, height: 20.0 },
            Rect { x: 120.0, y: 100.0, width: 100.0, height: 20.0 },
        ];
        let results = SearchContext::search_contextual("parent child", &candidates, &rects, 0);
        assert_eq!(results.len(), 1);
        assert_eq!(results[0].0, 1, "Child at same Y as parent should be included");
    }

    #[test]
    fn test_all_children_beyond_y_range() {
        let candidates = vec!["parent label", "far child"];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 100.0, height: 20.0 },
            Rect { x: 0.0, y: 200.0, width: 100.0, height: 20.0 },
        ];
        let results = SearchContext::search_contextual("parent child", &candidates, &rects, 0);
        assert!(results.is_empty(), "All children beyond 60px Y-range should be filtered out");
    }

    #[test]
    fn test_candidates_with_identical_text() {
        let candidates = vec!["Submit", "Submit", "Submit"];
        let rects = vec![
            Rect { x: 0.0, y: 0.0, width: 80.0, height: 30.0 },
            Rect { x: 0.0, y: 40.0, width: 80.0, height: 30.0 },
            Rect { x: 0.0, y: 200.0, width: 80.0, height: 30.0 },
        ];
        let results = SearchContext::search_contextual("Submit Submit", &candidates, &rects, 0);
        assert!(!results.is_empty(), "Should find at least one match among identical texts");
        for (idx, _) in &results {
            assert_ne!(*idx, 2, "Index 2 (200px away) should be filtered out");
        }
    }

    #[test]
    fn test_alias_empty_array() {
        let candidates = vec!["Username"];
        let aliases: Vec<Vec<&str>> = vec![vec![]];
        let results = SearchContext::fuzzy_match_with_aliases("user", &candidates, &aliases);
        assert!(!results.is_empty(), "Should match via candidate text even with empty aliases");
        assert_eq!(results[0].0, 0);
    }

    #[test]
    fn test_alias_matching() {
        let candidates = vec!["Input field", "Other field"];
        let aliases: Vec<Vec<&str>> = vec![
            vec!["Enter your email"],
            vec!["Type name here"],
        ];
        let results = SearchContext::fuzzy_match_with_aliases("email", &candidates, &aliases);
        assert!(!results.is_empty(), "Should find match via alias");
        assert_eq!(results[0].0, 0, "Input field should match via 'Enter your email' alias");
    }
}
