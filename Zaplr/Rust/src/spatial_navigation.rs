//! Spatial navigation using AABB + Angle algorithm
//!
//! This module implements 2D spatial navigation for UI elements.
//! It uses axis-aligned bounding box (AABB) distance combined with
//! directional angle to find the best next element to navigate to.

use std::f64::consts::PI;

#[derive(Debug, Clone, Copy)]
pub struct Rect {
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
}

impl Rect {
    fn min_x(&self) -> f64 {
        self.x
    }

    fn max_x(&self) -> f64 {
        self.x + self.width
    }

    fn min_y(&self) -> f64 {
        self.y
    }

    fn max_y(&self) -> f64 {
        self.y + self.height
    }

    fn mid_x(&self) -> f64 {
        self.x + self.width / 2.0
    }

    fn mid_y(&self) -> f64 {
        self.y + self.height / 2.0
    }
}

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Direction {
    Up,
    Down,
    Left,
    Right,
}

/// Calculate AABB distance between two rectangles
/// Returns 0 if rectangles intersect or touch
fn aabb_distance(rect1: &Rect, rect2: &Rect) -> f64 {
    // Distance on X axis
    let dx = f64::max(
        0.0,
        f64::max(rect1.min_x() - rect2.max_x(), rect2.min_x() - rect1.max_x()),
    );

    // Distance on Y axis
    let dy = f64::max(
        0.0,
        f64::max(rect1.min_y() - rect2.max_y(), rect2.min_y() - rect1.max_y()),
    );

    // Euclidean distance
    (dx * dx + dy * dy).sqrt()
}

/// Find the closest points between two rectangles
fn closest_points(rect1: &Rect, rect2: &Rect) -> ((f64, f64), (f64, f64)) {
    // Clamp rect2's position to rect1's boundaries
    let x1 = f64::max(
        rect1.min_x(),
        f64::min(rect2.min_x(), rect1.max_x()),
    );
    let y1 = f64::max(
        rect1.min_y(),
        f64::min(rect2.min_y(), rect1.max_y()),
    );

    // Clamp rect1's position to rect2's boundaries
    let x2 = f64::max(
        rect2.min_x(),
        f64::min(rect1.min_x(), rect2.max_x()),
    );
    let y2 = f64::max(
        rect2.min_y(),
        f64::min(rect1.min_y(), rect2.max_y()),
    );

    ((x1, y1), (x2, y2))
}

/// Calculate angle between two rectangles relative to navigation direction
/// Returns angle in degrees (0° = perfectly aligned, 90° = perpendicular)
fn calculate_angle(source: &Rect, dest: &Rect, direction: Direction) -> f64 {
    const TOLERANCE: f64 = 0.1;

    // Check if element is in the correct direction and handle adjacent cases
    match direction {
        Direction::Right => {
            let is_to_right = dest.min_x() >= source.max_x() - TOLERANCE;
            if !is_to_right {
                return 180.0; // Wrong direction
            }
            let touch_dist = (source.max_x() - dest.min_x()).abs();
            if touch_dist < TOLERANCE {
                return 0.0; // Adjacent
            }
        }
        Direction::Left => {
            let is_to_left = dest.max_x() <= source.min_x() + TOLERANCE;
            if !is_to_left {
                return 180.0;
            }
            let touch_dist = (dest.max_x() - source.min_x()).abs();
            if touch_dist < TOLERANCE {
                return 0.0;
            }
        }
        Direction::Down => {
            let is_below = dest.min_y() >= source.max_y() - TOLERANCE;
            if !is_below {
                return 180.0;
            }
            let touch_dist = (source.max_y() - dest.min_y()).abs();
            if touch_dist < TOLERANCE {
                return 0.0;
            }
        }
        Direction::Up => {
            let is_above = dest.max_y() <= source.min_y() + TOLERANCE;
            if !is_above {
                return 180.0;
            }
            let touch_dist = (dest.max_y() - source.min_y()).abs();
            if touch_dist < TOLERANCE {
                return 0.0;
            }
        }
    }

    let ((x1, y1), (x2, y2)) = closest_points(source, dest);
    let dx = x2 - x1;
    let dy = y2 - y1;

    let angle_rad = dy.atan2(dx);
    let mut angle_deg = angle_rad * 180.0 / PI;

    // Normalize angle relative to direction
    match direction {
        Direction::Right => {
            // Keep as is (atan2 gives 0° for right)
        }
        Direction::Left => {
            angle_deg = (angle_deg - 180.0).abs();
        }
        Direction::Up => {
            angle_deg = (angle_deg + 90.0).abs();
        }
        Direction::Down => {
            angle_deg = (angle_deg - 90.0).abs();
        }
    }

    // Normalize to [0, 180]
    while angle_deg > 180.0 {
        angle_deg -= 360.0;
    }
    while angle_deg < 0.0 {
        angle_deg += 360.0;
    }
    if angle_deg > 180.0 {
        angle_deg = 360.0 - angle_deg;
    }

    angle_deg.abs()
}

/// Calculate angle penalty using exponential curve
/// e^(abs(angle) / 45)
fn angle_penalty(angle: f64) -> f64 {
    (angle.abs() / 45.0).exp()
}

/// Find the next element index using AABB + Angle algorithm
///
/// # Arguments
/// * `rects` - Bounding boxes of all elements
/// * `current_index` - Index of currently selected element (or None)
/// * `direction` - Navigation direction
///
/// # Returns
/// Index of best candidate, or None if no valid candidate found
pub fn find_next_element(
    rects: &[Rect],
    current_index: Option<usize>,
    direction: Direction,
) -> Option<usize> {
    if rects.is_empty() {
        return None;
    }

    // Handle case when nothing is selected yet
    let current_index = match current_index {
        Some(idx) if idx < rects.len() => idx,
        _ => {
            // Select starting element based on direction
            return match direction {
                Direction::Down | Direction::Right => {
                    // Find top-left element (smallest Y, then smallest X)
                    rects
                        .iter()
                        .enumerate()
                        .min_by(|(_, a), (_, b)| {
                            let y_diff = (a.y - b.y).abs();
                            if y_diff < 1.0 {
                                a.x.partial_cmp(&b.x).unwrap()
                            } else {
                                a.y.partial_cmp(&b.y).unwrap()
                            }
                        })
                        .map(|(idx, _)| idx)
                }
                Direction::Up | Direction::Left => {
                    // Find bottom-right element (largest Y, then largest X)
                    rects
                        .iter()
                        .enumerate()
                        .max_by(|(_, a), (_, b)| {
                            let y_diff = (a.y - b.y).abs();
                            if y_diff < 1.0 {
                                a.x.partial_cmp(&b.x).unwrap()
                            } else {
                                a.y.partial_cmp(&b.y).unwrap()
                            }
                        })
                        .map(|(idx, _)| idx)
                }
            };
        }
    };

    let source_rect = &rects[current_index];
    let mut best_score = f64::INFINITY;
    let mut best_index: Option<usize> = None;

    const ANGLE_THRESHOLD: f64 = 80.0;

    for (index, candidate_rect) in rects.iter().enumerate() {
        if index == current_index {
            continue;
        }

        let distance = aabb_distance(source_rect, candidate_rect);
        let angle = calculate_angle(source_rect, candidate_rect, direction);

        // Reject if angle > 80°
        if angle > ANGLE_THRESHOLD {
            continue;
        }

        let penalty = angle_penalty(angle);
        let score = distance * penalty;

        if score < best_score {
            best_score = score;
            best_index = Some(index);
        }
    }

    best_index
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_aabb_distance() {
        let rect1 = Rect {
            x: 0.0,
            y: 0.0,
            width: 10.0,
            height: 10.0,
        };
        let rect2 = Rect {
            x: 20.0,
            y: 0.0,
            width: 10.0,
            height: 10.0,
        };

        assert_eq!(aabb_distance(&rect1, &rect2), 10.0);
    }

    #[test]
    fn test_adjacent_elements() {
        let rect1 = Rect {
            x: 0.0,
            y: 0.0,
            width: 10.0,
            height: 10.0,
        };
        let rect2 = Rect {
            x: 10.0,
            y: 0.0,
            width: 10.0,
            height: 10.0,
        };

        // Adjacent elements should have angle = 0 when navigating right
        let angle = calculate_angle(&rect1, &rect2, Direction::Right);
        assert_eq!(angle, 0.0);
    }
}
