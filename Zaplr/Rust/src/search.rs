use crate::geometry::Rect;
use fuzzy_matcher::skim::SkimMatcherV2;
use fuzzy_matcher::FuzzyMatcher;
use strsim::damerau_levenshtein;
use unicode_normalization::char::is_combining_mark;
use unicode_normalization::UnicodeNormalization;

/// Below this hybrid score a candidate is noise.
const SCORE_MIN: i64 = 100;
/// Contextual search: a child farther than this from the parent, vertically, belongs to another row.
const CHILD_Y_DISTANCE_MAX: f64 = 60.0;

/// Ranks candidates (each with optional aliases) against `query`, best first.
///
/// "parent child" (a space in the query) searches `child` (everything after the first
/// space) among the elements near `parent_index`, the element the user selected before
/// typing the space.
pub fn search(query: &str, candidates: &[&str], aliases: &[Vec<&str>], rects: &[Rect], parent_index: usize) -> Vec<usize> {
    let Some(child_query) = query.split_once(' ').map(|(_, child)| child.trim()) else {
        return fuzzy_rank(query, candidates, aliases).into_iter().map(|(index, _)| index).collect();
    };
    let Some(parent) = rects.get(parent_index).filter(|_| parent_index < candidates.len()) else {
        return Vec::new();
    };

    let mut results: Vec<(usize, f64)> = fuzzy_rank(child_query, candidates, aliases)
        .into_iter()
        .filter_map(|(child_index, text_score)| {
            let child = rects.get(child_index)?;
            if (child.y - parent.y).abs() > CHILD_Y_DISTANCE_MAX {
                return None;
            }
            // Index gap stands in for DOM distance; children before the parent are rarely the target.
            let tree_distance = if child_index > parent_index {
                child_index - parent_index
            } else {
                (parent_index - child_index) * 10
            };
            Some((child_index, 0.4 * text_score + 0.6 * proximity_score(child, parent, tree_distance)))
        })
        .collect();
    results.sort_by(|a, b| b.1.total_cmp(&a.1));
    results.into_iter().map(|(index, _)| index).collect()
}

/// 0..1, favoring DOM proximity over pixel proximity.
fn proximity_score(child: &Rect, parent: &Rect, tree_distance: usize) -> f64 {
    let pixel_distance = child.distance(parent);
    let pixel_score = 1.0 / (1.0 + pixel_distance / 100.0);
    let tree_score = 1.0 / (1.0 + tree_distance as f64);
    let container_score = if pixel_distance < 200.0 { 0.2 } else { 0.0 };
    0.4 * pixel_score + 0.5 * tree_score + 0.1 * container_score
}

/// Matching candidates with their score scaled to 0..1, sorted by raw score.
fn fuzzy_rank(query: &str, candidates: &[&str], aliases: &[Vec<&str>]) -> Vec<(usize, f64)> {
    let matcher = SkimMatcherV2::default();
    let query = normalize(query);
    let score = |text: &str| hybrid_score(&matcher, &query, &normalize(text));

    let mut results: Vec<(usize, i64)> = candidates
        .iter()
        .enumerate()
        .map(|(index, candidate)| {
            let alias_score = aliases.get(index).into_iter().flatten().map(|alias| score(alias)).max().unwrap_or(0);
            (index, score(candidate).max(alias_score))
        })
        .filter(|(_, score)| *score >= SCORE_MIN)
        .collect();
    // Raw scores: the 0..1 scale caps at 1.0 and would lose the ranking.
    results.sort_by_key(|&(_, score)| std::cmp::Reverse(score));
    results.into_iter().map(|(index, score)| (index, (score as f64 / 1000.0).min(1.0))).collect()
}

/// Lowercase, strip diacritics, fold dash variants to '-': "Café –" -> "cafe -".
fn normalize(s: &str) -> String {
    s.nfd()
        .filter(|c| !is_combining_mark(*c))
        .map(|c| match c {
            '–' | '—' | '−' | '‐' | '‑' | '⁃' => '-',
            _ => c,
        })
        .collect::<String>()
        .to_lowercase()
}

/// Ranks, never rejects: every candidate scores at least 1.
/// `(skim × 10 + levenshtein) × length_penalty + word_bonus + concat_bonus × length_penalty`.
/// The word bonus skips the penalty so long candidates with a whole-word hit still win; the
/// concat bonus takes it so "rom" ≈ "from" in a long tweet loses to "Romain" (prefix).
/// Both inputs must be normalized. Lengths count chars, like `damerau_levenshtein`.
fn hybrid_score(skim: &SkimMatcherV2, query: &str, candidate: &str) -> i64 {
    let skim_score = skim.fuzzy_match(candidate, query).unwrap_or(0);
    let (query_len, candidate_len) = (query.chars().count(), candidate.chars().count());
    let len_max = query_len.max(candidate_len) as f64;

    let lev_score = if query_len >= 2 {
        let similarity = 1.0 - damerau_levenshtein(query, candidate) as f64 / len_max;
        (similarity.max(0.0) * 100.0) as i64
    } else {
        0
    };

    let length_penalty = 1.0 - query_len.abs_diff(candidate_len) as f64 / len_max;

    let base_score = (skim_score * 10 + lev_score) as f64 * length_penalty;
    let concat_score = concat_bonus(query, candidate) as f64 * length_penalty;
    (base_score + word_bonus(query, candidate) as f64 + concat_score).max(1.0) as i64
}

/// Favors `query` as a whole word ("track" in "track the activity") over a mid-word hit ("uncracked"),
/// which still beats no hit ("slop" in "Microslop").
fn word_bonus(query: &str, candidate: &str) -> i64 {
    if candidate == query {
        return 500;
    }
    if candidate.split(|c: char| !c.is_alphanumeric()).any(|word| word == query) {
        return 300;
    }
    if candidate.starts_with(query) {
        return 200;
    }
    match candidate.find(query) {
        Some(pos) if !candidate[..pos].chars().next_back().is_some_and(char::is_alphanumeric) => 150,
        Some(_) => 100,
        None => 0,
    }
}

/// Typos of one word ("fgpa" -> "FPGA") and runs of 2-3 words typed as one ("z3fapi" -> "Z3 F API").
fn concat_bonus(query: &str, candidate: &str) -> i64 {
    let words: Vec<&str> = candidate.split(|c: char| !c.is_alphanumeric()).filter(|w| !w.is_empty()).collect();
    let query_len = query.chars().count();
    let similarity = |distance: usize, len: usize| 1.0 - distance as f64 / len.max(query_len) as f64;
    let mut best = 0;

    if query_len <= 6 {
        for word in &words {
            let (distance, word_len) = (damerau_levenshtein(query, word), word.chars().count());
            if distance <= 2 && word_len >= 3 {
                best = best.max((similarity(distance, word_len) * 400.0) as i64);
            }
        }
    }
    for window in (2..=3).flat_map(|size| words.windows(size)) {
        let joined = window.concat();
        let (distance, joined_len) = (damerau_levenshtein(query, &joined), joined.chars().count());
        let distance_max = (query_len.max(joined_len) as f64 * 0.3) as usize;
        if distance <= distance_max && joined_len >= 3 {
            best = best.max((similarity(distance, joined_len) * 350.0) as i64);
        }
    }
    best
}

#[cfg(test)]
mod tests {
    use super::*;

    fn rank(query: &str, candidates: &[&str]) -> Vec<usize> {
        let rects = vec![Rect::new(0.0, 0.0, 10.0, 10.0); candidates.len()];
        search(query, candidates, &[], &rects, 0)
    }

    fn rect(y: f64) -> Rect {
        Rect::new(0.0, y, 100.0, 20.0)
    }

    #[test]
    fn exact_case_and_accent_insensitive_match_ranks_first() {
        assert_eq!(rank("download", &["Download", "Upload", "Settings"])[0], 0);
        assert_eq!(rank("telecharger", &["Télécharger", "Créer", "Éditer"])[0], 0);
        assert_eq!(rank("éditer", &["Créer un fichier", "Éditer le document"])[0], 1);
        assert_eq!(rank("save", &["File -> Save", "Edit -> Copy"])[0], 0);
        assert_eq!(rank("Design", &["🎨 Design", "📁 Files"])[0], 0);
        assert_eq!(rank("git", &["GitHub - Pull Requests", "Google Drive", "Gmail - Inbox"])[0], 0);
    }

    #[test]
    fn unrelated_query_matches_nothing() {
        assert!(rank("xyz123", &["Download", "Upload", "Settings"]).is_empty());
    }

    #[test]
    fn whole_word_beats_mid_word_substring_in_shorter_text() {
        let candidates = ["A file format uncracked for 20 years", "Neuroscientists track the neural activity underlying an \"aha\""];
        assert_eq!(rank("track", &candidates)[0], 1);
    }

    #[test]
    fn typo_filters_out_short_noise() {
        let candidates = ["hide", "runit Linux: Guide to Unix Init Scheme", "Linux mode setting, from OCaml", "104 comments"];
        let results = rank("linx", &candidates);
        assert!(!results.contains(&0));
        assert!(matches!(results[0], 1 | 2));
    }

    #[test]
    fn name_beats_long_text_with_scattered_letters() {
        let candidates = [
            "So, I had verbal argument with a female colleague at work and now she is claiming that she felt abused.",
            "Romain Baumier",
        ];
        assert_eq!(rank("Romain", &candidates)[0], 1);
    }

    #[test]
    fn mid_word_substring_matches() {
        assert_eq!(rank("slop", &["Signaler", "Microslop forced me to switch to Linux"])[0], 1);
    }

    #[test]
    fn prefix_beats_typo_in_long_text() {
        let candidates = ["SwiftWasm @swiftwasm 21 hours ago BridgeJS is here! Import directly from TypeScript type definitions", "Romain Baumier"];
        assert_eq!(rank("rom", &candidates)[0], 1);
    }

    #[test]
    fn exact_match_ranks_in_top_two() {
        let results = rank("Download", &["File Download Manager", "Downloader Settings", "Download"]);
        assert!(results.iter().position(|&i| i == 2).unwrap() <= 1);
    }

    #[test]
    fn alias_matches_when_title_does_not() {
        let candidates = ["Full name", "Company name", "Email"];
        let aliases = vec![vec!["John Doe"], vec!["Acme Inc"], vec![]];
        let rects = vec![rect(0.0); 3];
        assert_eq!(search("john", &candidates, &aliases, &rects, 0)[0], 0);
    }

    #[test]
    fn normalize_strips_case_accents_and_dashes() {
        assert_eq!(normalize("CRÉER naïve [–]"), "creer naive [-]");
    }

    #[test]
    fn contextual_search_keeps_children_on_the_parent_row() {
        // HN regression: "Helm comment" picked the comments link of another article.
        let candidates = ["Other Article", "50 comments", "Helm 4.0", "2 comments"];
        let rects = [rect(0.0), rect(200.0), rect(50.0), rect(85.0)];
        assert_eq!(search("Helm comment", &candidates, &[], &rects, 2), vec![3]);
    }

    #[test]
    fn contextual_search_prefers_vertical_proximity() {
        // HN regression: a horizontally closer link 150px below won over the one 23px below.
        let candidates = ["Helm 4.0", "94 comments", "573 comments"];
        let rects = [rect(0.0), Rect::new(280.0, 23.0, 80.0, 14.0), Rect::new(270.0, 150.0, 87.0, 14.0)];
        assert_eq!(search("Helm comment", &candidates, &[], &rects, 0), vec![1]);
    }

    #[test]
    fn cjk_query_does_not_match_unrelated_cjk_text() {
        assert_eq!(rank("設定", &["表示", "設定", "ヘルプ"]), vec![1]);
    }

    #[test]
    fn contextual_query_is_everything_after_the_first_space() {
        let candidates = ["Helm 4.0", "Open", "Open file", "Save"];
        let rects = [rect(0.0), rect(10.0), rect(20.0), rect(30.0)];
        assert_eq!(search("Helm open file", &candidates, &[], &rects, 0), vec![2]);
        assert_eq!(search("Helm  save", &candidates, &[], &rects, 0), vec![3]);
    }

    #[test]
    fn contextual_search_with_invalid_parent_is_empty() {
        let rects = [rect(0.0), rect(30.0)];
        assert!(search("foo bar", &["foo", "bar"], &[], &rects, 5).is_empty());
        assert!(search("parent child", &[], &[], &[], 0).is_empty());
    }
}
