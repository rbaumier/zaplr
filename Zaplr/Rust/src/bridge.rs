//! Swift entry points. swift-bridge 0.1 cannot pass Vec<struct>.
//! Structs travel as one Vec per field.

use crate::geometry::Rect;
use crate::label_placement::{place_labels, LabelInput, LabelPosition};
use crate::search::{search, Candidate};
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
        // Candidate i owns the next `alias_counts[i]` entries of `aliases`.
        // `focused_index`: parent of a contextual query, None for no context.
        fn search_with_context_bridge(
            query: String,
            candidates: Vec<String>,
            aliases: Vec<String>,
            alias_counts: Vec<usize>,
            rects_x: Vec<f64>,
            rects_y: Vec<f64>,
            rects_width: Vec<f64>,
            rects_height: Vec<f64>,
            focused_index: Option<usize>,
        ) -> Vec<usize>;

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

#[expect(clippy::too_many_arguments, reason = "swift-bridge passes structs as one Vec per field")]
#[expect(clippy::needless_pass_by_value, reason = "swift-bridge passes owned values")]
fn search_with_context_bridge(
    query: String,
    candidates: Vec<String>,
    aliases: Vec<String>,
    alias_counts: Vec<usize>,
    rects_x: Vec<f64>,
    rects_y: Vec<f64>,
    rects_width: Vec<f64>,
    rects_height: Vec<f64>,
    focused_index: Option<usize>,
) -> Vec<usize> {
    let Some(rects) = rects(&rects_x, &rects_y, &rects_width, &rects_height) else {
        return Vec::new();
    };
    let alias_total = alias_counts.iter().try_fold(0_usize, |sum, &count| sum.checked_add(count));
    let columns_match = rects.len() == candidates.len() && alias_counts.len() == candidates.len();
    if !columns_match || alias_total != Some(aliases.len()) {
        return Vec::new();
    }
    let mut remaining_aliases = aliases.iter().map(String::as_str);
    let candidates: Vec<Candidate> = candidates
        .iter()
        .zip(alias_counts)
        .zip(rects)
        .map(|((text, count), rect)| Candidate { text, aliases: remaining_aliases.by_ref().take(count).collect(), rect })
        .collect();
    search(&query, &candidates, focused_index)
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
    fn search_keeps_aliases_whole_and_rejects_mismatched_columns() {
        let coords = || vec![0.0, 0.0];
        let search = |query: &str, aliases: &[&str], counts: Vec<usize>, x: Vec<f64>| {
            search_with_context_bridge(query.into(), strings(&["Full name", "Email"]), strings(aliases), counts, x, coords(), coords(), coords(), None)
        };
        let aliases = ["Home|Acme", "John"];
        assert_eq!(search("home|acme", &aliases, vec![1, 1], coords()), vec![0]);
        assert_eq!(search("john", &aliases, vec![1, 1], coords()), vec![1]);
        assert!(search("john", &aliases, vec![1, 0], coords()).is_empty());
        assert!(search("john", &aliases, vec![2], coords()).is_empty());
        assert!(search("john", &aliases, vec![1, 1], vec![0.0]).is_empty());
        assert!(search("john", &aliases, vec![usize::MAX, 3], coords()).is_empty());
    }

    #[test]
    fn search_without_focus_has_no_contextual_results() {
        let coords = || vec![0.0, 0.0];
        let search = |focused_index| {
            search_with_context_bridge("helm comment".into(), strings(&["Helm", "2 comments"]), Vec::new(), vec![0, 0], coords(), coords(), coords(), coords(), focused_index)
        };
        assert_eq!(search(Some(0)), vec![1]);
        assert!(search(None).is_empty());
    }

    #[test]
    fn spatial_navigation_rejects_mismatched_columns() {
        let nav = |x: Vec<f64>, current, direction| spatial_navigation_bridge(x, vec![0.0, 0.0], vec![50.0, 50.0], vec![50.0, 50.0], current, direction);
        assert_eq!(nav(vec![0.0, 100.0], Some(0), NavigationDirection::right), Some(1));
        assert_eq!(nav(vec![0.0, 100.0], None, NavigationDirection::right), Some(0));
        assert_eq!(nav(vec![0.0], Some(0), NavigationDirection::right), None);
    }

    #[test]
    fn place_labels_keeps_column_order_and_rejects_mismatched_columns() {
        let column = |value: f64| vec![value];
        let positions = place_labels_bridge(1000.0, 1000.0, column(100.0), column(200.0), column(20.0), column(10.0), column(40.0), column(16.0));
        assert_eq!(positions, vec![LabelPosition { x: 80.0, y: 192.0, is_default_position: true }]);
        assert!(place_labels_bridge(1000.0, 1000.0, column(100.0), column(200.0), column(20.0), column(10.0), column(40.0), Vec::new()).is_empty());
    }
}
