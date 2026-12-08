//! Swift entry points. swift-bridge 0.1 cannot pass Vec<struct>.
//! Structs travel as one Vec per field.

use crate::geometry::Rect;
use crate::label_placement::{place_labels, LabelInput, LabelPosition};
use crate::search::search;
use crate::spatial_navigation::{find_next_element, Direction};

#[swift_bridge::bridge]
mod ffi {
    extern "Rust" {
        // `aliases[i]`: candidate i's aliases joined by "|", "" for none.
        fn search_with_context_bridge(
            query: String,
            candidates: Vec<String>,
            aliases: Vec<String>,
            rects_x: Vec<f64>,
            rects_y: Vec<f64>,
            rects_width: Vec<f64>,
            rects_height: Vec<f64>,
            focused_index: usize,
        ) -> Vec<u32>;

        // `current_index`: -1 for none. `direction`: 0 up, 1 down, 2 left, 3 right. Returns -1 when nothing fits.
        fn spatial_navigation_bridge(
            rects_x: Vec<f64>,
            rects_y: Vec<f64>,
            rects_width: Vec<f64>,
            rects_height: Vec<f64>,
            current_index: i32,
            direction: u8,
        ) -> i32;

        type LabelPosition;
        fn x(&self) -> f64;
        fn y(&self) -> f64;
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
fn search_with_context_bridge(
    query: String,
    candidates: Vec<String>,
    aliases: Vec<String>,
    rects_x: Vec<f64>,
    rects_y: Vec<f64>,
    rects_width: Vec<f64>,
    rects_height: Vec<f64>,
    focused_index: usize,
) -> Vec<u32> {
    let Some(rects) = rects(&rects_x, &rects_y, &rects_width, &rects_height) else {
        return Vec::new();
    };
    let candidates: Vec<&str> = candidates.iter().map(String::as_str).collect();
    let aliases: Vec<Vec<&str>> = aliases.iter().map(|joined| joined.split('|').filter(|_| !joined.is_empty()).collect()).collect();
    search(&query, &candidates, &aliases, &rects, focused_index).into_iter().filter_map(|index| u32::try_from(index).ok()).collect()
}

fn spatial_navigation_bridge(
    rects_x: Vec<f64>,
    rects_y: Vec<f64>,
    rects_width: Vec<f64>,
    rects_height: Vec<f64>,
    current_index: i32,
    direction: u8,
) -> i32 {
    let direction = match direction {
        0 => Direction::Up,
        1 => Direction::Down,
        2 => Direction::Left,
        3 => Direction::Right,
        _ => return -1,
    };
    let Some(rects) = rects(&rects_x, &rects_y, &rects_width, &rects_height) else {
        return -1;
    };
    let current = usize::try_from(current_index).ok();
    find_next_element(&rects, current, direction).and_then(|index| i32::try_from(index).ok()).unwrap_or(-1)
}

impl LabelPosition {
    // comply-ignore: id-length — coordinate name fixed by the Swift FFI
    fn x(&self) -> f64 {
        self.x
    }

    // comply-ignore: id-length — coordinate name fixed by the Swift FFI
    fn y(&self) -> f64 {
        self.y
    }

    fn is_default_position(&self) -> bool {
        self.is_default_position
    }
}

#[expect(clippy::too_many_arguments, reason = "swift-bridge passes structs as one Vec per field")]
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

    #[test]
    fn search_splits_aliases_and_rejects_mismatched_rects() {
        let candidates = vec!["Full name".to_string(), "Email".to_string()];
        let aliases = vec!["Acme|John Doe".to_string(), String::new()];
        let coords = || vec![0.0, 0.0];
        assert_eq!(search_with_context_bridge("john".into(), candidates.clone(), aliases.clone(), coords(), coords(), coords(), coords(), 0), vec![0]);
        assert!(search_with_context_bridge("john".into(), candidates, aliases, vec![0.0], coords(), coords(), coords(), 0).is_empty());
    }

    #[test]
    fn spatial_navigation_maps_direction_and_sentinels() {
        let nav = |x: Vec<f64>, current, direction| spatial_navigation_bridge(x, vec![0.0, 0.0], vec![50.0, 50.0], vec![50.0, 50.0], current, direction);
        assert_eq!(nav(vec![0.0, 100.0], 0, 3), 1);
        assert_eq!(nav(vec![0.0, 100.0], 1, 2), 0);
        assert_eq!(nav(vec![0.0, 100.0], -1, 3), 0);
        assert_eq!(nav(vec![0.0, 100.0], 0, 4), -1);
        assert_eq!(nav(vec![0.0], 0, 3), -1);
    }
}
