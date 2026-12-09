use crate::geometry::Rect;
use fuzzy_matcher::skim::SkimMatcherV2;
use fuzzy_matcher::FuzzyMatcher;
use std::thread;
use strsim::damerau_levenshtein;
use unicode_normalization::char::is_combining_mark;
use unicode_normalization::UnicodeNormalization;

/// Below this hybrid score a candidate is noise.
const SCORE_MIN: i64 = 100;
/// Contextual search: max vertical child-parent distance.
/// Farther children sit on another row.
const CHILD_Y_DISTANCE_MAX: f64 = 60.0;

/// Longer texts skip the concatenation bonus.
/// Its word windows on long aliases dominated search time.
const CONCAT_WORDS_MAX: usize = 8;
/// Smaller lists score on one thread.
/// Spawning would cost more than it saves.
const SCORE_CHUNK_LEN_MIN: usize = 250;

/// A searchable element: text, aliases and frame.
pub struct Candidate<'a> {
    pub text: &'a str,
    pub aliases: Vec<&'a str>,
    pub rect: Rect,
}

/// Candidates normalized once per element list, searched on every keystroke.
pub struct SearchIndex {
    elements: Vec<Element>,
}

struct Element {
    title: Text,
    aliases: Vec<Text>,
    rect: Rect,
}

/// A normalized text and the parts of it scoring reads.
struct Text {
    normalized: String,
    char_count: usize,
    words: Vec<String>,
    /// 2- and 3-word runs joined: "z3 f api" gives "z3fapi".
    /// Empty past `CONCAT_WORDS_MAX` words.
    joined_words: Vec<String>,
}

impl Text {
    fn new(text: &str) -> Self {
        let normalized = normalize(text);
        let words: Vec<String> = words(&normalized).map(str::to_owned).collect();
        let joined_words = if words.len() <= CONCAT_WORDS_MAX {
            (2..=3).flat_map(|size| words.windows(size)).map(<[String]>::concat).collect()
        } else {
            Vec::new()
        };
        Self { char_count: normalized.chars().count(), normalized, words, joined_words }
    }
}

impl SearchIndex {
    pub fn new(candidates: &[Candidate]) -> Self {
        let elements = candidates
            .iter()
            .map(|candidate| Element {
                title: Text::new(candidate.text),
                aliases: candidate.aliases.iter().map(|alias| Text::new(alias)).collect(),
                rect: candidate.rect,
            })
            .collect();
        Self { elements }
    }

    /// Ranks candidates and aliases against the trimmed `query`, best first.
    /// Whitespace only: every index in order.
    /// "parent child": `child` near the best `parent` match.
    /// Otherwise the whole query ("new york").
    pub fn search(&self, query: &str) -> Vec<usize> {
        let query = query.trim();
        if query.is_empty() {
            return (0..self.elements.len()).collect();
        }
        // Any whitespace: the Japanese IME types U+3000 between words.
        if let Some((parent_query, child_query)) = query.split_once(char::is_whitespace) {
            let children = self.children_near_parent(parent_query, child_query.trim_start());
            if !children.is_empty() {
                return children;
            }
        }
        self.fuzzy_rank(query).into_iter().map(|(index, _)| index).collect()
    }

    fn children_near_parent(&self, parent_query: &str, child_query: &str) -> Vec<usize> {
        let Some(&(parent_index, _)) = self.fuzzy_rank(parent_query).first() else {
            return Vec::new();
        };
        let parent = self.elements[parent_index].rect;
        let mut children: Vec<(usize, f64)> = self
            .fuzzy_rank(child_query)
            .into_iter()
            .filter_map(|(child_index, text_score)| {
                let child = &self.elements[child_index].rect;
                if (child.y - parent.y).abs() > CHILD_Y_DISTANCE_MAX {
                    return None;
                }
                Some((child_index, 0.4 * text_score + 0.6 * proximity_score(child, &parent)))
            })
            .collect();
        children.sort_by(|a, b| b.1.total_cmp(&a.1));
        children.into_iter().map(|(index, _)| index).collect()
    }

    /// Matches with scores scaled to 0..1, best first.
    /// At equal score, a title match beats an alias-only match.
    /// Any web page can hide any text in an alias.
    fn fuzzy_rank(&self, query: &str) -> Vec<(usize, f64)> {
        let mut ranked: Vec<(usize, (i64, bool))> =
            self.scores(&Text::new(query)).into_iter().enumerate().filter(|&(_, (score, _))| score >= SCORE_MIN).collect();
        // Sort raw scores: the capped 0..1 scale loses ranking.
        // Stable: the earlier element wins a full tie.
        ranked.sort_by_key(|&(_, (score, is_alias_only))| (std::cmp::Reverse(score), is_alias_only));
        ranked.into_iter().map(|(index, (score, _))| (index, (score as f64 / 1000.0).min(1.0))).collect()
    }

    /// Per element: best score, and whether it is alias-only.
    /// One core takes about 30 ms for 5,000 elements.
    /// So scoring spreads over all cores.
    fn scores(&self, query: &Text) -> Vec<(i64, bool)> {
        self.scores_on(query, thread::Builder::new)
    }

    /// `worker` configures each scoring thread.
    /// The OS may refuse a thread.
    /// Its chunk then scores on the calling thread.
    /// A panic would cross FFI and abort the app.
    fn scores_on(&self, query: &Text, worker: impl Fn() -> thread::Builder) -> Vec<(i64, bool)> {
        let score_all = |elements: &[Element]| {
            let matcher = SkimMatcherV2::default();
            let score = |text: &Text| hybrid_score(&matcher, query, text);
            elements
                .iter()
                .map(|element| {
                    let title_score = score(&element.title);
                    let alias_score = element.aliases.iter().map(score).max().unwrap_or(0);
                    (title_score.max(alias_score), alias_score > title_score)
                })
                .collect::<Vec<_>>()
        };
        let threads = thread::available_parallelism().map_or(1, usize::from);
        let chunk_len = self.elements.len().div_ceil(threads).max(SCORE_CHUNK_LEN_MIN);
        thread::scope(|scope| {
            let workers: Vec<_> =
                self.elements.chunks(chunk_len).map(|chunk| (chunk, worker().spawn_scoped(scope, move || score_all(chunk)))).collect();
            workers
                .into_iter()
                .flat_map(|(chunk, spawned)| match spawned {
                    Ok(handle) => handle.join().unwrap_or_else(|panic| std::panic::resume_unwind(panic)),
                    Err(_) => score_all(chunk),
                })
                .collect()
        })
    }
}

/// 0..1 from geometry alone.
/// List order is not document order.
/// Chromium's web fallback groups results by role.
/// Favors the parent's row, then what follows the parent.
fn proximity_score(child: &Rect, parent: &Rect) -> f64 {
    let pixel_score = 1.0 / (1.0 + child.distance(parent) / 100.0);
    let is_same_row = child.y < parent.max_y() && child.max_y() > parent.y;
    // HN: a title's own comments link sits below it.
    // The previous story's sits above it.
    let follows_parent = if is_same_row { child.x >= parent.x } else { child.y >= parent.y };
    let row_score = if is_same_row { 0.3 } else { 0.0 };
    let order_score = if follows_parent { 0.2 } else { 0.0 };
    0.5 * pixel_score + row_score + order_score
}

/// Lowercase, strip diacritics: "Café" -> "cafe".
/// Fold dash variants to '-' and whitespace to ' '.
fn normalize(s: &str) -> String {
    s.nfd()
        .filter(|c| !is_combining_mark(*c))
        .map(|c| match c {
            '–' | '—' | '−' | '‐' | '‑' | '⁃' => '-',
            c if c.is_whitespace() => ' ',
            _ => c,
        })
        .collect::<String>()
        .to_lowercase()
}

/// Ranks, never rejects: every candidate scores at least 1.
fn hybrid_score(skim: &SkimMatcherV2, query: &Text, candidate: &Text) -> i64 {
    let skim_score = skim.fuzzy_match(&candidate.normalized, &query.normalized).unwrap_or(0);
    // Char counts, like `damerau_levenshtein`.
    let (query_len, candidate_len) = (query.char_count, candidate.char_count);
    let len_max = query_len.max(candidate_len) as f64;

    let lev_score = if query_len >= 2 {
        let similarity = 1.0 - damerau_levenshtein(&query.normalized, &candidate.normalized) as f64 / len_max;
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
    (base_score + word_bonus(&query.normalized, candidate) as f64 + concat_score).max(1.0) as i64
}

/// Whole word ("track the activity") beats mid-word ("uncracked").
/// Mid-word ("Microslop") still beats no hit.
fn word_bonus(query: &str, candidate: &Text) -> i64 {
    let text = &candidate.normalized;
    if text == query {
        return 500;
    }
    if candidate.words.iter().any(|word| word == query) {
        return 300;
    }
    if text.starts_with(query) {
        return 200;
    }
    match text.find(query) {
        Some(pos) if !text[..pos].chars().next_back().is_some_and(char::is_alphanumeric) => 150,
        Some(_) => 100,
        None => 0,
    }
}

/// Bonus for one-word typos ("fgpa" for "FPGA").
/// Also for 2-3 words typed together ("z3fapi" for "Z3 F API").
fn concat_bonus(query: &Text, candidate: &Text) -> i64 {
    let query_len = query.char_count;
    let similarity = |distance: usize, len: usize| 1.0 - distance as f64 / len.max(query_len) as f64;
    // Skips texts that can't qualify before computing the distance.
    // The distance is at least the length gap.
    let distance_within = |text: &str, len: usize, distance_max: usize| {
        (len >= 3 && len.abs_diff(query_len) <= distance_max)
            .then(|| damerau_levenshtein(&query.normalized, text))
            .filter(|&distance| distance <= distance_max)
    };
    let mut best = 0;

    if query_len <= 6 {
        for word in &candidate.words {
            let word_len = word.chars().count();
            if let Some(distance) = distance_within(word, word_len, 2) {
                best = best.max((similarity(distance, word_len) * 400.0) as i64);
            }
        }
    }
    for joined in &candidate.joined_words {
        let joined_len = joined.chars().count();
        let distance_max = (query_len.max(joined_len) as f64 * 0.3) as usize;
        if let Some(distance) = distance_within(joined, joined_len, distance_max) {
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

    fn search(query: &str, candidates: &[Candidate]) -> Vec<usize> {
        SearchIndex::new(candidates).search(query)
    }

    fn rank(query: &str, texts: &[&str]) -> Vec<usize> {
        search(query, &placed(texts, &vec![Rect::new(0.0, 0.0, 10.0, 10.0); texts.len()]))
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
    fn blank_query_gives_every_index_in_order() {
        assert_eq!(rank("", &["b", "a", "c"]), vec![0, 1, 2]);
        assert_eq!(rank("  ", &["b", "a"]), vec![0, 1]);
        assert!(rank("", &[]).is_empty());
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
        assert_eq!(search("john", &candidates)[0], 0);
    }

    #[test]
    fn title_match_beats_earlier_alias_match_at_equal_score() {
        // An earlier ad hides "Download" in screen-reader text.
        // The page's own button must stay first.
        let mut candidates = placed(&["ad", "Download"], &[rect(0.0), rect(300.0)]);
        candidates[0].aliases = vec!["Download"];
        assert_eq!(search("download", &candidates), vec![1, 0]);
    }

    #[test]
    fn normalize_strips_case_accents_and_dashes() {
        assert_eq!(normalize("CRÉER naïve [–]"), "creer naive [-]");
    }

    #[test]
    fn contextual_search_keeps_children_on_the_parent_row() {
        // HN regression: "Helm comment" picked another article's comments link.
        let candidates = placed(&["Other Article", "50 comments", "Helm 4.0", "2 comments"], &[rect(0.0), rect(200.0), rect(50.0), rect(85.0)]);
        assert_eq!(search("Helm comment", &candidates), vec![3]);
    }

    #[test]
    fn contextual_search_prefers_vertical_proximity() {
        // HN regression: a link 150px below beat one 23px below.
        // The 150px link was horizontally closer.
        let rects = [rect(0.0), Rect::new(280.0, 23.0, 80.0, 14.0), Rect::new(270.0, 150.0, 87.0, 14.0)];
        let candidates = placed(&["Helm 4.0", "94 comments", "573 comments"], &rects);
        assert_eq!(search("Helm comment", &candidates), vec![1]);
    }

    #[test]
    fn contextual_parent_is_the_best_match_for_the_first_word() {
        // The typed text alone picks the parent.
        let candidates = placed(&["Helm 4.0", "2 comments", "Other", "50 comments"], &[rect(0.0), rect(25.0), rect(300.0), rect(325.0)]);
        assert_eq!(search("helm comment", &candidates), vec![1]);
        assert_eq!(search("other comment", &candidates), vec![3]);
        // Equal parents: the earlier one wins.
        let twins = placed(&["Helm", "2 comments", "Helm", "50 comments"], &[rect(0.0), rect(25.0), rect(300.0), rect(325.0)]);
        assert_eq!(search("helm comment", &twins), vec![1]);
    }

    #[test]
    fn multi_word_title_far_from_the_first_word_match_is_found() {
        // Header links "new" and "Sign in" match first words.
        // Both sit far from the titles.
        let candidates = placed(
            &["new", "past", "New York Times sues over AI training", "Sign in", "Sign up for the newsletter"],
            &[rect(10.0), rect(10.0), rect(400.0), rect(10.0), rect(600.0)],
        );
        assert_eq!(search("new york", &candidates)[0], 2);
        assert_eq!(search("sign up", &candidates)[0], 4);
    }

    #[test]
    fn surrounding_spaces_search_the_trimmed_query() {
        let candidates = placed(&["Helm 4.0", "Download"], &[rect(0.0), rect(10.0)]);
        assert_eq!(search("download ", &candidates), vec![1]);
        assert_eq!(search(" helm ", &candidates), vec![0]);
    }

    #[test]
    fn contextual_query_is_everything_after_the_first_space() {
        let candidates = placed(&["Helm 4.0", "Open", "Open file", "Save"], &[rect(0.0), rect(10.0), rect(20.0), rect(30.0)]);
        assert_eq!(search("Helm open file", &candidates), vec![2]);
        assert_eq!(search("Helm  save", &candidates), vec![3]);
    }

    #[test]
    fn contextual_search_ignores_list_order() {
        // Chromium's fallback lists buttons before links.
        // Row A's Reply must still win "alice reply".
        let alice = Rect::new(0.0, 0.0, 100.0, 20.0);
        let (reply_a, bob, reply_b) = (Rect::new(300.0, 0.0, 50.0, 20.0), Rect::new(0.0, 40.0, 100.0, 20.0), Rect::new(300.0, 40.0, 50.0, 20.0));
        let document_order = placed(&["Alice", "Reply", "Bob", "Reply"], &[alice, reply_a, bob, reply_b]);
        let role_order = placed(&["Reply", "Reply", "Alice", "Bob"], &[reply_a, reply_b, alice, bob]);
        assert_eq!(search("alice reply", &document_order)[0], 1);
        assert_eq!(search("alice reply", &role_order)[0], 0);
    }

    #[test]
    fn contextual_search_prefers_the_child_below_over_the_one_above() {
        // HN: the previous story's comments link is above the title.
        // It is listed after the title's own.
        let candidates = placed(&["94 comments", "50 comments", "Helm 4.0"], &[rect(22.0), rect(-22.0), rect(0.0)]);
        assert_eq!(search("helm comment", &candidates)[0], 0);
    }

    #[test]
    fn any_unicode_whitespace_separates_and_blanks_the_query() {
        let candidates = placed(&["Helm 4.0", "2 comments", "Other", "50 comments"], &[rect(0.0), rect(25.0), rect(300.0), rect(325.0)]);
        assert_eq!(search("helm\u{3000}comment", &candidates), search("helm comment", &candidates));
        assert_eq!(search("helm\u{3000}comment", &candidates), vec![1]);
        for blank in [" ", "\u{3000}", "\t\n", "\u{a0}"] {
            assert_eq!(search(blank, &candidates), vec![0, 1, 2, 3], "{blank:?}");
        }
    }

    #[test]
    fn scoring_runs_on_the_calling_thread_when_threads_cannot_spawn() {
        let refused = || thread::Builder::new().stack_size(1 << 60);
        assert!(refused().spawn(|| ()).is_err(), "the forced failure must actually fail");
        // Enough elements for several chunks.
        let texts: Vec<String> = (0..3 * SCORE_CHUNK_LEN_MIN).map(|i| format!("item {i}")).collect();
        let candidates = placed(&texts.iter().map(String::as_str).collect::<Vec<_>>(), &vec![rect(0.0); texts.len()]);
        let index = SearchIndex::new(&candidates);
        let query = Text::new("item 42");
        assert_eq!(index.scores_on(&query, refused), index.scores(&query));
    }

    #[test]
    fn cjk_query_does_not_match_unrelated_cjk_text() {
        assert_eq!(rank("設定", &["表示", "設定", "ヘルプ"]), vec![1]);
    }

    #[test]
    fn words_skip_empty_fragments() {
        assert!(words("File -> Save").eq(["File", "Save"]));
    }
}

