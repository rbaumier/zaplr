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
}
