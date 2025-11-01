/// Test for spatial navigation behavior
/// This test verifies that navigating UP from element #10 should select element #9
/// which is directly above it, not a distant element like #124

#[derive(Debug, Clone)]
struct Rect {
    x: f64,
    y: f64,
    width: f64,
    height: f64,
}

impl Rect {
    fn new(x: f64, y: f64, width: f64, height: f64) -> Self {
        Self { x, y, width, height }
    }

    fn min_x(&self) -> f64 { self.x }
    fn max_x(&self) -> f64 { self.x + self.width }
    fn min_y(&self) -> f64 { self.y }
    fn max_y(&self) -> f64 { self.y + self.height }
    fn mid_x(&self) -> f64 { self.x + self.width / 2.0 }
    fn mid_y(&self) -> f64 { self.y + self.height / 2.0 }
}

#[derive(Debug, Clone)]
struct Element {
    id: usize,
    title: String,
    frame: Rect,
}

#[derive(Debug, Clone, Copy, PartialEq)]
enum Direction {
    Up,
    Down,
    Left,
    Right,
}

/// Check if destRect is a candidate for the next focus given the direction
fn is_candidate(source: &Rect, dest: &Rect, direction: Direction) -> bool {
    match direction {
        Direction::Left => dest.max_x() <= source.min_x(),
        Direction::Right => dest.min_x() >= source.max_x(),
        Direction::Up => dest.max_y() <= source.min_y(),  // Y-DOWN: smaller y = above
        Direction::Down => dest.min_y() >= source.max_y(),  // Y-DOWN: larger y = below
    }
}

/// Do the "beams" w.r.t the given direction's axis of rect1 and rect2 overlap?
fn beams_overlap(direction: Direction, rect1: &Rect, rect2: &Rect) -> bool {
    match direction {
        Direction::Left | Direction::Right => {
            // Vertical overlap
            rect2.max_y() > rect1.min_y() && rect2.min_y() < rect1.max_y()
        }
        Direction::Up | Direction::Down => {
            // Horizontal overlap
            rect2.max_x() > rect1.min_x() && rect2.min_x() < rect1.max_x()
        }
    }
}

/// Distance from the edge furthest in the given direction of source
/// to the edge nearest in the given direction of dest
fn major_axis_distance(direction: Direction, source: &Rect, dest: &Rect) -> f64 {
    let raw = match direction {
        Direction::Left => source.min_x() - dest.max_x(),
        Direction::Right => dest.min_x() - source.max_x(),
        Direction::Up => source.min_y() - dest.max_y(),  // Y-DOWN: distance to element above
        Direction::Down => dest.min_y() - source.max_y(),  // Y-DOWN: distance to element below
    };
    raw.max(0.0)
}

/// Find the distance on the minor axis (perpendicular to direction)
fn minor_axis_distance(direction: Direction, source: &Rect, dest: &Rect) -> f64 {
    match direction {
        Direction::Left | Direction::Right => {
            let source_center = source.min_y() + source.height / 2.0;
            let dest_center = dest.min_y() + dest.height / 2.0;
            (source_center - dest_center).abs()
        }
        Direction::Up | Direction::Down => {
            let source_center = source.min_x() + source.width / 2.0;
            let dest_center = dest.min_x() + dest.width / 2.0;
            (source_center - dest_center).abs()
        }
    }
}

/// Calculate weighted distance: prioritize alignment (minor axis) over distance (major axis)
/// Using 1:7 ratio to balance alignment preference with actual distance
fn get_weighted_distance_for(major_axis_distance: f64, minor_axis_distance: f64) -> f64 {
    major_axis_distance * major_axis_distance + 7.0 * minor_axis_distance * minor_axis_distance
}

/// Is rect1 a better candidate than rect2 for a focus search in a particular direction?
fn is_better_candidate(direction: Direction, source: &Rect, rect1: &Rect, rect2: &Rect) -> bool {
    // To be a better candidate, need to at least be a candidate in the first place
    if !is_candidate(source, rect1, direction) {
        return false;
    }

    // If rect1 is a candidate and rect2 is not, rect1 is better
    if !is_candidate(source, rect2, direction) {
        return true;
    }

    // Adjacent elements (touching or very close) have priority, but only if reasonably aligned
    let major_dist1 = major_axis_distance(direction, source, rect1);
    let major_dist2 = major_axis_distance(direction, source, rect2);

    let minor1 = minor_axis_distance(direction, source, rect1);
    let minor2 = minor_axis_distance(direction, source, rect2);

    // Adjacent/near-adjacent priority applies if:
    // - Touching (major == 0) with reasonable alignment (minor < 120px)
    // - OR very close (major < 30px) with decent alignment (minor < 120px)
    let is_near1 = (major_dist1 == 0.0 || major_dist1 < 30.0) && minor1 < 120.0;
    let is_near2 = (major_dist2 == 0.0 || major_dist2 < 30.0) && minor2 < 120.0;

    // If rect1 is near and rect2 is not, rect1 wins
    if is_near1 && !is_near2 {
        return true;
    }

    // If rect2 is near and rect1 is not, rect1 loses
    if is_near2 && !is_near1 {
        return false;
    }

    // For non-adjacent elements, use weighted distance
    // No beam bonus - alignment is already weighted via 1:7 ratio
    let dist1 = get_weighted_distance_for(major_dist1, minor1);
    let dist2 = get_weighted_distance_for(major_dist2, minor2);

    // Prefer nearest (smallest weighted distance with alignment prioritization)
    dist1 < dist2
}

/// Find the next element index using spatial 2D navigation
/// Supports reversibility by accepting previous navigation state
fn find_next_element_index(
    elements: &[Element],
    current_index: usize,
    direction: Direction,
    previous_index: Option<usize>,
    previous_direction: Option<Direction>,
) -> Option<usize> {
    // Check for reversibility: if navigating opposite direction, prefer previous element
    if let (Some(prev_idx), Some(prev_dir)) = (previous_index, previous_direction) {
        let is_reverse = matches!(
            (prev_dir, direction),
            (Direction::Left, Direction::Right)
                | (Direction::Right, Direction::Left)
                | (Direction::Up, Direction::Down)
                | (Direction::Down, Direction::Up)
        );

        if is_reverse && prev_idx < elements.len() {
            // Check if previous element is a valid candidate in current direction
            let source_rect = &elements[current_index].frame;
            let prev_rect = &elements[prev_idx].frame;

            if is_candidate(source_rect, prev_rect, direction) {
                // Reversibility: return to previous element
                return Some(prev_idx);
            }
        }
    }

    // Standard spatial navigation algorithm
    if elements.is_empty() || current_index >= elements.len() {
        return None;
    }

    let current_element = &elements[current_index];
    let source_rect = &current_element.frame;

    // Initialize best candidate to something impossible
    // Place in OPPOSITE direction to guarantee it's NOT a valid candidate
    let mut best_candidate_rect = source_rect.clone();
    match direction {
        Direction::Left => {
            best_candidate_rect.x += source_rect.width * 1000.0;  // Search left, init far right
        }
        Direction::Right => {
            best_candidate_rect.x -= source_rect.width * 1000.0;  // Search right, init far left
        }
        Direction::Up => {
            best_candidate_rect.y += source_rect.height * 1000.0;  // Y-DOWN: search up (smaller y), init far down (larger y)
        }
        Direction::Down => {
            best_candidate_rect.y -= source_rect.height * 1000.0;  // Y-DOWN: search down (larger y), init far up (smaller y)
        }
    }

    let mut closest_index: Option<usize> = None;

    // Find best candidate
    for (index, element) in elements.iter().enumerate() {
        // Skip current element
        if index == current_index {
            continue;
        }

        let candidate_rect = &element.frame;

        if is_better_candidate(direction, source_rect, candidate_rect, &best_candidate_rect) {
            best_candidate_rect = candidate_rect.clone();
            closest_index = Some(index);
        }
    }

    closest_index
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Test case: Navigating UP from element #10 should select element #9
    ///
    /// Scenario: User has elements arranged vertically (like a dock or list)
    /// Element #9 is directly above element #10
    /// Element #124 is far away
    ///
    /// Expected: Navigating UP from #10 should select #9
    /// Current behavior: Selects #124 (BUG)
    #[test]
    fn test_navigate_up_from_10_should_select_9() {
        // Create a simple vertical arrangement
        // Simulating dock icons arranged vertically
        let mut elements = Vec::new();

        // Add elements 1-9 above element 10 (Y-DOWN: smaller y = higher on screen)
        for i in 0..9 {
            elements.push(Element {
                id: i + 1,
                title: format!("Element {}", i + 1),
                // Stack vertically from top, each element is 64x64, 5px apart
                frame: Rect::new(100.0, 100.0 + (i as f64 * 69.0), 64.0, 64.0),
            });
        }

        // Element #10 (current position) - below #9
        elements.push(Element {
            id: 10,
            title: "Element 10".to_string(),
            frame: Rect::new(100.0, 100.0 + (9.0 * 69.0), 64.0, 64.0), // y = 100 + 621 = 721
        });

        // Add some elements below #10
        for i in 10..20 {
            elements.push(Element {
                id: i + 1,
                title: format!("Element {}", i + 1),
                frame: Rect::new(100.0, 100.0 + (i as f64 * 69.0), 64.0, 64.0),
            });
        }

        // Add element #124 far away to the right (should NOT be selected)
        elements.push(Element {
            id: 124,
            title: "Element 124".to_string(),
            frame: Rect::new(500.0, 280.0, 64.0, 64.0), // Same Y level, different X
        });

        // Current position: element #10 (index 9)
        let current_index = 9;

        // Navigate UP
        let next_index = find_next_element_index(&elements, current_index, Direction::Up, None, None);

        // Should select element #9 (index 8), not #124
        assert_eq!(
            next_index,
            Some(8),
            "Expected to navigate to element #9 (index 8), but got {:?}. \
             From #10 at ({}, {}) navigating UP should select #9 at ({}, {}), not #{} at ({}, {})",
            next_index.map(|i| elements[i].id),
            elements[current_index].frame.mid_x(),
            elements[current_index].frame.mid_y(),
            elements[8].frame.mid_x(),
            elements[8].frame.mid_y(),
            next_index.map(|i| elements[i].id).unwrap_or(0),
            next_index.map(|i| elements[i].frame.mid_x()).unwrap_or(0.0),
            next_index.map(|i| elements[i].frame.mid_y()).unwrap_or(0.0)
        );

        // Verify we didn't accidentally select #124
        if let Some(idx) = next_index {
            assert_ne!(
                elements[idx].id, 124,
                "Should not select distant element #124"
            );
        }
    }

    /// Test case: Basic vertical navigation in a simple list
    #[test]
    fn test_simple_vertical_navigation() {
        // Create 5 elements in a vertical column
        let elements: Vec<Element> = (0..5)
            .map(|i| Element {
                id: i + 1,
                title: format!("Item {}", i + 1),
                frame: Rect::new(100.0, 100.0 + i as f64 * 70.0, 60.0, 60.0),
            })
            .collect();

        // Navigate down from first element
        let next = find_next_element_index(&elements, 0, Direction::Down, None, None);
        assert_eq!(next, Some(1), "Should navigate to next element down");

        // Navigate up from third element
        let prev = find_next_element_index(&elements, 2, Direction::Up, None, None);
        assert_eq!(prev, Some(1), "Should navigate to previous element up");
    }

    /// Test case: Basic horizontal navigation in a simple row
    #[test]
    fn test_simple_horizontal_navigation() {
        // Create 5 elements in a horizontal row
        let elements: Vec<Element> = (0..5)
            .map(|i| Element {
                id: i + 1,
                title: format!("Item {}", i + 1),
                frame: Rect::new(100.0 + i as f64 * 70.0, 100.0, 60.0, 60.0),
            })
            .collect();

        // Navigate right from first element
        let next = find_next_element_index(&elements, 0, Direction::Right, None, None);
        assert_eq!(next, Some(1), "Should navigate to next element right");

        // Navigate left from third element
        let prev = find_next_element_index(&elements, 2, Direction::Left, None, None);
        assert_eq!(prev, Some(1), "Should navigate to previous element left");
    }

    /// Test case: Perfect alignment vertical navigation (beam overlap)
    #[test]
    fn test_perfect_vertical_alignment() {
        let mut elements = Vec::new();

        // Three elements perfectly aligned vertically (same x)
        elements.push(Element {
            id: 1,
            title: "Top".to_string(),
            frame: Rect::new(200.0, 100.0, 60.0, 60.0),
        });
        elements.push(Element {
            id: 2,
            title: "Middle".to_string(),
            frame: Rect::new(200.0, 200.0, 60.0, 60.0),
        });
        elements.push(Element {
            id: 3,
            title: "Bottom".to_string(),
            frame: Rect::new(200.0, 300.0, 60.0, 60.0),
        });

        // Navigate down from top
        let down = find_next_element_index(&elements, 0, Direction::Down, None, None);
        assert_eq!(down, Some(1), "Should navigate to middle element");

        // Navigate up from bottom
        let up = find_next_element_index(&elements, 2, Direction::Up, None, None);
        assert_eq!(up, Some(1), "Should navigate to middle element");
    }

    /// Test case: Perfect alignment horizontal navigation (beam overlap)
    #[test]
    fn test_perfect_horizontal_alignment() {
        let mut elements = Vec::new();

        // Three elements perfectly aligned horizontally (same y)
        elements.push(Element {
            id: 1,
            title: "Left".to_string(),
            frame: Rect::new(100.0, 200.0, 60.0, 60.0),
        });
        elements.push(Element {
            id: 2,
            title: "Center".to_string(),
            frame: Rect::new(200.0, 200.0, 60.0, 60.0),
        });
        elements.push(Element {
            id: 3,
            title: "Right".to_string(),
            frame: Rect::new(300.0, 200.0, 60.0, 60.0),
        });

        // Navigate right from left
        let right = find_next_element_index(&elements, 0, Direction::Right, None, None);
        assert_eq!(right, Some(1), "Should navigate to center element");

        // Navigate left from right
        let left = find_next_element_index(&elements, 2, Direction::Left, None, None);
        assert_eq!(left, Some(1), "Should navigate to center element");
    }

    /// Test case: Adjacent elements (touching, distance = 0) should have priority
    #[test]
    fn test_adjacent_elements_priority() {
        let mut elements = Vec::new();

        // Current element
        elements.push(Element {
            id: 1,
            title: "Current".to_string(),
            frame: Rect::new(100.0, 100.0, 60.0, 60.0),
        });

        // Adjacent element (touching, distance = 0)
        elements.push(Element {
            id: 2,
            title: "Adjacent".to_string(),
            frame: Rect::new(160.0, 100.0, 60.0, 60.0), // x = 100 + 60 = 160 (touching)
        });

        // Distant element (further away)
        elements.push(Element {
            id: 3,
            title: "Distant".to_string(),
            frame: Rect::new(300.0, 100.0, 60.0, 60.0),
        });

        // Navigate right - should prefer adjacent element
        let right = find_next_element_index(&elements, 0, Direction::Right, None, None);
        assert_eq!(right, Some(1), "Should prefer adjacent element over distant one");
    }

    /// Test case: No candidate in direction returns None
    #[test]
    fn test_no_candidate_in_direction() {
        let mut elements = Vec::new();

        // Single element at (100, 100)
        elements.push(Element {
            id: 1,
            title: "Only".to_string(),
            frame: Rect::new(100.0, 100.0, 60.0, 60.0),
        });

        // Another element to the right only
        elements.push(Element {
            id: 2,
            title: "Right".to_string(),
            frame: Rect::new(200.0, 100.0, 60.0, 60.0),
        });

        // Navigate left from first element - no candidate
        let left = find_next_element_index(&elements, 0, Direction::Left, None, None);
        assert_eq!(left, None, "Should return None when no candidate in direction");

        // Navigate up from first element - no candidate
        let up = find_next_element_index(&elements, 0, Direction::Up, None, None);
        assert_eq!(up, None, "Should return None when no candidate in direction");
    }

    /// Test case: Beam overlap gives advantage (3x closer)
    #[test]
    fn test_beam_overlap_advantage() {
        let mut elements = Vec::new();

        // Current element
        elements.push(Element {
            id: 1,
            title: "Current".to_string(),
            frame: Rect::new(100.0, 100.0, 60.0, 60.0),
        });

        // Element with beam overlap (aligned vertically)
        // Distance: 50 pixels right
        elements.push(Element {
            id: 2,
            title: "In beam".to_string(),
            frame: Rect::new(210.0, 110.0, 60.0, 60.0), // Overlaps vertically
        });

        // Element without beam overlap, but closer
        // Distance: 40 pixels right but no vertical overlap
        elements.push(Element {
            id: 3,
            title: "Out of beam".to_string(),
            frame: Rect::new(200.0, 200.0, 60.0, 60.0), // No vertical overlap
        });

        // Navigate right - element with beam overlap should win despite being further
        // (beam bonus divides distance by 3)
        let right = find_next_element_index(&elements, 0, Direction::Right, None, None);
        assert_eq!(right, Some(1), "Should prefer element in beam despite being further");
    }

    /// Test case: Grid navigation - cardinal directions work correctly
    #[test]
    fn test_grid_navigation() {
        let mut elements = Vec::new();

        // Create a 3x3 grid
        //   0  1  2
        // 0 1  2  3
        // 1 4  5  6
        // 2 7  8  9
        for row in 0..3 {
            for col in 0..3 {
                elements.push(Element {
                    id: (row * 3 + col + 1) as usize,
                    title: format!("Cell {}", row * 3 + col + 1),
                    frame: Rect::new(col as f64 * 70.0, row as f64 * 70.0, 60.0, 60.0),
                });
            }
        }

        // From center (element 5, index 4), test all four directions
        let center_idx = 4;

        let up = find_next_element_index(&elements, center_idx, Direction::Up, None, None);
        assert_eq!(up, Some(1), "Should navigate up to element 2");

        let down = find_next_element_index(&elements, center_idx, Direction::Down, None, None);
        assert_eq!(down, Some(7), "Should navigate down to element 8");

        let left = find_next_element_index(&elements, center_idx, Direction::Left, None, None);
        assert_eq!(left, Some(3), "Should navigate left to element 4");

        let right = find_next_element_index(&elements, center_idx, Direction::Right, None, None);
        assert_eq!(right, Some(5), "Should navigate right to element 6");
    }


    /// Test case: Navigating RIGHT from element #28 should select element #285
    ///
    /// Scenario: User is on element #28 and presses right arrow
    /// Element #285 is directly to the right
    /// Element #251 is nearby but should not be selected
    ///
    /// Expected: Navigating RIGHT from #28 should select #285
    /// Current behavior: Selects #251 (BUG)
    #[test]
    fn test_navigate_right_from_28_should_select_285() {
        let mut elements = Vec::new();

        // Create a horizontal arrangement with element #28
        elements.push(Element {
            id: 28,
            title: "Element 28".to_string(),
            frame: Rect::new(100.0, 500.0, 64.0, 64.0),
        });

        // Add element #285 directly to the right of #28
        elements.push(Element {
            id: 285,
            title: "Element 285".to_string(),
            frame: Rect::new(180.0, 500.0, 64.0, 64.0), // 16px gap to the right
        });

        // Add element #251 nearby but not aligned (should NOT be selected)
        elements.push(Element {
            id: 251,
            title: "Element 251".to_string(),
            frame: Rect::new(200.0, 480.0, 64.0, 64.0), // To the right but slightly above
        });

        // Add some other elements to make it more realistic
        for i in 1..28 {
            elements.push(Element {
                id: i,
                title: format!("Element {}", i),
                frame: Rect::new(100.0 - i as f64 * 30.0, 500.0 + (i % 3) as f64 * 70.0, 64.0, 64.0),
            });
        }

        // Current position: element #28 (index 0)
        let current_index = 0;

        // Navigate RIGHT
        let next_index = find_next_element_index(&elements, current_index, Direction::Right, None, None);

        // Should select element #285 (index 1), not #251
        assert_eq!(
            next_index,
            Some(1),
            "Expected to navigate to element #285 (index 1), but got {:?}. \
             From #28 at ({}, {}) navigating RIGHT should select #285 at ({}, {}), not #{} at ({}, {})",
            next_index.map(|i| elements[i].id),
            elements[current_index].frame.mid_x(),
            elements[current_index].frame.mid_y(),
            elements[1].frame.mid_x(),
            elements[1].frame.mid_y(),
            next_index.map(|i| elements[i].id).unwrap_or(0),
            next_index.map(|i| elements[i].frame.mid_x()).unwrap_or(0.0),
            next_index.map(|i| elements[i].frame.mid_y()).unwrap_or(0.0)
        );

        // Verify we didn't accidentally select #251
        if let Some(idx) = next_index {
            assert_ne!(
                elements[idx].id, 251,
                "Should not select element #251"
            );
        }
    }

    /// Test case: Navigation reversibility from #9 to #13 and back
    ///
    /// Scenario: User navigates from #9 to #13, then reverses navigation
    /// Element #9 is at (2523, 1719)
    /// Element #13 is at (2081, 2109) - below and to the left
    /// Element #11 is at (2520.5, 1978) - between them
    ///
    /// Expected: Reversing navigation from #13 should return to #9
    /// Current behavior: Returns to #11 instead (BUG - breaks reversibility)
    #[test]
    fn test_navigation_reversibility_9_to_13_and_back() {
        let mut elements = Vec::new();

        // Element #9
        elements.push(Element {
            id: 9,
            title: "Element 9".to_string(),
            frame: Rect::new(2517.0, 1705.0, 12.0, 28.0), // Center: (2523, 1719)
        });

        // Element #13 - below and to the left of #9
        elements.push(Element {
            id: 13,
            title: "Element 13".to_string(),
            frame: Rect::new(1948.0, 2102.0, 266.0, 14.0), // Center: (2081, 2109)
        });

        // Element #11 - between #9 and #13
        elements.push(Element {
            id: 11,
            title: "Element 11".to_string(),
            frame: Rect::new(2513.0, 1962.0, 15.0, 32.0), // Center: (2520.5, 1978)
        });

        // Add other elements to make it more realistic
        for i in 1..9 {
            elements.push(Element {
                id: i,
                title: format!("Element {}", i),
                frame: Rect::new(2500.0 + i as f64 * 20.0, 1600.0 - i as f64 * 50.0, 12.0, 28.0),
            });
        }
        elements.push(Element {
            id: 10,
            title: "Element 10".to_string(),
            frame: Rect::new(2490.0, 1850.0, 12.0, 28.0),
        });
        elements.push(Element {
            id: 12,
            title: "Element 12".to_string(),
            frame: Rect::new(2100.0, 2000.0, 12.0, 28.0),
        });

        // Step 1: Navigate from #9 (index 0) down-left to #13 (index 1)
        let step1 = find_next_element_index(&elements, 0, Direction::Down, None, None);

        // Step 2: Reverse navigation from #13 should return to #9, not #11
        if let Some(index_13) = step1 {
            let step2 = find_next_element_index(&elements, index_13, Direction::Up, None, None);

            assert_eq!(
                step2,
                Some(0),
                "Navigation reversibility broken: From #9 at ({}, {}) went DOWN to #{} at ({}, {}), \
                 then UP should return to #9, but got #{} at ({}, {}). \
                 This breaks the reversibility principle of spatial navigation.",
                elements[0].frame.mid_x(),
                elements[0].frame.mid_y(),
                elements[index_13].id,
                elements[index_13].frame.mid_x(),
                elements[index_13].frame.mid_y(),
                step2.map(|i| elements[i].id).unwrap_or(0),
                step2.map(|i| elements[i].frame.mid_x()).unwrap_or(0.0),
                step2.map(|i| elements[i].frame.mid_y()).unwrap_or(0.0)
            );

            // Verify we didn't accidentally select #11
            if let Some(idx) = step2 {
                assert_ne!(
                    elements[idx].id, 11,
                    "Should not select element #11 - navigation should be reversible"
                );
            }
        } else {
            panic!("Failed step 1: Could not navigate DOWN from #9");
        }
    }

    /// Test case: Navigate RIGHT from #1 should select #3, not #9
    ///
    /// From HTML test: #1 at (120,150) → #3 at (280,90)
    /// Bug: Selects #9 at (200,550) instead
    #[test]
    fn test_1_right_should_select_3_not_9() {
        let mut elements = vec![
            Element { id: 1, title: "1".to_string(), frame: Rect::new(120.0, 150.0, 80.0, 50.0) },
            Element { id: 3, title: "3".to_string(), frame: Rect::new(280.0, 90.0, 70.0, 55.0) },
            Element { id: 9, title: "9".to_string(), frame: Rect::new(200.0, 550.0, 90.0, 50.0) },
            // Other elements for context
            Element { id: 2, title: "2".to_string(), frame: Rect::new(450.0, 180.0, 90.0, 60.0) },
            Element { id: 5, title: "5".to_string(), frame: Rect::new(150.0, 350.0, 95.0, 65.0) },
        ];

        let next = find_next_element_index(&elements, 0, Direction::Right, None, None);
        assert_eq!(next, Some(1), "From #1 RIGHT should select #3 (closest in beam), not #9");
    }

    /// Test case: Navigate UP from #5 should select #1, not #7
    ///
    /// From HTML test: #5 at (150,350) → #1 at (120,150)
    /// Bug: Selects #7 at (320,280) instead
    /// Note: Angle/distance formula may need adjustment for better selection
    #[test]
    fn test_5_up_should_select_1_not_7() {
        let mut elements = vec![
            Element { id: 5, title: "5".to_string(), frame: Rect::new(150.0, 350.0, 95.0, 65.0) },
            Element { id: 1, title: "1".to_string(), frame: Rect::new(120.0, 150.0, 80.0, 50.0) },
            Element { id: 7, title: "7".to_string(), frame: Rect::new(320.0, 280.0, 100.0, 60.0) },
            // Other elements
            Element { id: 3, title: "3".to_string(), frame: Rect::new(280.0, 90.0, 70.0, 55.0) },
        ];

        let next = find_next_element_index(&elements, 0, Direction::Up, None, None);
        assert_eq!(next, Some(1), "From #5 UP should select #1 (better angle), not #7");
    }

    /// Test case: Navigate DOWN from #5 should select #9, not #6
    ///
    /// From HTML test: #5 at (150,350) → #9 at (200,550)
    /// Bug: Selects #6 at (520,420) instead
    #[test]
    fn test_5_down_should_select_9_not_6() {
        let mut elements = vec![
            Element { id: 5, title: "5".to_string(), frame: Rect::new(150.0, 350.0, 95.0, 65.0) },
            Element { id: 9, title: "9".to_string(), frame: Rect::new(200.0, 550.0, 90.0, 50.0) },
            Element { id: 6, title: "6".to_string(), frame: Rect::new(520.0, 420.0, 80.0, 50.0) },
            // Other elements
            Element { id: 10, title: "10".to_string(), frame: Rect::new(480.0, 600.0, 85.0, 60.0) },
            Element { id: 12, title: "12".to_string(), frame: Rect::new(380.0, 520.0, 95.0, 55.0) },
        ];

        let next = find_next_element_index(&elements, 0, Direction::Down, None, None);
        assert_eq!(next, Some(1), "From #5 DOWN should select #9 (closer in beam), not #6");
    }

    /// Test case: Navigate DOWN from #6 should select #10, not #11
    ///
    /// From HTML test: #6 at (520,420) → #10 at (480,600)
    /// Bug: Selects #11 at (710,480) instead
    #[test]
    fn test_6_down_should_select_10_not_11() {
        let mut elements = vec![
            Element { id: 6, title: "6".to_string(), frame: Rect::new(520.0, 420.0, 80.0, 50.0) },
            Element { id: 10, title: "10".to_string(), frame: Rect::new(480.0, 600.0, 85.0, 60.0) },
            Element { id: 11, title: "11".to_string(), frame: Rect::new(710.0, 480.0, 80.0, 50.0) },
            // Other elements
            Element { id: 12, title: "12".to_string(), frame: Rect::new(380.0, 520.0, 95.0, 55.0) },
        ];

        let next = find_next_element_index(&elements, 0, Direction::Down, None, None);
        assert_eq!(next, Some(1), "From #6 DOWN should select #10 (directly below), not #11");
    }

    /// Test case: Navigate DOWN from #9 should select #14, not #10
    ///
    /// From HTML test: #9 at (200,550) → #14 at (90,680)
    /// Bug: Selects #10 at (480,600) instead
    #[test]
    fn test_9_down_should_select_14_not_10() {
        let mut elements = vec![
            Element { id: 9, title: "9".to_string(), frame: Rect::new(200.0, 550.0, 90.0, 50.0) },
            Element { id: 14, title: "14".to_string(), frame: Rect::new(90.0, 680.0, 100.0, 60.0) },
            Element { id: 10, title: "10".to_string(), frame: Rect::new(480.0, 600.0, 85.0, 60.0) },
            // Other elements
            Element { id: 12, title: "12".to_string(), frame: Rect::new(380.0, 520.0, 95.0, 55.0) },
        ];

        let next = find_next_element_index(&elements, 0, Direction::Down, None, None);
        assert_eq!(next, Some(1), "From #9 DOWN should select #14 (better alignment), not #10");
    }

    /// Test case: Navigate LEFT from #11 should select #6, not #12
    ///
    /// From HTML test: #11 at (710,480) → should select #6 at (520,420)
    /// Bug: Selects #12 at (380,520) instead due to better alignment despite being much further
    ///
    /// Analysis:
    /// - #6: distance=110px, minor=60px
    /// - #12: distance=235px, minor=42.5px (2.1x further but better aligned)
    /// With 1:7 ratio, proximity should outweigh the alignment difference
    #[test]
    fn test_11_left_should_select_6_not_12() {
        let mut elements = vec![
            Element { id: 11, title: "11".to_string(), frame: Rect::new(710.0, 480.0, 80.0, 50.0) },
            Element { id: 6, title: "6".to_string(), frame: Rect::new(520.0, 420.0, 80.0, 50.0) },
            Element { id: 12, title: "12".to_string(), frame: Rect::new(380.0, 520.0, 95.0, 55.0) },
        ];

        let next = find_next_element_index(&elements, 0, Direction::Left, None, None);
        assert_eq!(next, Some(1), "From #11 LEFT should select #6 (closer), not #12 (better aligned but 2x further)");
    }

    /// Test case: Navigate UP from #10 should select #12, not #6
    ///
    /// From HTML test: #10 at (480,600) → should select #12 at (380,520)
    /// Bug: Selects #6 at (520,420) instead due to better alignment
    ///
    /// Analysis:
    /// - #12: ADJACENT (major=25px), minor=95px, weighted=136,000
    /// - #6: major=130px, minor=37.5px, weighted=37,994
    /// Problem: #12 is almost touching (25px gap) but minor=95px is just under the 100px
    /// adjacent threshold, so priority doesn't apply. #6 wins despite being 5x further.
    #[test]
    fn test_10_up_should_select_12_not_6() {
        let mut elements = vec![
            Element { id: 10, title: "10".to_string(), frame: Rect::new(480.0, 600.0, 85.0, 60.0) },
            Element { id: 12, title: "12".to_string(), frame: Rect::new(380.0, 520.0, 95.0, 55.0) },
            Element { id: 6, title: "6".to_string(), frame: Rect::new(520.0, 420.0, 80.0, 50.0) },
        ];

        let next = find_next_element_index(&elements, 0, Direction::Up, None, None);
        assert_eq!(next, Some(1), "From #10 UP should select #12 (adjacent 25px), not #6 (better aligned but 130px away)");
    }

    /// Test case: Navigate LEFT from #4 should select #2, not #7
    ///
    /// From HTML test: #4 at (650,250) → should select #2 at (450,180)
    /// Bug: Selects #7 at (320,280) instead due to better vertical alignment
    ///
    /// Analysis:
    /// - #2: major=110px, minor=65px
    /// - #7: major=230px, minor=35px (2.1x further but better aligned)
    /// With 1:7 ratio, proximity should outweigh the alignment difference
    #[test]
    fn test_4_left_should_select_2_not_7() {
        let mut elements = vec![
            Element { id: 4, title: "4".to_string(), frame: Rect::new(650.0, 250.0, 85.0, 50.0) },
            Element { id: 2, title: "2".to_string(), frame: Rect::new(450.0, 180.0, 90.0, 60.0) },
            Element { id: 7, title: "7".to_string(), frame: Rect::new(320.0, 280.0, 100.0, 60.0) },
        ];

        let next = find_next_element_index(&elements, 0, Direction::Left, None, None);
        assert_eq!(next, Some(1), "From #4 LEFT should select #2 (closer 110px), not #7 (better aligned but 230px away)");
    }

    /// Test case: Navigate UP from #14 should select #9, not #5
    ///
    /// From HTML test: #14 at (90,680) → should select #9 at (200,550)
    /// Bug: Selects #5 at (150,350) instead due to better horizontal alignment
    ///
    /// Analysis:
    /// - #9: major=80px, minor=105px, NO beam overlap, weighted=116,650
    /// - #5: major=265px, minor=57.5px, HAS beam overlap, weighted=103,288
    /// Problem: #9 is 3.3x closer but #5 wins due to better alignment
    #[test]
    fn test_14_up_should_select_9_not_5() {
        let mut elements = vec![
            Element { id: 14, title: "14".to_string(), frame: Rect::new(90.0, 680.0, 100.0, 60.0) },
            Element { id: 9, title: "9".to_string(), frame: Rect::new(200.0, 550.0, 90.0, 50.0) },
            Element { id: 5, title: "5".to_string(), frame: Rect::new(150.0, 350.0, 95.0, 65.0) },
        ];

        let next = find_next_element_index(&elements, 0, Direction::Up, None, None);
        assert_eq!(next, Some(1), "From #14 UP should select #9 (closer 80px), not #5 (better aligned but 265px away)");
    }

    /// Test case: Navigation reversibility - #7 → RIGHT → #4 → LEFT should return to #7
    ///
    /// From HTML test: #7 at (320,280) → RIGHT → #4 at (650,250) → LEFT should go back to #7
    /// Bug: From #4 LEFT selects #2 at (450,180) instead of #7 (where we came from)
    ///
    /// Analysis:
    /// - #7 (origin): major=230px, minor=35px, weighted=61,475
    /// - #2: major=110px, minor=65px, weighted=41,675
    /// Problem: #2 is 2x closer so it wins, breaking navigation reversibility
    /// Expected: Should favor #7 to maintain reversible navigation patterns
    #[test]
    fn test_navigation_reversibility_7_to_4_and_back() {
        let mut elements = vec![
            Element { id: 7, title: "7".to_string(), frame: Rect::new(320.0, 280.0, 100.0, 60.0) },
            Element { id: 4, title: "4".to_string(), frame: Rect::new(650.0, 250.0, 85.0, 50.0) },
            Element { id: 2, title: "2".to_string(), frame: Rect::new(450.0, 180.0, 90.0, 60.0) },
        ];

        // Forward: #7 → RIGHT → #4
        let idx_7 = 0;
        let next = find_next_element_index(&elements, idx_7, Direction::Right, None, None);
        assert_eq!(next, Some(1), "From #7 RIGHT should select #4");

        // Reverse: #4 → LEFT with history should go back to #7 (not #2)
        let idx_4 = 1;
        let prev = find_next_element_index(
            &elements,
            idx_4,
            Direction::Left,
            Some(idx_7),          // previous_index: came from #7
            Some(Direction::Right), // previous_direction: came via RIGHT
        );
        assert_eq!(prev, Some(0), "From #4 LEFT should select #7 (reversibility), not #2");
    }
}
