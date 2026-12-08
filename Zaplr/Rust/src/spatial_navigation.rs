//! Arrow-key navigation: the next element minimizes edge distance × e^(angle / 45°).

use crate::bridge::NavigationDirection;
use crate::geometry::Rect;

const ANGLE_MAX: f64 = 80.0;
const TOUCH_TOLERANCE: f64 = 0.1;

/// Without a valid `current`, starts from a corner.
/// Down/Right start top-left. Up/Left start bottom-right.
pub fn find_next_element(rects: &[Rect], current: Option<usize>, direction: NavigationDirection) -> Option<usize> {
    let Some(source) = current.and_then(|i| rects.get(i)) else {
        // Same row within 1px: order by x.
        let reading_order = |a: &&Rect, b: &&Rect| {
            if (a.y - b.y).abs() < 1.0 { a.x.total_cmp(&b.x) } else { a.y.total_cmp(&b.y) }
        };
        let start = match direction {
            NavigationDirection::down | NavigationDirection::right => rects.iter().enumerate().min_by(|a, b| reading_order(&a.1, &b.1)),
            NavigationDirection::up | NavigationDirection::left => rects.iter().enumerate().max_by(|a, b| reading_order(&a.1, &b.1)),
        };
        return start.map(|(i, _)| i);
    };

    // Touching rects all score 0. Ties go to the most aligned one.
    // Alignment: doubled center offset across the direction.
    // So a corner-touching cell never beats the direct neighbor.
    let center_offset = |rect: &Rect| match direction {
        NavigationDirection::left | NavigationDirection::right => ((rect.y + rect.max_y()) - (source.y + source.max_y())).abs(),
        NavigationDirection::up | NavigationDirection::down => ((rect.x + rect.max_x()) - (source.x + source.max_x())).abs(),
    };
    let mut best: Option<(usize, f64, f64)> = None;
    for (index, candidate) in rects.iter().enumerate().filter(|&(index, _)| Some(index) != current) {
        let angle = angle(source, candidate, direction);
        if angle > ANGLE_MAX {
            continue;
        }
        let score = source.distance(candidate) * (angle / 45.0).exp();
        let offset = center_offset(candidate);
        if best.is_none_or(|(_, best_score, best_offset)| score.total_cmp(&best_score).then(offset.total_cmp(&best_offset)).is_lt()) {
            best = Some((index, score, offset));
        }
    }
    best.map(|(index, _, _)| index)
}

/// Degrees between `direction` and the rects' closest-points line.
/// 0 is straight ahead or touching. 180 is behind.
fn angle(source: &Rect, dest: &Rect, direction: NavigationDirection) -> f64 {
    let gap = match direction {
        NavigationDirection::right => dest.x - source.max_x(),
        NavigationDirection::left => source.x - dest.max_x(),
        NavigationDirection::down => dest.y - source.max_y(),
        NavigationDirection::up => source.y - dest.max_y(),
    };
    if gap < -TOUCH_TOLERANCE {
        return 180.0;
    }
    if gap.abs() < TOUCH_TOLERANCE {
        return 0.0;
    }

    // Closest points: each rect's origin clamped into the other rect.
    let (x1, y1) = (dest.x.min(source.max_x()).max(source.x), dest.y.min(source.max_y()).max(source.y));
    let (x2, y2) = (source.x.min(dest.max_x()).max(dest.x), source.y.min(dest.max_y()).max(dest.y));
    // Keep these exact float steps. Symmetric neighbors tie; rounding picks the winner.
    let degrees = (y2 - y1).atan2(x2 - x1) * 180.0 / std::f64::consts::PI;
    let mut deviation = match direction {
        NavigationDirection::right => degrees,
        NavigationDirection::left => (degrees - 180.0).abs(),
        NavigationDirection::down => (degrees - 90.0).abs(),
        NavigationDirection::up => (degrees + 90.0).abs(),
    };
    deviation = deviation.rem_euclid(360.0);
    if deviation > 180.0 {
        deviation = 360.0 - deviation;
    }
    deviation
}

#[cfg(test)]
mod tests {
    use super::*;

    fn square(x: f64, y: f64) -> Rect {
        Rect::new(x, y, 50.0, 50.0)
    }

    #[test]
    fn moves_to_the_neighbor_in_each_direction() {
        let column = [square(0.0, 0.0), square(0.0, 100.0)];
        let row = [square(0.0, 0.0), square(100.0, 0.0)];
        assert_eq!(find_next_element(&column, Some(1), NavigationDirection::up), Some(0));
        assert_eq!(find_next_element(&column, Some(0), NavigationDirection::down), Some(1));
        assert_eq!(find_next_element(&row, Some(1), NavigationDirection::left), Some(0));
        assert_eq!(find_next_element(&row, Some(0), NavigationDirection::right), Some(1));
        assert_eq!(find_next_element(&row, Some(1), NavigationDirection::right), None);
    }

    #[test]
    fn prefers_aligned_over_closer_diagonal() {
        let rects = [square(0.0, 0.0), square(60.0, 100.0), square(200.0, 0.0)];
        assert_eq!(find_next_element(&rects, Some(0), NavigationDirection::right), Some(2));
    }

    #[test]
    fn touching_neighbor_has_zero_angle() {
        assert_eq!(angle(&square(0.0, 0.0), &square(50.0, 0.0), NavigationDirection::right), 0.0);
    }

    #[test]
    fn direct_touching_neighbor_beats_corner_touching_one() {
        let rects = [square(0.0, 50.0), square(50.0, 0.0), square(50.0, 50.0)];
        assert_eq!(find_next_element(&rects, Some(0), NavigationDirection::right), Some(2));
    }

    #[test]
    fn without_selection_tolerates_nan() {
        let rects = [square(f64::NAN, 0.0), square(0.0, 0.0)];
        assert!(find_next_element(&rects, None, NavigationDirection::right).is_some());
    }

    #[test]
    fn without_selection_starts_from_a_corner() {
        let rects = [square(100.0, 0.0), square(0.0, 0.5), square(0.0, 100.0), square(100.0, 100.0)];
        assert_eq!(find_next_element(&rects, None, NavigationDirection::right), Some(1));
        assert_eq!(find_next_element(&rects, None, NavigationDirection::up), Some(3));
        assert_eq!(find_next_element(&[], None, NavigationDirection::up), None);
    }
}
