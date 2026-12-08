//! Swift entry points. swift-bridge 0.1 cannot pass Vec<struct>.
//! Structs travel as one Vec per field.

use crate::geometry::Rect;
use crate::label_placement::{place_labels, LabelInput, LabelPosition};
use crate::search::{Candidate, SearchIndex};
use crate::spatial_navigation::find_next_element;

pub use ffi::NavigationDirection;

#[swift_bridge::bridge]
mod ffi {
    // Lowercase: swift-bridge copies variant names into the Swift enum (`.up`).
    enum NavigationDirection {
        up,
        down,
        left,
        right,
    }

    extern "Rust" {
        type RustSearchIndex;
        // Candidate i owns the next `alias_counts[i]` entries of `aliases`.
        // Mismatched columns give an empty index.
        #[swift_bridge(init)]
        fn new(
            titles: Vec<String>,
            aliases: Vec<String>,
            alias_counts: Vec<usize>,
            rects_x: Vec<f64>,
            rects_y: Vec<f64>,
            rects_width: Vec<f64>,
            rects_height: Vec<f64>,
        ) -> RustSearchIndex;
        fn search(&self, query: &str) -> Vec<usize>;
    }

    extern "Rust" {

        fn spatial_navigation_bridge(
            rects_x: Vec<f64>,
            rects_y: Vec<f64>,
            rects_width: Vec<f64>,
            rects_height: Vec<f64>,
            current_index: Option<usize>,
            direction: NavigationDirection,
        ) -> Option<usize>;

        type LabelPosition;
        #[swift_bridge(get(x))]
        fn x(&self) -> f64;
        #[swift_bridge(get(y))]
        fn y(&self) -> f64;
        #[swift_bridge(get(is_default_position))]
        fn is_default_position(&self) -> bool;

        // Anchors are icon centers. One position per label, in input order.
        fn place_labels_bridge(
            screen_width: f64,
            screen_height: f64,
            anchor_x: Vec<f64>,
            anchor_y: Vec<f64>,
            icon_width: Vec<f64>,
            icon_height: Vec<f64>,
            label_width: Vec<f64>,
            label_height: Vec<f64>,
        ) -> Vec<LabelPosition>;
    }
}

fn same_len(columns: &[&[f64]]) -> bool {
    columns.windows(2).all(|pair| pair[0].len() == pair[1].len())
}

fn rects(x: &[f64], y: &[f64], width: &[f64], height: &[f64]) -> Option<Vec<Rect>> {
    same_len(&[x, y, width, height]).then(|| (0..x.len()).map(|i| Rect::new(x[i], y[i], width[i], height[i])).collect())
}

/// A `SearchIndex` built from Swift's columns.
pub struct RustSearchIndex(SearchIndex);

impl RustSearchIndex {
    #[expect(clippy::needless_pass_by_value, reason = "swift-bridge passes owned values")]
    fn new(
        titles: Vec<String>,
        aliases: Vec<String>,
        alias_counts: Vec<usize>,
        rects_x: Vec<f64>,
        rects_y: Vec<f64>,
        rects_width: Vec<f64>,
        rects_height: Vec<f64>,
    ) -> Self {
        let rects = rects(&rects_x, &rects_y, &rects_width, &rects_height).unwrap_or_default();
        let alias_total = alias_counts.iter().try_fold(0_usize, |sum, &count| sum.checked_add(count));
        let columns_match = rects.len() == titles.len() && alias_counts.len() == titles.len();
        if !columns_match || alias_total != Some(aliases.len()) {
            return Self(SearchIndex::new(&[]));
        }
        let mut remaining_aliases = aliases.iter().map(String::as_str);
        let candidates: Vec<Candidate> = titles
            .iter()
            .zip(alias_counts)
            .zip(rects)
            .map(|((text, count), rect)| Candidate { text, aliases: remaining_aliases.by_ref().take(count).collect(), rect })
            .collect();
        Self(SearchIndex::new(&candidates))
    }

    fn search(&self, query: &str) -> Vec<usize> {
        self.0.search(query)
    }
}

#[expect(clippy::needless_pass_by_value, reason = "swift-bridge passes owned values")]
fn spatial_navigation_bridge(
    rects_x: Vec<f64>,
    rects_y: Vec<f64>,
    rects_width: Vec<f64>,
    rects_height: Vec<f64>,
    current_index: Option<usize>,
    direction: NavigationDirection,
) -> Option<usize> {
    find_next_element(&rects(&rects_x, &rects_y, &rects_width, &rects_height)?, current_index, direction)
}

#[expect(clippy::too_many_arguments, reason = "swift-bridge passes structs as one Vec per field")]
#[expect(clippy::needless_pass_by_value, reason = "swift-bridge passes owned values")]
fn place_labels_bridge(
    screen_width: f64,
    screen_height: f64,
    anchor_x: Vec<f64>,
    anchor_y: Vec<f64>,
    icon_width: Vec<f64>,
    icon_height: Vec<f64>,
    label_width: Vec<f64>,
    label_height: Vec<f64>,
) -> Vec<LabelPosition> {
    if !same_len(&[&anchor_x, &anchor_y, &icon_width, &icon_height, &label_width, &label_height]) {
        return Vec::new();
    }
    let labels: Vec<LabelInput> = (0..anchor_x.len())
        .map(|i| LabelInput {
            anchor_x: anchor_x[i],
            anchor_y: anchor_y[i],
            icon_width: icon_width[i],
            icon_height: icon_height[i],
            label_width: label_width[i],
            label_height: label_height[i],
        })
        .collect();
    place_labels(screen_width, screen_height, &labels)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn strings(texts: &[&str]) -> Vec<String> {
        texts.iter().map(ToString::to_string).collect()
    }

    #[test]
    fn search_index_keeps_aliases_whole_and_rejects_mismatched_columns() {
        let coords = || vec![0.0, 0.0];
        let index = |aliases: &[&str], counts: Vec<usize>, x: Vec<f64>| {
            RustSearchIndex::new(strings(&["Full name", "Email"]), strings(aliases), counts, x, coords(), coords(), coords())
        };
        let aliases = ["Home|Acme", "John"];
        assert_eq!(index(&aliases, vec![1, 1], coords()).search("home|acme"), vec![0]);
        assert_eq!(index(&aliases, vec![1, 1], coords()).search("john"), vec![1]);
        assert_eq!(index(&aliases, vec![1, 1], coords()).search(""), vec![0, 1]);
        assert!(index(&aliases, vec![1, 0], coords()).search("").is_empty());
        assert!(index(&aliases, vec![2], coords()).search("").is_empty());
        assert!(index(&aliases, vec![1, 1], vec![0.0]).search("").is_empty());
        assert!(index(&aliases, vec![usize::MAX, 3], coords()).search("").is_empty());
    }

    #[test]
    fn search_index_reads_frames_from_their_columns() {
        // Only "50 comments" shares Helm's row.
        // Swapped x and y would put both there.
        let index = RustSearchIndex::new(strings(&["Helm", "2 comments", "50 comments"]), Vec::new(), vec![0, 0, 0], vec![0.0, 0.0, 0.0], vec![0.0, 300.0, 20.0], vec![50.0; 3], vec![20.0; 3]);
        assert_eq!(index.search("helm comment"), vec![2]);
    }

    #[test]
    fn spatial_navigation_rejects_mismatched_columns() {
        let nav = |x: Vec<f64>, current, direction| spatial_navigation_bridge(x, vec![0.0, 0.0], vec![50.0, 50.0], vec![50.0, 50.0], current, direction);
        assert_eq!(nav(vec![0.0, 100.0], Some(0), NavigationDirection::right), Some(1));
        assert_eq!(nav(vec![0.0, 100.0], None, NavigationDirection::right), Some(0));
        assert_eq!(nav(vec![0.0], Some(0), NavigationDirection::right), None);
    }

    #[test]
    fn place_labels_keeps_column_order() {
        // The second label collides and moves above the first icon.
        // Columns: anchor x/y, icon width/height, label width/height.
        let columns = [vec![100.0, 104.0], vec![200.0, 207.0], vec![30.0, 26.0], vec![24.0, 22.0], vec![40.0, 44.0], vec![16.0, 18.0]];
        let place = |c: &[Vec<f64>; 6]| place_labels_bridge(1000.0, 1000.0, c[0].clone(), c[1].clone(), c[2].clone(), c[3].clone(), c[4].clone(), c[5].clone());
        let expected = place(&columns);
        assert_eq!(expected, vec![LabelPosition { x: 80.0, y: 192.0, is_default_position: true }, LabelPosition { x: 82.0, y: 168.0, is_default_position: false }]);
        for i in 0..columns.len() {
            for j in i + 1..columns.len() {
                let mut swapped = columns.clone();
                swapped.swap(i, j);
                assert_ne!(place(&swapped), expected, "swapping columns {i} and {j} goes unnoticed");
            }
        }
    }

    #[test]
    fn place_labels_rejects_mismatched_columns() {
        let column = |value: f64| vec![value];
        assert!(place_labels_bridge(1000.0, 1000.0, column(100.0), column(200.0), column(20.0), column(10.0), column(40.0), Vec::new()).is_empty());
    }
}
