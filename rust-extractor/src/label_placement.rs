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
use std::fs::OpenOptions;
use std::io::Write;

/// Write log to file
fn log_to_file(msg: &str) {
    let log_path = "/tmp/zaplr-label-placement.log";
    if let Ok(mut file) = OpenOptions::new()
        .create(true)
        .append(true)
        .open(log_path)
    {
        let _ = writeln!(file, "{}", msg);
    }
}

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
        for cell_key in self.cells_intersecting(&rect) {
            self.grid.entry(cell_key).or_insert_with(Vec::new).push(rect);
        }
    }

    fn has_collision(&self, rect: Rect, margin: f64) -> bool {
        // Expand rect with margin
        let expanded = Rect {
            x: rect.x - margin,
            y: rect.y - margin,
            width: rect.width + (margin * 2.0),
            height: rect.height + (margin * 2.0),
        };

        for cell_key in self.cells_intersecting(&expanded) {
            if let Some(rects) = self.grid.get(&cell_key) {
                for existing_rect in rects {
                    if existing_rect.intersects(&expanded) {
                        return true;
                    }
                }
            }
        }
        false
    }

    fn has_collision_except(&self, rect: Rect, except_rect: Rect) -> bool {
        // Check collision with all rects except the specified one
        for cell_key in self.cells_intersecting(&rect) {
            if let Some(rects) = self.grid.get(&cell_key) {
                for existing_rect in rects {
                    if existing_rect != &except_rect && existing_rect.intersects(&rect) {
                        return true;
                    }
                }
            }
        }
        false
    }

    fn cells_intersecting(&self, rect: &Rect) -> Vec<(i32, i32)> {
        let min_cell_x = (rect.x / self.cell_size).floor() as i32;
        let max_cell_x = ((rect.x + rect.width) / self.cell_size).floor() as i32;
        let min_cell_y = (rect.y / self.cell_size).floor() as i32;
        let max_cell_y = ((rect.y + rect.height) / self.cell_size).floor() as i32;

        let mut cells = Vec::new();
        for x in min_cell_x..=max_cell_x {
            for y in min_cell_y..=max_cell_y {
                cells.push((x, y));
            }
        }
        cells
    }
}

#[derive(Debug, Clone, Copy, PartialEq)]
struct Rect {
    x: f64,
    y: f64,
    width: f64,
    height: f64,
}

impl Rect {
    fn intersects(&self, other: &Rect) -> bool {
        self.x < other.x + other.width
            && self.x + self.width > other.x
            && self.y < other.y + other.height
            && self.y + self.height > other.y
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
    pub is_default_position: bool,  // true si le label est au centre de l'icône
}

#[derive(Debug, Clone, Copy)]
enum Direction {
    North,
    NorthEast,
    East,
    SouthEast,
    South,
    SouthWest,
    West,
    NorthWest,
}

impl Direction {
    fn all() -> Vec<Direction> {
        vec![
            Direction::East,      // Best: 100 (position par défaut - à droite, centré verticalement)
            Direction::North,     // 90
            Direction::NorthEast, // 85
            Direction::South,     // 80
            Direction::SouthEast, // 70
            Direction::NorthWest, // 60
            Direction::West,      // 50
            Direction::SouthWest, // 40
        ]
    }

    fn position_bonus(&self) -> f64 {
        match self {
            Direction::East => 100.0,       // Position par défaut préférée (à droite, centré verticalement)
            Direction::North => 90.0,
            Direction::NorthEast => 85.0,
            Direction::South => 80.0,
            Direction::SouthEast => 70.0,
            Direction::NorthWest => 60.0,
            Direction::West => 50.0,
            Direction::SouthWest => 40.0,
        }
    }

    fn name(&self) -> &str {
        match self {
            Direction::North => "North",
            Direction::NorthEast => "NorthEast",
            Direction::East => "East",
            Direction::SouthEast => "SouthEast",
            Direction::South => "South",
            Direction::SouthWest => "SouthWest",
            Direction::West => "West",
            Direction::NorthWest => "NorthWest",
        }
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

    pub fn compute_positions(&mut self) -> Vec<LabelPosition> {
        // Clear log file at start
        let _ = std::fs::write("/tmp/zaplr-label-placement.log", "");

        log_to_file(&format!("🦀 [Rust LabelPlacer] Starting OPTIMIZED GREEDY algorithm for {} labels", self.labels.len()));

        // STEP 1: Validate and filter invalid labels - NO PANIC
        let original_count = self.labels.len();
        self.labels.retain(|(label, _)| {
            let mut is_valid = true;

            if label.anchor_x.is_nan() || label.anchor_x.is_infinite() {
                log_to_file(&format!("❌ SKIP: Label '{}' - invalid anchor_x: {}", label.text, label.anchor_x));
                is_valid = false;
            }
            if label.anchor_y.is_nan() || label.anchor_y.is_infinite() {
                log_to_file(&format!("❌ SKIP: Label '{}' - invalid anchor_y: {}", label.text, label.anchor_y));
                is_valid = false;
            }
            if label.label_width.is_nan() || label.label_width.is_infinite() || label.label_width <= 0.0 {
                log_to_file(&format!("❌ SKIP: Label '{}' - invalid label_width: {}", label.text, label.label_width));
                is_valid = false;
            }
            if label.label_height.is_nan() || label.label_height.is_infinite() || label.label_height <= 0.0 {
                log_to_file(&format!("❌ SKIP: Label '{}' - invalid label_height: {}", label.text, label.label_height));
                is_valid = false;
            }

            is_valid
        });

        log_to_file(&format!("✅ Validated: {}/{} labels valid", self.labels.len(), original_count));

        // STEP 2: Sort icons by position (left to right, top to bottom)
        log_to_file("🔄 Starting sort...");

        // Use a counter to track sort progress
        use std::sync::atomic::{AtomicUsize, Ordering as AtomicOrdering};
        static SORT_COUNTER: AtomicUsize = AtomicUsize::new(0);
        SORT_COUNTER.store(0, AtomicOrdering::Relaxed);

        // IMPORTANT: Comparison must be transitive for sort_by to work correctly
        // Using lexicographic ordering: X first, then Y (no threshold to maintain transitivity)
        self.labels.sort_by(|a, b| {
            let (label_a, _) = a;
            let (label_b, _) = b;

            // Lexicographic ordering: compare X, then Y
            match label_a.anchor_x.partial_cmp(&label_b.anchor_x) {
                Some(std::cmp::Ordering::Equal) | None => {
                    // X equal or NaN: compare by Y
                    label_a.anchor_y.partial_cmp(&label_b.anchor_y).unwrap_or(std::cmp::Ordering::Equal)
                }
                Some(ordering) => ordering
            }
        });

        let final_count = SORT_COUNTER.load(AtomicOrdering::Relaxed);
        log_to_file(&format!("  Total sort comparisons: {}", final_count));

        log_to_file(&format!("✅ Sorted {} labels by position (left to right, top to bottom)", self.labels.len()));

        // Initialize spatial grids for labels and icons
        log_to_file("🔄 Creating spatial grids...");
        let mut label_grid = SpatialGrid::new(100.0);
        let mut icon_grid = SpatialGrid::new(100.0);
        log_to_file("✅ Spatial grids created");

        // Store all icon rectangles and populate icon spatial grid
        log_to_file("🔄 Creating icon_rects and populating icon_grid...");
        let icon_rects: Vec<Rect> = self.labels.iter().enumerate().map(|(idx, (label, _))| {
            let icon_rect = Rect {
                x: label.anchor_x - label.icon_width / 2.0,
                y: label.anchor_y - label.icon_height / 2.0,
                width: label.icon_width,
                height: label.icon_height,
            };
            icon_grid.add(icon_rect);
            icon_rect
        }).collect();
        log_to_file(&format!("✅ Created {} icon_rects and populated icon_grid", icon_rects.len()));

        // STEP 2: Greedy placement
        let mut positions = vec![LabelPosition { x: 0.0, y: 0.0, is_default_position: false }; self.labels.len()];
        let padding = 8.0; // Fixed padding as specified
        let c1 = 0.5; // Distance penalty coefficient
        let collision_margin = 2.0; // Espacement vertical de 2px entre labels

        for (sorted_index, (label, original_index)) in self.labels.iter().enumerate() {
            let icon_rect = Rect {
                x: label.anchor_x - label.icon_width / 2.0,
                y: label.anchor_y - label.icon_height / 2.0,
                width: label.icon_width,
                height: label.icon_height,
            };

            // Helper function: check if test_rect overlaps OTHER icons (not current one)
            // OPTIMIZATION: Use spatial grid O(1) lookup instead of O(n) linear search
            let overlaps_other_icon = |test_rect: &Rect| -> bool {
                icon_grid.has_collision_except(*test_rect, icon_rect)
            };

            log_to_file(&format!("  Label #{} '{}': icon at ({:.1}, {:.1})",
                sorted_index, label.text, label.anchor_x, label.anchor_y));

            // STEP 1: Position par défaut = centre de l'icône
            let centered_x = label.anchor_x - label.label_width / 2.0;  // Centré horizontalement
            let centered_y = label.anchor_y - label.label_height / 2.0;  // Centré verticalement

            // STEP 2: Vérifier collision avec position centrée
            let test_rect = Rect {
                x: centered_x,
                y: centered_y,
                width: label.label_width,
                height: label.label_height,
            };

            let has_label_collision = label_grid.has_collision(test_rect, collision_margin);
            let in_bounds = centered_x >= 0.0
                && centered_x + label.label_width <= self.screen_width
                && centered_y >= 0.0
                && centered_y + label.label_height <= self.screen_height;

            let final_position = if !has_label_collision && in_bounds {
                // Position centrée fonctionne ! Pas besoin de flèche
                log_to_file(&format!("    ✅ Centré sur icône: pas de collision at ({:.1}, {:.1})", centered_x, centered_y));
                LabelPosition { x: centered_x, y: centered_y, is_default_position: true }
            } else {
                // STEP 3: Chercher décalage vertical minimal
                log_to_file(&format!("    ⚠️  Collision détectée, recherche décalage vertical..."));

                let mut found_no_icon = None;  // Meilleure position (sans icône)
                let mut found_with_icon = None; // Position de secours (avec icône)
                let vertical_step = 5.0;  // Incrément de 5px
                let max_offset_close = 35.0;  // Acceptable avec icône jusqu'à 35px
                let max_offset = 100.0;   // Maximum 100px de décalage

                // Phase 1: Chercher vers le haut jusqu'à 35px (accepter icône si trouvé)
                for i in 1..=((max_offset_close / vertical_step) as i32) {
                    let offset = (i as f64) * vertical_step;
                    let test_y_up = centered_y - offset;

                    if test_y_up >= 0.0 && test_y_up + label.label_height <= self.screen_height {
                        let test_rect_up = Rect {
                            x: centered_x,
                            y: test_y_up,
                            width: label.label_width,
                            height: label.label_height,
                        };
                        if !label_grid.has_collision(test_rect_up, collision_margin) {
                            let overlaps_icon = overlaps_other_icon(&test_rect_up);
                            if !overlaps_icon {
                                // Parfait ! Pas de collision avec labels ni icônes
                                found_no_icon = Some(LabelPosition { x: centered_x, y: test_y_up, is_default_position: false });
                                log_to_file(&format!("    ✅ Décalage vertical haut: -{:.1}px → ({:.1}, {:.1}) [pas d'icône]", offset, centered_x, test_y_up));
                                break;
                            } else if found_with_icon.is_none() {
                                // Mémoriser comme fallback mais continuer à chercher
                                found_with_icon = Some((LabelPosition { x: centered_x, y: test_y_up, is_default_position: false }, offset));
                                log_to_file(&format!("    ⚠️  Décalage vertical haut: -{:.1}px → ({:.1}, {:.1}) [sur icône, mémorisé, continue]", offset, centered_x, test_y_up));
                                // Continue à chercher une meilleure position sans icône
                            }
                        }
                    }
                }

                // Phase 2: Si rien trouvé sans icône, chercher plus loin vers le haut
                if found_no_icon.is_none() {
                    for i in ((max_offset_close / vertical_step) as i32 + 1)..=((max_offset / vertical_step) as i32) {
                        let offset = (i as f64) * vertical_step;
                        let test_y_up = centered_y - offset;

                        if test_y_up >= 0.0 && test_y_up + label.label_height <= self.screen_height {
                            let test_rect_up = Rect {
                                x: centered_x,
                                y: test_y_up,
                                width: label.label_width,
                                height: label.label_height,
                            };
                            if !label_grid.has_collision(test_rect_up, collision_margin) {
                                let overlaps_icon = overlaps_other_icon(&test_rect_up);
                                if !overlaps_icon {
                                    found_no_icon = Some(LabelPosition { x: centered_x, y: test_y_up, is_default_position: false });
                                    log_to_file(&format!("    ✅ Décalage vertical haut: -{:.1}px → ({:.1}, {:.1}) [pas d'icône, recherche étendue]", offset, centered_x, test_y_up));
                                    break;
                                }
                            }
                        }
                    }
                }

                // Phase 3: Chercher vers le bas (toujours chercher pour trouver une meilleure option proche)
                // Chercher seulement si on n'a pas encore trouvé une bonne position proche
                let has_good_close_position = match &found_no_icon {
                    Some(pos) => {
                        let dist = (pos.y - centered_y).abs();
                        dist <= max_offset_close
                    }
                    None => false
                };

                if !has_good_close_position {
                    for i in 1..=((max_offset / vertical_step) as i32) {
                        let offset = (i as f64) * vertical_step;
                        let test_y_down = centered_y + offset;

                        if test_y_down >= 0.0 && test_y_down + label.label_height <= self.screen_height {
                            let test_rect_down = Rect {
                                x: centered_x,
                                y: test_y_down,
                                width: label.label_width,
                                height: label.label_height,
                            };
                            if !label_grid.has_collision(test_rect_down, collision_margin) {
                                let overlaps_icon = overlaps_other_icon(&test_rect_down);
                                if !overlaps_icon {
                                    // Trouvé vers le bas sans icône !
                                    let current_best_dist = match &found_no_icon {
                                        Some(pos) => (pos.y - centered_y).abs(),
                                        None => f64::MAX
                                    };

                                    if offset < current_best_dist {
                                        // Meilleur que ce qu'on a trouvé avant
                                        found_no_icon = Some(LabelPosition { x: centered_x, y: test_y_down, is_default_position: false });
                                        log_to_file(&format!("    ✅ Décalage vertical bas: +{:.1}px → ({:.1}, {:.1}) [pas d'icône, mieux que précédent]", offset, centered_x, test_y_down));
                                        break;
                                    }
                                } else if found_with_icon.is_none() {
                                    found_with_icon = Some((LabelPosition { x: centered_x, y: test_y_down, is_default_position: false }, offset));
                                    log_to_file(&format!("    ⚠️  Décalage vertical bas: +{:.1}px → ({:.1}, {:.1}) [sur icône]", offset, centered_x, test_y_down));
                                }
                            }
                        }
                    }
                }

                // Choisir la meilleure position trouvée
                // Priorité : éviter les icônes SAUF si trop loin (>50px)
                let max_acceptable_distance = 50.0;
                let final_choice = match (found_no_icon, found_with_icon) {
                    (Some(pos_no_icon), Some((pos_with_icon, offset_with_icon))) => {
                        // On a trouvé les deux options : comparer les distances
                        let dist_no_icon = (pos_no_icon.y - centered_y).abs();

                        if dist_no_icon <= max_acceptable_distance {
                            // Position sans icône est raisonnable, utiliser
                            log_to_file(&format!("    ✅ Choix: sans icône ({:.1}px) acceptable", dist_no_icon));
                            pos_no_icon
                        } else if offset_with_icon <= max_offset_close {
                            // Position sans icône trop loin, position avec icône proche
                            log_to_file(&format!("    📍 Choix: avec icône ({:.1}px) car sans icône trop loin ({:.1}px)", offset_with_icon, dist_no_icon));
                            pos_with_icon
                        } else {
                            // Les deux sont loin, prendre la plus proche
                            if offset_with_icon < dist_no_icon {
                                log_to_file(&format!("    📍 Choix: avec icône ({:.1}px) plus proche que sans icône ({:.1}px)", offset_with_icon, dist_no_icon));
                                pos_with_icon
                            } else {
                                log_to_file(&format!("    ✅ Choix: sans icône ({:.1}px) malgré distance", dist_no_icon));
                                pos_no_icon
                            }
                        }
                    }
                    (Some(pos), None) => {
                        let dist = (pos.y - centered_y).abs();
                        log_to_file(&format!("    ✅ Utilise position sans icône ({:.1}px)", dist));
                        pos
                    }
                    (None, Some((pos, offset))) => {
                        log_to_file(&format!("    ⚠️  Utilise position avec icône ({:.1}px) - aucune autre option", offset));
                        pos
                    }
                    (None, None) => {
                        log_to_file(&format!("    ⚠️  FALLBACK: utilise position centrée malgré collision"));
                        LabelPosition { x: centered_x, y: centered_y, is_default_position: true }
                    }
                };

                final_choice
            };

            // Clamp to screen bounds
            let mut clamped_position = final_position;
            clamped_position.x = clamped_position.x.max(0.0).min(self.screen_width - label.label_width);
            clamped_position.y = clamped_position.y.max(0.0).min(self.screen_height - label.label_height);

            if (clamped_position.x - final_position.x).abs() > 0.1 || (clamped_position.y - final_position.y).abs() > 0.1 {
                log_to_file(&format!("    📐 Clamped to bounds: ({:.1}, {:.1}) → ({:.1}, {:.1})",
                    final_position.x, final_position.y, clamped_position.x, clamped_position.y));
            }

            positions[*original_index] = clamped_position;

            // Add this label to label_grid for future collision detection
            let label_rect = Rect {
                x: clamped_position.x,
                y: clamped_position.y,
                width: label.label_width,
                height: label.label_height,
            };
            label_grid.add(label_rect);
        }

        log_to_file(&format!("🦀 [Summary] Placed {} labels using optimized greedy algorithm", self.labels.len()));

        positions
    }

    fn generate_candidates(
        &self,
        label: &LabelInput,
        icon_rect: &Rect,
        padding: f64,
    ) -> Vec<(Direction, LabelPosition)> {
        Direction::all()
            .into_iter()
            .map(|direction| {
                let position = match direction {
                    Direction::North => LabelPosition {
                        x: label.anchor_x - label.label_width / 2.0,
                        y: icon_rect.y - label.label_height - padding,
                        is_default_position: false,
                    },
                    Direction::NorthEast => LabelPosition {
                        x: icon_rect.x + icon_rect.width + padding,
                        y: icon_rect.y - label.label_height - padding,
                        is_default_position: false,
                    },
                    Direction::East => LabelPosition {
                        x: icon_rect.x + icon_rect.width + padding,
                        y: label.anchor_y - label.label_height / 2.0,
                        is_default_position: false,
                    },
                    Direction::SouthEast => LabelPosition {
                        x: icon_rect.x + icon_rect.width + padding,
                        y: icon_rect.y + icon_rect.height + padding,
                        is_default_position: false,
                    },
                    Direction::South => LabelPosition {
                        x: label.anchor_x - label.label_width / 2.0,
                        y: icon_rect.y + icon_rect.height + padding,
                        is_default_position: false,
                    },
                    Direction::SouthWest => LabelPosition {
                        x: icon_rect.x - label.label_width - padding,
                        y: icon_rect.y + icon_rect.height + padding,
                        is_default_position: false,
                    },
                    Direction::West => LabelPosition {
                        x: icon_rect.x - label.label_width - padding,
                        y: label.anchor_y - label.label_height / 2.0,
                        is_default_position: false,
                    },
                    Direction::NorthWest => LabelPosition {
                        x: icon_rect.x - label.label_width - padding,
                        y: icon_rect.y - label.label_height - padding,
                        is_default_position: false,
                    },
                };
                (direction, position)
            })
            .collect()
    }

    fn calculate_score(
        &self,
        label: &LabelInput,
        position: LabelPosition,
        direction: &Direction,
        label_grid: &SpatialGrid,
        collision_margin: f64,
        c1: f64,
    ) -> f64 {
        let label_rect = Rect {
            x: position.x,
            y: position.y,
            width: label.label_width,
            height: label.label_height,
        };

        // Check collision
        if label_grid.has_collision(label_rect, collision_margin) {
            return f64::NEG_INFINITY;
        }

        // Check bounds
        if position.x < 0.0
            || position.y < 0.0
            || position.x + label.label_width > self.screen_width
            || position.y + label.label_height > self.screen_height
        {
            return f64::NEG_INFINITY;
        }

        // Calculate distance from icon center to label center
        let label_center_x = position.x + label.label_width / 2.0;
        let label_center_y = position.y + label.label_height / 2.0;
        let distance = ((label_center_x - label.anchor_x).powi(2) + (label_center_y - label.anchor_y).powi(2)).sqrt();

        // Score = position_bonus - distance_penalty
        let position_bonus = direction.position_bonus();
        let distance_penalty = distance * c1;
        let score = position_bonus - distance_penalty;

        score
    }
}
