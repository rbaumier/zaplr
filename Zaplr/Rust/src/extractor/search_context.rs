use super::fuzzy_matcher::{Rect, MatchResult};
use std::os::raw::c_char;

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
        let segments = self.parse_query(query);

        if segments.len() == 1 {
            // Normal search - use fuzzy matcher directly
            return self.fuzzy_match_simple(segments[0], candidates);
        }

        // Contextual search
        let parent_query = segments[0];
        let child_query = segments[1];

        // First find parent matches
        let parent_matches = self.fuzzy_match_simple(parent_query, candidates);
        if parent_matches.is_empty() {
            return Vec::new();
        }

        // Get the focused parent element
        let parent_idx = if parent_focused_index < parent_matches.len() {
            parent_matches[parent_focused_index].0
        } else {
            parent_matches[0].0
        };

        let parent_rect = &rects[parent_idx];

        // Find child matches with proximity scoring
        let child_matches = self.fuzzy_match_simple(child_query, candidates);
        let mut results: Vec<(usize, f64)> = child_matches
            .into_iter()
            .filter(|(idx, _)| *idx != parent_idx) // Don't match parent itself
            .map(|(idx, text_score)| {
                let child_rect = &rects[idx];
                let proximity_score = Self::calculate_proximity_score(
                    child_rect,
                    parent_rect,
                    1, // Simplified: assume tree distance of 1
                );

                // Combine text score and proximity
                let combined_score = 0.4 * text_score + 0.6 * proximity_score;
                (idx, combined_score)
            })
            .collect();

        // Sort by combined score (descending)
        results.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap());
        results
    }

    /// Simple fuzzy matching wrapper (returns normalized scores 0-1)
    fn fuzzy_match_simple(&self, query: &str, candidates: &[&str]) -> Vec<(usize, f64)> {
        candidates
            .iter()
            .enumerate()
            .filter(|(_, candidate)| {
                candidate.to_lowercase().contains(&query.to_lowercase())
            })
            .map(|(idx, _)| (idx, 1.0))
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
            Rect { x: 10.0, y: 30.0, width: 80.0, height: 20.0 },   // comments (close)
            Rect { x: 500.0, y: 500.0, width: 80.0, height: 20.0 }, // other comments (far)
        ];

        let results = ctx.search_contextual("zombies comments", &candidates, &rects, 0);

        // Should return comments sorted by proximity to zombies
        assert_eq!(results.len(), 2); // Both comments match
        assert_eq!(results[0].0, 1); // Index 1 (closer comments) should be first
    }
}
