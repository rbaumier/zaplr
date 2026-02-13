//! Label placement algorithm for UI element overlays
//!
//! This module implements a greedy label placement algorithm that positions text labels
//! near UI elements while avoiding collisions. It uses a spatial grid for O(1) collision
//! detection and supports custom positioning strategies.
//!
//! # Algorithm
//!
//! The placement algorithm follows these steps:
//! 1. Sort labels by priority (smaller elements first for better packing)
//! 2. For each label, try candidate positions in order of preference
//! 3. Use spatial grid to check for collisions with previously placed labels
//! 4. Select first non-colliding position, or use default if all collide
//!
//! # Performance
//!
//! - Collision detection: O(1) using spatial grid
//! - Overall complexity: O(n * k) where n = labels, k = candidate positions (typically 8)
//! - Typical performance: <1ms for 50-100 labels
//!
//! # Examples
//!
//! ## Basic usage
//!
//! ```ignore
//! use zaplr_ax::label_placement::{LabelPlacer, LabelInput};
//!
//! // Create placer for 1920x1080 screen
//! let mut placer = LabelPlacer::new(1920.0, 1080.0);
//!
//! // Add labels for UI elements
//! placer.add_label(LabelInput {
//!     anchor_x: 100.0,      // Element center X
//!     anchor_y: 200.0,      // Element center Y
//!     icon_width: 24.0,     // Icon size
//!     icon_height: 24.0,
//!     label_width: 60.0,    // Label size
//!     label_height: 20.0,
//!     text: "Button".to_string(),
//! });
//!
//! // Compute optimal positions
//! let positions = placer.compute_positions();
//! for pos in positions {
//!     println!("Label at ({}, {})", pos.x, pos.y);
//! }
//! ```
//!
//! ## FFI usage (from Swift)
//!
//! ```ignore
//! use zaplr_ax::label_placement::*;
//!
//! // Create placer
//! let placer = zaplr_label_placer_create(1920.0, 1080.0);
//!
//! // Add labels (repeat for each element)
//! zaplr_label_placer_add(placer, label_input);
//!
//! // Compute positions
//! let mut count = 0;
//! let positions = zaplr_label_placer_compute(placer, &mut count);
//!
//! // Use positions...
//!
//! // Cleanup
//! zaplr_label_positions_free(positions, count);
//! zaplr_label_placer_free(placer);
//! ```

use std::collections::HashMap;
use crate::common::{Rect, rust_log};

const GRID_CELL_SIZE: f64 = 100.0;
const COLLISION_MARGIN: f64 = 2.0;

/// Spatial grid for fast collision detection
struct SpatialGrid {
    grid: HashMap<(i32, i32), Vec<Rect>>,
    cell_size: f64,
}

impl SpatialGrid {
    fn new(cell_size: f64) -> Self {
        Self {
            grid: HashMap::new(),
            cell_size,
        }
    }

    fn add(&mut self, rect: Rect) {
        let x_start = (rect.x / self.cell_size).floor() as i32;
        let x_end = ((rect.x + rect.width) / self.cell_size).floor() as i32;
        let y_start = (rect.y / self.cell_size).floor() as i32;
        let y_end = ((rect.y + rect.height) / self.cell_size).floor() as i32;

        for cx in x_start..=x_end {
            for cy in y_start..=y_end {
                self.grid.entry((cx, cy)).or_default().push(rect);
            }
        }
    }

    fn has_collision(&self, rect: Rect, margin: f64) -> bool {
        let expanded = Rect::new(
            rect.x - margin,
            rect.y - margin,
            rect.width + (margin * 2.0),
            rect.height + (margin * 2.0),
        );

        let x_start = (expanded.x / self.cell_size).floor() as i32;
        let x_end = ((expanded.x + expanded.width) / self.cell_size).floor() as i32;
        let y_start = (expanded.y / self.cell_size).floor() as i32;
        let y_end = ((expanded.y + expanded.height) / self.cell_size).floor() as i32;

        for cx in x_start..=x_end {
            for cy in y_start..=y_end {
                if let Some(rects) = self.grid.get(&(cx, cy)) {
                    for existing_rect in rects {
                        if existing_rect.intersects(&expanded) {
                            return true;
                        }
                    }
                }
            }
        }
        false
    }
}

#[derive(Debug, Clone)]
pub struct LabelInput {
    pub anchor_x: f64,      // Icon center X
    pub anchor_y: f64,      // Icon center Y
    pub icon_width: f64,    // Icon width (for collision)
    pub icon_height: f64,   // Icon height (for collision)
    pub label_width: f64,   // Label width
    pub label_height: f64,  // Label height
    pub text: String,
}

#[derive(Debug, Clone, Copy)]
pub struct LabelPosition {
    pub x: f64,
    pub y: f64,
    pub is_default_position: bool,  // true if the label is centered on the icon
}

/// Parameters shared across vertical search phases
struct VerticalSearchCtx<'a> {
    label: &'a LabelInput,
    centered_x: f64,
    centered_y: f64,
    screen_height: f64,
    label_grid: &'a SpatialGrid,
    icon_grid: &'a SpatialGrid,
    collision_margin: f64,
    vertical_step: f64,
}

impl VerticalSearchCtx<'_> {
    fn in_bounds(&self, test_y: f64) -> bool {
        test_y >= 0.0 && test_y + self.label.label_height <= self.screen_height
    }

    fn test_rect(&self, test_y: f64) -> Rect {
        Rect::new(self.centered_x, test_y, self.label.label_width, self.label.label_height)
    }

    fn pos_at(&self, test_y: f64) -> LabelPosition {
        LabelPosition { x: self.centered_x, y: test_y, is_default_position: false }
    }
}

pub struct LabelPlacer {
    labels: Vec<(LabelInput, usize)>, // (label, original_index)
    screen_width: f64,
    screen_height: f64,
}

impl LabelPlacer {
    pub fn new(screen_width: f64, screen_height: f64) -> Self {
        Self {
            labels: Vec::new(),
            screen_width,
            screen_height,
        }
    }

    pub fn add_label(&mut self, label: LabelInput) {
        let index = self.labels.len();
        self.labels.push((label, index));
    }

    /// Validate and filter invalid labels
    fn retain_valid_labels(&mut self) -> usize {
        let original_count = self.labels.len();

        self.labels.retain(|(label, _)| {
            let mut is_valid = true;

            if label.anchor_x.is_nan() || label.anchor_x.is_infinite() {
                rust_log(&format!("❌ SKIP: Label '{}' - invalid anchor_x: {}", label.text, label.anchor_x));
                is_valid = false;
            }
            if label.anchor_y.is_nan() || label.anchor_y.is_infinite() {
                rust_log(&format!("❌ SKIP: Label '{}' - invalid anchor_y: {}", label.text, label.anchor_y));
                is_valid = false;
            }
            if label.label_width.is_nan() || label.label_width.is_infinite() || label.label_width <= 0.0 {
                rust_log(&format!("❌ SKIP: Label '{}' - invalid label_width: {}", label.text, label.label_width));
                is_valid = false;
            }
            if label.label_height.is_nan() || label.label_height.is_infinite() || label.label_height <= 0.0 {
                rust_log(&format!("❌ SKIP: Label '{}' - invalid label_height: {}", label.text, label.label_height));
                is_valid = false;
            }

            is_valid
        });

        rust_log(&format!("✅ Validated: {}/{} labels valid", self.labels.len(), original_count));
        original_count - self.labels.len()
    }

    /// Sort labels by position (left to right, top to bottom)
    fn sort_labels_by_position(&mut self) {
        rust_log("🔄 Starting sort...");

        self.labels.sort_by(|a, b| {
            let (label_a, _) = a;
            let (label_b, _) = b;

            // Lexicographic ordering: compare X, then Y
            match label_a.anchor_x.partial_cmp(&label_b.anchor_x) {
                Some(std::cmp::Ordering::Equal) | None => {
                    label_a.anchor_y.partial_cmp(&label_b.anchor_y).unwrap_or(std::cmp::Ordering::Equal)
                }
                Some(ordering) => ordering
            }
        });

        rust_log(&format!("✅ Sorted {} labels", self.labels.len()));
    }

    /// Search upward in close range, returning best no-icon and with-icon positions
    fn search_upward_close(
        ctx: &VerticalSearchCtx,
        max_offset_close: f64,
    ) -> (Option<LabelPosition>, Option<(LabelPosition, f64)>) {
        let mut found_no_icon = None;
        let mut found_with_icon = None;

        for i in 1..=((max_offset_close / ctx.vertical_step) as i32) {
            let offset = (i as f64) * ctx.vertical_step;
            let test_y = ctx.centered_y - offset;

            if ctx.in_bounds(test_y) {
                let test_rect = ctx.test_rect(test_y);

                if !ctx.label_grid.has_collision(test_rect, ctx.collision_margin) {
                    if !ctx.icon_grid.has_collision(test_rect, 0.0) {
                        found_no_icon = Some(ctx.pos_at(test_y));
                        rust_log(&format!("    ✅ Vertical offset up: -{:.1}px → ({:.1}, {:.1}) [no icon]", offset, ctx.centered_x, test_y));
                        break;
                    } else if found_with_icon.is_none() {
                        found_with_icon = Some((ctx.pos_at(test_y), offset));
                    }
                }
            }
        }

        (found_no_icon, found_with_icon)
    }

    /// Search upward in extended range (beyond close range up to max_offset)
    fn search_upward_extended(
        ctx: &VerticalSearchCtx,
        max_offset_close: f64,
        max_offset: f64,
    ) -> Option<LabelPosition> {
        for i in ((max_offset_close / ctx.vertical_step) as i32 + 1)..=((max_offset / ctx.vertical_step) as i32) {
            let offset = (i as f64) * ctx.vertical_step;
            let test_y = ctx.centered_y - offset;

            if ctx.in_bounds(test_y) {
                let test_rect = ctx.test_rect(test_y);

                if !ctx.label_grid.has_collision(test_rect, ctx.collision_margin) && !ctx.icon_grid.has_collision(test_rect, 0.0) {
                    return Some(ctx.pos_at(test_y));
                }
            }
        }
        None
    }

    /// Search downward, returning best no-icon and with-icon positions
    fn search_downward(
        ctx: &VerticalSearchCtx,
        max_offset: f64,
        current_best_no_icon: &Option<LabelPosition>,
    ) -> (Option<LabelPosition>, Option<(LabelPosition, f64)>) {
        let mut found_no_icon = None;
        let mut found_with_icon = None;

        for i in 1..=((max_offset / ctx.vertical_step) as i32) {
            let offset = (i as f64) * ctx.vertical_step;
            let test_y = ctx.centered_y + offset;

            if ctx.in_bounds(test_y) {
                let test_rect = ctx.test_rect(test_y);

                if !ctx.label_grid.has_collision(test_rect, ctx.collision_margin) {
                    if !ctx.icon_grid.has_collision(test_rect, 0.0) {
                        let current_best_dist = match current_best_no_icon {
                            Some(pos) => (pos.y - ctx.centered_y).abs(),
                            None => f64::MAX
                        };

                        if offset < current_best_dist {
                            found_no_icon = Some(ctx.pos_at(test_y));
                            break;
                        }
                    } else if found_with_icon.is_none() {
                        found_with_icon = Some((ctx.pos_at(test_y), offset));
                    }
                }
            }
        }

        (found_no_icon, found_with_icon)
    }

    /// Find best vertical offset position for a label
    fn find_best_vertical_position(
        &self,
        label: &LabelInput,
        centered_x: f64,
        centered_y: f64,
        label_grid: &SpatialGrid,
        icon_grid: &SpatialGrid,
        collision_margin: f64,
    ) -> LabelPosition {
        let max_offset_close = 35.0;
        let max_offset = 100.0;
        let max_acceptable_distance = 50.0;

        let ctx = VerticalSearchCtx {
            label, centered_x, centered_y,
            screen_height: self.screen_height,
            label_grid, icon_grid, collision_margin,
            vertical_step: 5.0,
        };

        // Phase 1: Search upward (close range)
        let (mut found_no_icon, mut found_with_icon) = Self::search_upward_close(&ctx, max_offset_close);

        // Phase 2: Search upward (extended range)
        if found_no_icon.is_none() {
            found_no_icon = Self::search_upward_extended(&ctx, max_offset_close, max_offset);
        }

        // Phase 3: Search downward if no good close position found
        let has_good_close_position = matches!(&found_no_icon, Some(pos) if (pos.y - centered_y).abs() <= max_offset_close);

        if !has_good_close_position {
            let (down_no_icon, down_with_icon) = Self::search_downward(&ctx, max_offset, &found_no_icon);
            if down_no_icon.is_some() {
                found_no_icon = down_no_icon;
            }
            if found_with_icon.is_none() {
                found_with_icon = down_with_icon;
            }
        }

        // Choose best position
        match (found_no_icon, found_with_icon) {
            (Some(pos_no_icon), Some((pos_with_icon, offset_with_icon))) => {
                let dist_no_icon = (pos_no_icon.y - centered_y).abs();

                if dist_no_icon <= max_acceptable_distance {
                    pos_no_icon
                } else if offset_with_icon <= max_offset_close || offset_with_icon < dist_no_icon {
                    pos_with_icon
                } else {
                    pos_no_icon
                }
            }
            (Some(pos), None) => pos,
            (None, Some((pos, _))) => pos,
            (None, None) => {
                rust_log("    ⚠️  FALLBACK: using centered position despite collision");
                LabelPosition { x: centered_x, y: centered_y, is_default_position: true }
            }
        }
    }

    pub fn compute_positions(&mut self) -> Vec<LabelPosition> {
        #[cfg(feature = "debug-logging")]
        { let _ = std::fs::write("/tmp/zaplr-label-placement.log", ""); }

        rust_log(&format!("🦀 [Rust LabelPlacer] Starting optimized algorithm for {} labels", self.labels.len()));

        self.retain_valid_labels();
        self.sort_labels_by_position();

        rust_log("🔄 Creating spatial grids...");
        let mut label_grid = SpatialGrid::new(GRID_CELL_SIZE);
        let mut icon_grid = SpatialGrid::new(GRID_CELL_SIZE);

        for (label, _) in &self.labels {
            let icon_rect = Rect::new(
                label.anchor_x - label.icon_width / 2.0,
                label.anchor_y - label.icon_height / 2.0,
                label.icon_width,
                label.icon_height,
            );
            icon_grid.add(icon_rect);
        }

        rust_log(&format!("✅ Populated icon_grid for {} labels", self.labels.len()));

        let mut positions = vec![LabelPosition { x: 0.0, y: 0.0, is_default_position: false }; self.labels.len()];
        let collision_margin = COLLISION_MARGIN;

        for (label, original_index) in &self.labels {
            let centered_x = label.anchor_x - label.label_width / 2.0;
            let centered_y = label.anchor_y - label.label_height / 2.0;

            let test_rect = Rect::new(
                centered_x,
                centered_y,
                label.label_width,
                label.label_height,
            );

            let has_collision = label_grid.has_collision(test_rect, collision_margin);
            let in_bounds = centered_x >= 0.0 && centered_x + label.label_width <= self.screen_width &&
                           centered_y >= 0.0 && centered_y + label.label_height <= self.screen_height;

            let final_position = if !has_collision && in_bounds {
                rust_log(&format!("    ✅ Centered on icon: no collision at ({:.1}, {:.1})", centered_x, centered_y));
                LabelPosition { x: centered_x, y: centered_y, is_default_position: true }
            } else {
                self.find_best_vertical_position(label, centered_x, centered_y, &label_grid, &icon_grid, collision_margin)
            };

            // Clamp to screen bounds
            let mut clamped_position = final_position;
            clamped_position.x = clamped_position.x.max(0.0).min(self.screen_width - label.label_width);
            clamped_position.y = clamped_position.y.max(0.0).min(self.screen_height - label.label_height);

            positions[*original_index] = clamped_position;

            let label_rect = Rect::new(
                clamped_position.x,
                clamped_position.y,
                label.label_width,
                label.label_height,
            );
            label_grid.add(label_rect);
        }

        rust_log(&format!("🦀 [Summary] Placed {} labels", self.labels.len()));

        positions
    }
}
