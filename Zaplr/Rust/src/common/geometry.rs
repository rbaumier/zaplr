//! Shared geometry types and functions for spatial calculations

/// Rectangle with position and size (FFI-compatible, matches CGRect from Swift)
#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Rect {
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
}

impl Rect {
    pub fn new(x: f64, y: f64, width: f64, height: f64) -> Self {
        Self { x, y, width, height }
    }

    pub fn min_x(&self) -> f64 { self.x }
    pub fn max_x(&self) -> f64 { self.x + self.width }
    pub fn min_y(&self) -> f64 { self.y }
    pub fn max_y(&self) -> f64 { self.y + self.height }
    pub fn mid_x(&self) -> f64 { self.x + self.width / 2.0 }
    pub fn mid_y(&self) -> f64 { self.y + self.height / 2.0 }
    pub fn area(&self) -> f64 { self.width * self.height }

    pub fn intersects(&self, other: &Rect) -> bool {
        self.x < other.x + other.width
            && self.x + self.width > other.x
            && self.y < other.y + other.height
            && self.y + self.height > other.y
    }
}

/// Calculate AABB distance between two rectangles.
/// Returns 0 if rectangles intersect or touch.
pub fn aabb_distance(rect1: &Rect, rect2: &Rect) -> f64 {
    let dx = f64::max(0.0, f64::max(rect1.min_x() - rect2.max_x(), rect2.min_x() - rect1.max_x()));
    let dy = f64::max(0.0, f64::max(rect1.min_y() - rect2.max_y(), rect2.min_y() - rect1.max_y()));
    (dx * dx + dy * dy).sqrt()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_rect_methods() {
        let rect = Rect::new(10.0, 20.0, 100.0, 50.0);
        assert_eq!(rect.min_x(), 10.0);
        assert_eq!(rect.max_x(), 110.0);
        assert_eq!(rect.mid_x(), 60.0);
    }

    #[test]
    fn test_aabb_distance_overlapping() {
        let rect1 = Rect::new(0.0, 0.0, 100.0, 100.0);
        let rect2 = Rect::new(50.0, 50.0, 100.0, 100.0);
        assert_eq!(aabb_distance(&rect1, &rect2), 0.0);
    }

    #[test]
    fn test_aabb_distance_separated() {
        let rect1 = Rect::new(0.0, 0.0, 100.0, 100.0);
        let rect2 = Rect::new(200.0, 0.0, 100.0, 100.0);
        assert_eq!(aabb_distance(&rect1, &rect2), 100.0);
    }
}
