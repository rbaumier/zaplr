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
            rects_x: Vec<f64>,
            rects_y: Vec<f64>,
            rects_width: Vec<f64>,
            rects_height: Vec<f64>,
            focused_index: usize,
        ) -> Vec<u32>;  // Return just the indices instead of ContextMatchResult structs
    }
}

pub fn search_with_context_bridge(
    query: String,
    candidates: Vec<String>,
    rects_x: Vec<f64>,
    rects_y: Vec<f64>,
    rects_width: Vec<f64>,
    rects_height: Vec<f64>,
    focused_index: usize,
) -> Vec<u32> {
    eprintln!("🦀 Rust: search_with_context_bridge called");
    eprintln!("🦀 Query: '{}' (length={})", query, query.len());
    eprintln!("🦀 Candidates: {} items", candidates.len());
    eprintln!("🦀 Rects: {} items", rects_x.len());
    eprintln!("🦀 Focused index: {}", focused_index);

    // Validate all arrays have same length
    let len = rects_x.len();
    if rects_y.len() != len || rects_width.len() != len || rects_height.len() != len {
        eprintln!("🦀 ERROR: Rect arrays have mismatched lengths");
        return Vec::new();
    }

    // Reconstruct rects from flat arrays
    let rust_rects: Vec<Rect> = (0..rects_x.len())
        .map(|i| Rect {
            x: rects_x[i],
            y: rects_y[i],
            width: rects_width[i],
            height: rects_height[i],
        })
        .collect();

    // Convert Vec<String> to Vec<&str>
    let candidates_refs: Vec<&str> = candidates.iter().map(|s| s.as_str()).collect();

    // Perform contextual search
    let ctx = SearchContext::new();
    let results = ctx.search_contextual(&query, &candidates_refs, &rust_rects, focused_index);

    eprintln!("🦀 Rust: Found {} results", results.len());

    // Return just the candidate indices (scores are not used on Swift side anyway)
    results
        .iter()
        .map(|(idx, _score)| *idx as u32)
        .collect()
}
