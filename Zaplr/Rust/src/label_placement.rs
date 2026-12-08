//! Greedy label placement. Each label goes centered on its icon.
//! Otherwise it takes the nearest free vertical offset.
//! Spatial grids speed up collision checks.

use crate::geometry::Rect;
use rustc_hash::FxHashMap;

const CELL_SIZE: f64 = 100.0;
const LABEL_MARGIN: f64 = 2.0;
const OFFSET_STEP: f64 = 5.0;
/// Offsets within this distance count as close to the icon.
const OFFSET_CLOSE_MAX: f64 = 35.0;
const OFFSET_STEP_COUNT: i32 = 20; // 100px
/// Beyond this, a closer spot over an icon wins.
const FREE_DISTANCE_MAX: f64 = 50.0;

#[derive(Debug, Clone, Copy)]
pub struct LabelInput {
    pub anchor_x: f64,
    pub anchor_y: f64,
    pub icon_width: f64,
    pub icon_height: f64,
    pub label_width: f64,
    pub label_height: f64,
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub struct LabelPosition {
    pub x: f64,
    pub y: f64,
    /// Centered on the icon (no arrow needed).
    pub is_default_position: bool,
}

/// One position per label, in input order. Empty when the screen size is not positive and finite.
pub fn place_labels(screen_width: f64, screen_height: f64, labels: &[LabelInput]) -> Vec<LabelPosition> {
    let is_positive = |v: f64| v.is_finite() && v > 0.0;
    if !is_positive(screen_width) || !is_positive(screen_height) {
        return Vec::new();
    }

    // Clamp x into the screen first. Probes then test the final x.
    // Never negative, even for an oversized label.
    let mut positions: Vec<LabelPosition> = labels
        .iter()
        .map(|l| LabelPosition {
            x: (l.anchor_x - l.label_width / 2.0).min(screen_width - l.label_width).max(0.0),
            y: l.anchor_y - l.label_height / 2.0,
            is_default_position: true,
        })
        .collect();
    // Input order is the caller's rank. Earlier labels get better spots.
    // Invalid labels keep their centered position and take no space.
    let is_size = |v: f64| v.is_finite() && v >= 0.0;
    let order: Vec<usize> = (0..labels.len())
        .filter(|&i| {
            let l = &labels[i];
            let has_anchor = l.anchor_x.is_finite() && l.anchor_y.is_finite();
            let has_icon = is_size(l.icon_width) && is_size(l.icon_height);
            let has_label = is_positive(l.label_width) && is_positive(l.label_height);
            has_anchor && has_icon && has_label
        })
        .collect();

    let screen = Rect::new(0.0, 0.0, screen_width, screen_height);
    let mut icon_grid = SpatialGrid::new(screen);
    for &i in &order {
        let l = &labels[i];
        icon_grid.add(Rect::new(l.anchor_x - l.icon_width / 2.0, l.anchor_y - l.icon_height / 2.0, l.icon_width, l.icon_height));
    }

    let mut label_grid = SpatialGrid::new(screen);
    for i in order {
        let l = &labels[i];
        let (x, centered_y) = (positions[i].x, positions[i].y);
        let rect_at = |y: f64| Rect::new(x, y, l.label_width, l.label_height);
        let in_screen_y = |y: f64| y >= 0.0 && y + l.label_height <= screen_height;

        let position = if in_screen_y(centered_y) && !label_grid.collides(rect_at(centered_y), LABEL_MARGIN) {
            positions[i]
        } else {
            // None: unusable spot. Some(true): free of labels but over an icon.
            let probe = |y: f64| (in_screen_y(y) && !label_grid.collides(rect_at(y), LABEL_MARGIN)).then(|| icon_grid.collides(rect_at(y), 0.0));
            match vertical_offset(centered_y, probe) {
                Some(y) => LabelPosition { x, y, is_default_position: false },
                None => positions[i],
            }
        };

        let clamped = LabelPosition { y: position.y.min(screen_height - l.label_height).max(0.0), ..position };
        positions[i] = clamped;
        label_grid.add(Rect::new(clamped.x, clamped.y, l.label_width, l.label_height));
    }
    positions
}

/// Scans up, then down, for the closest label-free y.
/// Icon-free spots win unless too far.
/// Over-icon spots count within `OFFSET_CLOSE_MAX` only.
/// None when no spot qualifies.
fn vertical_offset(centered_y: f64, probe: impl Fn(f64) -> Option<bool>) -> Option<f64> {
    let offset = |step: i32| f64::from(step) * OFFSET_STEP;
    let mut free: Option<f64> = None;
    let mut over_icon: Option<f64> = None;

    for step in 1..=OFFSET_STEP_COUNT {
        let y = centered_y - offset(step);
        match probe(y) {
            Some(false) => {
                free = Some(y);
                break;
            }
            Some(true) if offset(step) <= OFFSET_CLOSE_MAX && over_icon.is_none() => over_icon = Some(y),
            _ => {}
        }
    }

    if !free.is_some_and(|y| (y - centered_y).abs() <= OFFSET_CLOSE_MAX) {
        for step in 1..=OFFSET_STEP_COUNT {
            let y = centered_y + offset(step);
            match probe(y) {
                Some(false) if offset(step) < free.map_or(f64::MAX, |free_y| (free_y - centered_y).abs()) => {
                    free = Some(y);
                    break;
                }
                Some(true) if offset(step) <= OFFSET_CLOSE_MAX && over_icon.is_none() => over_icon = Some(y),
                _ => {}
            }
        }
    }

    match (free, over_icon) {
        (Some(free_y), Some(icon_y)) => Some(if (free_y - centered_y).abs() > FREE_DISTANCE_MAX { icon_y } else { free_y }),
        (free, over_icon) => free.or(over_icon),
    }
}

/// Rects bucketed by cell, clipped to `bounds` first.
/// A huge rect then costs at most the screen's cells.
struct SpatialGrid {
    bounds: Rect,
    cells: FxHashMap<(i32, i32), Vec<Rect>>,
}

impl SpatialGrid {
    fn new(bounds: Rect) -> Self {
        Self { bounds, cells: FxHashMap::default() }
    }

    fn cells(rect: Rect) -> impl Iterator<Item = (i32, i32)> {
        let cell = |v: f64| (v / CELL_SIZE).floor() as i32;
        let (y_start, y_end) = (cell(rect.y), cell(rect.max_y()));
        (cell(rect.x)..=cell(rect.max_x())).flat_map(move |cx| (y_start..=y_end).map(move |cy| (cx, cy)))
    }

    fn add(&mut self, rect: Rect) {
        let Some(rect) = rect.intersection(&self.bounds) else { return };
        for cell in Self::cells(rect) {
            self.cells.entry(cell).or_default().push(rect);
        }
    }

    fn collides(&self, rect: Rect, margin: f64) -> bool {
        let expanded = Rect::new(rect.x - margin, rect.y - margin, rect.width + margin * 2.0, rect.height + margin * 2.0);
        let Some(expanded) = expanded.intersection(&self.bounds) else { return false };
        Self::cells(expanded).filter_map(|cell| self.cells.get(&cell)).flatten().any(|placed| placed.intersects(&expanded))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn label(anchor_x: f64, anchor_y: f64) -> LabelInput {
        LabelInput { anchor_x, anchor_y, icon_width: 20.0, icon_height: 20.0, label_width: 40.0, label_height: 16.0 }
    }

    #[test]
    fn lone_label_is_centered_on_its_icon() {
        let positions = place_labels(1000.0, 1000.0, &[label(100.0, 100.0)]);
        assert_eq!(positions, vec![LabelPosition { x: 80.0, y: 92.0, is_default_position: true }]);
    }

    #[test]
    fn colliding_label_moves_vertically_without_overlap() {
        let labels = [label(100.0, 100.0), label(102.0, 100.0)];
        let positions = place_labels(1000.0, 1000.0, &labels);
        assert!(positions[0].is_default_position);
        assert!(!positions[1].is_default_position);
        assert_eq!(positions[1].x, 82.0);
        let rect = |p: &LabelPosition| Rect::new(p.x, p.y, 40.0, 16.0);
        assert!(!rect(&positions[0]).intersects(&rect(&positions[1])));
    }

    #[test]
    fn positions_follow_input_order_and_stay_on_screen() {
        let labels = [label(900.0, 5.0), label(10.0, 500.0)];
        let positions = place_labels(920.0, 1000.0, &labels);
        assert_eq!(positions[0], LabelPosition { x: 880.0, y: 17.0, is_default_position: false });
        assert_eq!(positions[1], LabelPosition { x: 0.0, y: 492.0, is_default_position: true });
    }

    #[test]
    fn labels_clamped_to_the_screen_edge_do_not_overlap() {
        let small_icon = |anchor_x, anchor_y| LabelInput { icon_width: 2.0, icon_height: 2.0, ..label(anchor_x, anchor_y) };
        let positions = place_labels(1000.0, 1000.0, &[small_icon(20.0, 78.0), small_icon(-25.0, 100.0)]);
        let rect = |p: &LabelPosition| Rect::new(p.x, p.y, 40.0, 16.0);
        assert!(!rect(&positions[0]).intersects(&rect(&positions[1])));
        assert!(!place_labels(1000.0, 1000.0, &[label(5.0, 100.0)])[0].x.is_sign_negative());
        assert!(place_labels(1000.0, 1000.0, &[label(5.0, 100.0)])[0].is_default_position);
    }

    #[test]
    fn huge_icons_cost_at_most_the_screen() {
        let huge = |size: f64| LabelInput { icon_width: size, icon_height: size, ..label(100.0, 100.0) };
        let positions = place_labels(1000.0, 1000.0, &[huge(1e9), huge(1e12), label(100.0, 100.0)]);
        assert_eq!(positions.len(), 3);
        assert!(positions[0].is_default_position);
    }

    #[test]
    fn over_icon_spots_count_within_the_close_range_both_ways() {
        let only_spot = |spot: f64| move |y: f64| (y == spot).then_some(true);
        assert_eq!(vertical_offset(100.0, only_spot(70.0)), Some(70.0));
        assert_eq!(vertical_offset(100.0, only_spot(130.0)), Some(130.0));
        assert_eq!(vertical_offset(100.0, only_spot(60.0)), None);
        assert_eq!(vertical_offset(100.0, only_spot(140.0)), None);
    }

    #[test]
    fn first_label_keeps_the_centered_spot_whatever_its_x() {
        let positions = place_labels(1000.0, 1000.0, &[label(102.0, 100.0), label(100.0, 100.0)]);
        assert!(positions[0].is_default_position);
        assert!(!positions[1].is_default_position);
    }

    #[test]
    fn invalid_screen_or_label_takes_no_space() {
        assert!(place_labels(0.0, 1000.0, &[label(0.0, 0.0)]).is_empty());
        let invalid = LabelInput { label_width: f64::NAN, ..label(100.0, 100.0) };
        let positions = place_labels(1000.0, 1000.0, &[invalid, label(100.0, 100.0)]);
        assert_eq!(positions.len(), 2);
        assert!(positions[1].is_default_position);
    }
}
