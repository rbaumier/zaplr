use fuzzy_matcher::FuzzyMatcher;
use fuzzy_matcher::skim::SkimMatcherV2;
use strsim::damerau_levenshtein;
use unicode_normalization::UnicodeNormalization;
use std::os::raw::c_char;
use std::ffi::CStr;

/// Normalise string: lowercase + remove diacritics
/// Examples: "Boîte" -> "boite", "Café" -> "cafe"
fn normalize(s: &str) -> String {
    use unicode_normalization::char::is_combining_mark;

    s.nfd()
        .filter(|c| !is_combining_mark(*c))
        .collect::<String>()
        .to_lowercase()
}

/// Calculate hybrid score: skim (fast, intelligent) + levenshtein (fallback for typos)
///
/// Strategy:
/// 1. Try skim first (subsequence matching) - very fast
/// 2. If skim score < 50, use Levenshtein distance as fallback
/// 3. Final score = (skim_score * 10) + levenshtein_score
///    → skim is 10x more important than levenshtein (prioritize relevance)
fn calculate_hybrid_score(
    skim: &SkimMatcherV2,
    query: &str,
    candidate: &str,
) -> i64 {
    // Score skim (pertinence) - fast subsequence matching
    let skim_score = skim
        .fuzzy_match(candidate, query)
        .unwrap_or(0);

    // Score Levenshtein (tolérance) - ONLY if skim is weak
    // This is the "safety net" for typos that skim can't handle
    let lev_score = if skim_score < 50 && query.len() >= 3 {
        let distance = damerau_levenshtein(query, candidate);
        let max_distance = query.len() / 2; // Allow up to 50% errors

        if distance > max_distance {
            0 // Too many errors, reject
        } else {
            // Convert distance to score (0-100)
            let ratio = (distance as f64) / (query.len() as f64);
            ((1.0 - ratio) * 100.0) as i64
        }
    } else {
        0 // Skim score is good enough, no need for Levenshtein
    };

    // Final score: skim × 10 + levenshtein
    // This heavily prioritizes intelligent matches over brute-force edit distance
    (skim_score * 10) + lev_score
}

/// FFI-compatible match result
/// Swift allocates an array of these, Rust fills it
#[repr(C)]
pub struct MatchResult {
    pub candidate_index: u32,  // Index in the original candidates array
    pub score: i32,             // Final hybrid score
}

/// FFI function: Hybrid fuzzy matching (skim + levenshtein)
///
/// Memory model: "Client allocates, library fills"
/// - Swift allocates a buffer of MatchResult
/// - Rust fills the buffer (writes up to results_capacity items)
/// - Returns the number of results actually written
///
/// Safety: No Rust-side allocation, no memory leaks, no free() needed
///
/// Arguments:
/// - query: C string query (will be normalized)
/// - candidates: Array of C string pointers
/// - candidates_len: Number of candidates
/// - results_out: Pre-allocated buffer (by Swift) to write results
/// - results_capacity: Max number of results (buffer size)
///
/// Returns: Number of results written (≤ results_capacity)
#[no_mangle]
pub extern "C" fn fuzzy_match_hybrid(
    query: *const c_char,
    candidates: *const *const c_char,
    candidates_len: usize,
    results_out: *mut MatchResult,
    results_capacity: usize,
) -> usize {
    // Safety checks - return 0 if any pointer is null
    if query.is_null() || candidates.is_null() || results_out.is_null() {
        return 0;
    }

    // Convert C string to Rust str
    let query_str = unsafe {
        match CStr::from_ptr(query).to_str() {
            Ok(s) => s,
            Err(_) => return 0, // Invalid UTF-8
        }
    };

    // Early exit for empty query
    if query_str.is_empty() {
        return 0;
    }

    // Convert C string array to Vec<&str>
    let candidates_vec: Vec<&str> = unsafe {
        std::slice::from_raw_parts(candidates, candidates_len)
            .iter()
            .filter_map(|&ptr| {
                if ptr.is_null() {
                    None
                } else {
                    CStr::from_ptr(ptr).to_str().ok()
                }
            })
            .collect()
    };

    // Normalize query once (lowercase + remove accents)
    let norm_query = normalize(query_str);

    // Create skim matcher
    let skim = SkimMatcherV2::default();

    // Calculate scores for all candidates
    let mut results: Vec<(usize, i64)> = candidates_vec
        .iter()
        .enumerate()
        .filter_map(|(idx, candidate)| {
            let norm_candidate = normalize(candidate);
            let score = calculate_hybrid_score(&skim, &norm_query, &norm_candidate);

            // Only include candidates with positive score
            if score > 0 {
                Some((idx, score))
            } else {
                None
            }
        })
        .collect();

    // Sort by score (descending) - best matches first
    results.sort_by(|a, b| b.1.cmp(&a.1));

    // Write to Swift's pre-allocated buffer
    // SAFE: Swift guarantees buffer has space for results_capacity items
    let results_slice = unsafe {
        std::slice::from_raw_parts_mut(results_out, results_capacity)
    };

    // Write up to results_capacity items
    let num_to_write = results.len().min(results_capacity);

    for i in 0..num_to_write {
        results_slice[i] = MatchResult {
            candidate_index: results[i].0 as u32,
            score: results[i].1 as i32,
        };
    }

    num_to_write
}
