//! Greedy label placement: each label goes centered on its icon, else to the nearest
//! free vertical offset, using spatial grids for collision checks.

use crate::geometry::Rect;
use std::collections::HashMap;

const CELL_SIZE: f64 = 100.0;
const LABEL_MARGIN: f64 = 2.0;
const OFFSET_STEP: f64 = 5.0;
/// Offsets up to this distance count as "close" to the icon.
const OFFSET_CLOSE_MAX: f64 = 35.0;
const OFFSET_STEP_COUNT: i32 = 20; // 100px
/// A free spot farther than this loses to a closer spot that overlaps another icon.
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

    let mut positions: Vec<LabelPosition> = labels
        .iter()
        .map(|l| LabelPosition { x: l.anchor_x - l.label_width / 2.0, y: l.anchor_y - l.label_height / 2.0, is_default_position: true })
        .collect();
    // Placed in input order (the caller's rank order), so the first labels get the best spots.
    // Invalid labels keep their centered position and take no space.
    let order: Vec<usize> = (0..labels.len())
        .filter(|&i| {
            let l = &labels[i];
            l.anchor_x.is_finite()
                && l.anchor_y.is_finite()
                && l.icon_width.is_finite()
                && l.icon_width >= 0.0
                && l.icon_height.is_finite()
                && l.icon_height >= 0.0
                && is_positive(l.label_width)
                && is_positive(l.label_height)
        })
        .collect();

    let mut icon_grid = SpatialGrid::default();
    for &i in &order {
        let l = &labels[i];
        icon_grid.add(Rect::new(l.anchor_x - l.icon_width / 2.0, l.anchor_y - l.icon_height / 2.0, l.icon_width, l.icon_height));
    }

    let mut label_grid = SpatialGrid::default();
    for i in order {
        let l = &labels[i];
        let (x, centered_y) = (positions[i].x, positions[i].y);
        let rect_at = |y: f64| Rect::new(x, y, l.label_width, l.label_height);
        let in_screen_y = |y: f64| y >= 0.0 && y + l.label_height <= screen_height;
        let in_screen = x >= 0.0 && x + l.label_width <= screen_width && in_screen_y(centered_y);

        let position = if in_screen && !label_grid.collides(rect_at(centered_y), LABEL_MARGIN) {
            positions[i]
        } else {
            // None: unusable spot. Some(true): free of labels but over an icon.
            let probe = |y: f64| (in_screen_y(y) && !label_grid.collides(rect_at(y), LABEL_MARGIN)).then(|| icon_grid.collides(rect_at(y), 0.0));
            match vertical_offset(centered_y, probe) {
                Some(y) => LabelPosition { x, y, is_default_position: false },
                None => positions[i],
            }
        };

        let clamped = LabelPosition {
            x: position.x.max(0.0).min(screen_width - l.label_width),
            y: position.y.max(0.0).min(screen_height - l.label_height),
            ..position
        };
        positions[i] = clamped;
        label_grid.add(Rect::new(clamped.x, clamped.y, l.label_width, l.label_height));
    }
    positions
}

/// Scans up, then down, for the closest y where `probe` finds no label; spots clear of
/// icons win unless too far. None when every spot collides with a label.
fn vertical_offset(centered_y: f64, probe: impl Fn(f64) -> Option<bool>) -> Option<f64> {
    let offset = |step: i32| step as f64 * OFFSET_STEP;
    let close_step_max = (OFFSET_CLOSE_MAX / OFFSET_STEP) as i32;
    let mut free: Option<f64> = None;
    let mut over_icon: Option<(f64, f64)> = None; // (y, offset)

    for step in 1..=OFFSET_STEP_COUNT {
        let y = centered_y - offset(step);
        match probe(y) {
            Some(false) => {
                free = Some(y);
                break;
            }
            Some(true) if step <= close_step_max && over_icon.is_none() => over_icon = Some((y, offset(step))),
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
                Some(true) if over_icon.is_none() => over_icon = Some((y, offset(step))),
                _ => {}
            }
        }
    }

    match (free, over_icon) {
        (Some(free_y), Some((icon_y, icon_offset))) => {
            let free_distance = (free_y - centered_y).abs();
            let prefer_icon = free_distance > FREE_DISTANCE_MAX && (icon_offset <= OFFSET_CLOSE_MAX || icon_offset < free_distance);
            Some(if prefer_icon { icon_y } else { free_y })
        }
        (free, over_icon) => free.or(over_icon.map(|(y, _)| y)),
    }
}

#[derive(Default)]
struct SpatialGrid(HashMap<(i32, i32), Vec<Rect>>);

impl SpatialGrid {
    fn cells(rect: Rect) -> impl Iterator<Item = (i32, i32)> {
        let cell = |v: f64| (v / CELL_SIZE).floor() as i32;
        let (y_start, y_end) = (cell(rect.y), cell(rect.max_y()));
        (cell(rect.x)..=cell(rect.max_x())).flat_map(move |cx| (y_start..=y_end).map(move |cy| (cx, cy)))
    }

    fn add(&mut self, rect: Rect) {
        for cell in Self::cells(rect) {
            self.0.entry(cell).or_default().push(rect);
        }
    }

    fn collides(&self, rect: Rect, margin: f64) -> bool {
        let expanded = Rect::new(rect.x - margin, rect.y - margin, rect.width + margin * 2.0, rect.height + margin * 2.0);
        Self::cells(expanded).filter_map(|cell| self.0.get(&cell)).flatten().any(|placed| placed.intersects(&expanded))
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
        assert_eq!(positions[1], LabelPosition { x: 0.0, y: 472.0, is_default_position: false });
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
