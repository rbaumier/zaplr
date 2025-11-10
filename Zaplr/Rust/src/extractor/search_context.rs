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
}
