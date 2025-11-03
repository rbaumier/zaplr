// Test script to verify sort doesn't panic with 460+ labels
use std::cmp::Ordering;

#[derive(Debug, Clone)]
struct LabelInput {
    anchor_x: f64,
    anchor_y: f64,
}

fn main() {
    // Create 500 test labels with various positions (simulating Finder scenario)
    let mut labels: Vec<(LabelInput, usize)> = Vec::new();

    // Mix of positions to stress test the sort
    for i in 0..500 {
        let x = (i % 50) as f64 * 20.0 + (i as f64 * 0.1); // Some close, some far
        let y = (i / 50) as f64 * 30.0 + (i as f64 * 0.2);
        labels.push((LabelInput { anchor_x: x, anchor_y: y }, i));
    }

    println!("🔄 Sorting {} labels...", labels.len());

    // Apply the FIXED sort logic (lexicographic)
    labels.sort_by(|a, b| {
        let (label_a, _) = a;
        let (label_b, _) = b;

        // Lexicographic ordering: compare X, then Y
        match label_a.anchor_x.partial_cmp(&label_b.anchor_x) {
            Some(Ordering::Equal) | None => {
                // X equal or NaN: compare by Y
                label_a.anchor_y.partial_cmp(&label_b.anchor_y).unwrap_or(Ordering::Equal)
            }
            Some(ordering) => ordering
        }
    });

    println!("✅ Sort completed successfully!");

    // Verify sorting
    for i in 1..labels.len() {
        let prev = &labels[i-1].0;
        let curr = &labels[i].0;

        if prev.anchor_x > curr.anchor_x {
            println!("❌ SORT ERROR: X not in order at index {}", i);
            return;
        }

        if (prev.anchor_x - curr.anchor_x).abs() < 0.001 && prev.anchor_y > curr.anchor_y {
            println!("❌ SORT ERROR: Y not in order at index {} when X equal", i);
            return;
        }
    }

    println!("✅ Sort verification passed - all labels in correct order!");
}
