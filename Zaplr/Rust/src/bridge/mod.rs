use crate::extractor::search_context::SearchContext;
use crate::extractor::fuzzy_matcher::Rect;

#[swift_bridge::bridge]
mod ffi {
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
        fn search_with_context_bridge(
            query: String,
            candidates: Vec<String>,
            rects: Vec<ContextRect>,
            focused_index: usize,
        ) -> Vec<ContextMatchResult>;
    }
}

pub fn search_with_context_bridge(
    query: String,
    candidates: Vec<String>,
    rects: Vec<ffi::ContextRect>,
    focused_index: usize,
) -> Vec<ffi::ContextMatchResult> {
    eprintln!("🦀 Rust: search_with_context_bridge called");
    eprintln!("🦀 Query: '{}' (length={})", query, query.len());
    eprintln!("🦀 Candidates: {} items", candidates.len());
    eprintln!("🦀 Rects: {} items", rects.len());
    eprintln!("🦀 Focused index: {}", focused_index);

    // Convert ContextRect to internal Rect
    let rust_rects: Vec<Rect> = rects
        .iter()
        .map(|r| Rect {
            x: r.x,
            y: r.y,
            width: r.width,
            height: r.height,
        })
        .collect();

    // Convert Vec<String> to Vec<&str>
    let candidates_refs: Vec<&str> = candidates.iter().map(|s| s.as_str()).collect();

    // Perform contextual search
    let ctx = SearchContext::new();
    let results = ctx.search_contextual(&query, &candidates_refs, &rust_rects, focused_index);

    eprintln!("🦀 Rust: Found {} results", results.len());

    // Convert to ContextMatchResult
    results
        .iter()
        .map(|(idx, score)| ffi::ContextMatchResult {
            candidate_index: *idx as u32,
            score: (score * 1000.0) as i32,
        })
        .collect()
}
