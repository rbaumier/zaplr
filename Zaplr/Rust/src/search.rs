use crate::geometry::Rect;
use fuzzy_matcher::skim::SkimMatcherV2;
use fuzzy_matcher::FuzzyMatcher;
use strsim::damerau_levenshtein;
use unicode_normalization::char::is_combining_mark;
use unicode_normalization::UnicodeNormalization;

/// Below this hybrid score a candidate is noise.
const SCORE_MIN: i64 = 100;
/// Contextual search: max vertical child-parent distance.
/// Farther children sit on another row.
const CHILD_Y_DISTANCE_MAX: f64 = 60.0;

/// A searchable element: text, aliases and frame.
pub struct Candidate<'a> {
    pub text: &'a str,
    pub aliases: Vec<&'a str>,
    pub rect: Rect,
}

/// Ranks candidates (and their aliases) against `query`, best first.
///
/// Contextual: "parent child" searches `child` near `parent_index`.
/// `child` is everything after the first space.
/// Empty without parent or child.
pub fn search(query: &str, candidates: &[Candidate], parent_index: Option<usize>) -> Vec<usize> {
    let Some(child_query) = query.split_once(' ').map(|(_, child)| child.trim()) else {
        return fuzzy_rank(query, candidates).into_iter().map(|(index, _)| index).collect();
    };
    let Some((parent_index, parent)) = parent_index.and_then(|index| Some((index, candidates.get(index)?.rect))) else {
        return Vec::new();
    };
    if child_query.is_empty() {
        return Vec::new();
    }

    let mut children: Vec<(usize, f64)> = fuzzy_rank(child_query, candidates)
        .into_iter()
        .filter_map(|(child_index, text_score)| {
            let child = &candidates[child_index].rect;
            if (child.y - parent.y).abs() > CHILD_Y_DISTANCE_MAX {
                return None;
            }
            // Index gap approximates DOM distance. Children before the parent rarely match.
            let index_gap = child_index.abs_diff(parent_index);
            let tree_distance = if child_index > parent_index { index_gap } else { index_gap.saturating_mul(10) };
            Some((child_index, 0.4 * text_score + 0.6 * proximity_score(child, &parent, tree_distance)))
        })
        .collect();
    children.sort_by(|a, b| b.1.total_cmp(&a.1));
    children.into_iter().map(|(index, _)| index).collect()
}

/// 0..1, favoring DOM proximity over pixel proximity.
fn proximity_score(child: &Rect, parent: &Rect, tree_distance: usize) -> f64 {
    let pixel_distance = child.distance(parent);
    let pixel_score = 1.0 / (1.0 + pixel_distance / 100.0);
    let tree_score = 1.0 / (1.0 + tree_distance as f64);
    let container_score = if pixel_distance < 200.0 { 0.2 } else { 0.0 };
    0.4 * pixel_score + 0.5 * tree_score + 0.1 * container_score
}

/// Matches with scores scaled to 0..1, sorted by raw score.
fn fuzzy_rank(query: &str, candidates: &[Candidate]) -> Vec<(usize, f64)> {
    let matcher = SkimMatcherV2::default();
    let query = normalize(query);
    let score = |text: &str| hybrid_score(&matcher, &query, &normalize(text));

    let mut ranked: Vec<(usize, i64)> = candidates
        .iter()
        .enumerate()
        .map(|(index, candidate)| {
            let alias_score = candidate.aliases.iter().map(|alias| score(alias)).max().unwrap_or(0);
            (index, score(candidate.text).max(alias_score))
        })
        .filter(|(_, score)| *score >= SCORE_MIN)
        .collect();
    // Sort raw scores: the capped 0..1 scale loses ranking.
    ranked.sort_by_key(|&(_, score)| std::cmp::Reverse(score));
    ranked.into_iter().map(|(index, score)| (index, (score as f64 / 1000.0).min(1.0))).collect()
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
/// Both inputs must be normalized.
fn hybrid_score(skim: &SkimMatcherV2, query: &str, candidate: &str) -> i64 {
    let skim_score = skim.fuzzy_match(candidate, query).unwrap_or(0);
    // Char counts, like `damerau_levenshtein`.
    let (query_len, candidate_len) = (query.chars().count(), candidate.chars().count());
    let len_max = query_len.max(candidate_len) as f64;

    let lev_score = if query_len >= 2 {
        let similarity = 1.0 - damerau_levenshtein(query, candidate) as f64 / len_max;
        (similarity.max(0.0) * 100.0) as i64
    } else {
        0
    };

    let length_penalty = 1.0 - query_len.abs_diff(candidate_len) as f64 / len_max;

    let base_score = skim_score.saturating_mul(10).saturating_add(lev_score) as f64 * length_penalty;
    // Penalized: "rom" in a long tweet loses to "Romain".
    let concat_score = concat_bonus(query, candidate) as f64 * length_penalty;
    // Unpenalized: a whole-word hit in long text still wins.
    // comply-ignore: rust-no-as-numeric-cast — float to int truncation has no From/TryFrom
    (base_score + word_bonus(query, candidate) as f64 + concat_score).max(1.0) as i64
}

/// Whole word ("track the activity") beats mid-word ("uncracked").
/// Mid-word ("Microslop") still beats no hit.
fn word_bonus(query: &str, candidate: &str) -> i64 {
    if candidate == query {
        return 500;
    }
    if words(candidate).any(|word| word == query) {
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

/// Bonus for one-word typos ("fgpa" for "FPGA").
/// Also for 2-3 words typed together ("z3fapi" for "Z3 F API").
fn concat_bonus(query: &str, candidate: &str) -> i64 {
    let words: Vec<&str> = words(candidate).collect();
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

/// Alphanumeric runs: "File -> Save" gives "File", "Save".
fn words(text: &str) -> impl Iterator<Item = &str> {
    text.split(|c: char| !c.is_alphanumeric()).filter(|word| !word.is_empty())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn placed<'a>(texts: &[&'a str], rects: &[Rect]) -> Vec<Candidate<'a>> {
        texts.iter().zip(rects).map(|(&text, &rect)| Candidate { text, aliases: Vec::new(), rect }).collect()
    }

    fn rank(query: &str, texts: &[&str]) -> Vec<usize> {
        search(query, &placed(texts, &vec![Rect::new(0.0, 0.0, 10.0, 10.0); texts.len()]), None)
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
        let ranked = rank("linx", &candidates);
        assert!(!ranked.contains(&0));
        assert!(matches!(ranked[0], 1 | 2));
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
        let ranked = rank("Download", &["File Download Manager", "Downloader Settings", "Download"]);
        assert!(ranked.iter().position(|&i| i == 2).unwrap() <= 1);
    }

    #[test]
    fn alias_matches_when_title_does_not() {
        let mut candidates = placed(&["Full name", "Company name", "Email"], &[rect(0.0); 3]);
        candidates[0].aliases = vec!["John Doe"];
        candidates[1].aliases = vec!["Acme Inc"];
        assert_eq!(search("john", &candidates, None)[0], 0);
    }

    #[test]
    fn normalize_strips_case_accents_and_dashes() {
        assert_eq!(normalize("CRÉER naïve [–]"), "creer naive [-]");
    }

    #[test]
    fn contextual_search_keeps_children_on_the_parent_row() {
        // HN regression: "Helm comment" picked another article's comments link.
        let candidates = placed(&["Other Article", "50 comments", "Helm 4.0", "2 comments"], &[rect(0.0), rect(200.0), rect(50.0), rect(85.0)]);
        assert_eq!(search("Helm comment", &candidates, Some(2)), vec![3]);
    }

    #[test]
    fn contextual_search_prefers_vertical_proximity() {
        // HN regression: a link 150px below beat one 23px below.
        // The 150px link was horizontally closer.
        let rects = [rect(0.0), Rect::new(280.0, 23.0, 80.0, 14.0), Rect::new(270.0, 150.0, 87.0, 14.0)];
        let candidates = placed(&["Helm 4.0", "94 comments", "573 comments"], &rects);
        assert_eq!(search("Helm comment", &candidates, Some(0)), vec![1]);
    }

    #[test]
    fn cjk_query_does_not_match_unrelated_cjk_text() {
        assert_eq!(rank("設定", &["表示", "設定", "ヘルプ"]), vec![1]);
    }

    #[test]
    fn contextual_query_is_everything_after_the_first_space() {
        let candidates = placed(&["Helm 4.0", "Open", "Open file", "Save"], &[rect(0.0), rect(10.0), rect(20.0), rect(30.0)]);
        assert_eq!(search("Helm open file", &candidates, Some(0)), vec![2]);
        assert_eq!(search("Helm  save", &candidates, Some(0)), vec![3]);
    }

    #[test]
    fn contextual_search_without_parent_or_child_is_empty() {
        let candidates = placed(&["foo", "File -> Save"], &[rect(0.0), rect(30.0)]);
        assert!(search("foo save", &candidates, Some(5)).is_empty());
        assert!(search("foo save", &candidates, None).is_empty());
        assert!(search("parent child", &[], Some(0)).is_empty());
        assert!(search("foo ", &candidates, Some(0)).is_empty());
    }

    #[test]
    fn words_skip_empty_fragments() {
        assert!(words("File -> Save").eq(["File", "Save"]));
    }
}
