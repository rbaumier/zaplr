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

    pub fn max_x(&self) -> f64 {
        self.x + self.width
    }

    pub fn max_y(&self) -> f64 {
        self.y + self.height
    }

    pub fn intersects(&self, other: &Rect) -> bool {
        self.x < other.max_x() && self.max_x() > other.x && self.y < other.max_y() && self.max_y() > other.y
    }

    /// Overlap of both rects; None when it has no area.
    pub fn intersection(&self, other: &Rect) -> Option<Rect> {
        let (x, y) = (self.x.max(other.x), self.y.max(other.y));
        let (width, height) = (self.max_x().min(other.max_x()) - x, self.max_y().min(other.max_y()) - y);
        (width > 0.0 && height > 0.0).then(|| Rect::new(x, y, width, height))
    }

    /// Edge-to-edge distance; 0 when the rects touch or overlap.
    pub fn distance(&self, other: &Rect) -> f64 {
        let dx = (self.x - other.max_x()).max(other.x - self.max_x()).max(0.0);
        let dy = (self.y - other.max_y()).max(other.y - self.max_y()).max(0.0);
        (dx * dx + dy * dy).sqrt()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn intersection_is_the_overlap_or_none() {
        let a = Rect::new(0.0, 0.0, 10.0, 10.0);
        assert_eq!(a.intersection(&Rect::new(5.0, -5.0, 100.0, 10.0)), Some(Rect::new(5.0, 0.0, 5.0, 5.0)));
        assert_eq!(a.intersection(&Rect::new(10.0, 0.0, 10.0, 10.0)), None);
    }

    #[test]
    fn distance_is_zero_when_overlapping_and_edge_gap_otherwise() {
        let a = Rect::new(0.0, 0.0, 10.0, 10.0);
        assert_eq!(a.distance(&Rect::new(5.0, 5.0, 10.0, 10.0)), 0.0);
        assert_eq!(a.distance(&Rect::new(10.0, 0.0, 10.0, 10.0)), 0.0);
        assert_eq!(a.distance(&Rect::new(20.0, 0.0, 10.0, 10.0)), 10.0);
        assert!((a.distance(&Rect::new(30.0, 40.0, 10.0, 10.0)) - 36.06).abs() < 0.01);
    }
}
