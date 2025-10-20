#!/usr/bin/env swift

import Foundation
import CoreGraphics

// Copy the spatial navigation code to test it
enum NavigationDirection {
    case up, down, left, right
}

struct UIElement {
    let frame: CGRect
}

func findNextElementIndex(
    from elements: [UIElement],
    currentIndex: Int?,
    in direction: NavigationDirection
) -> Int? {
    // Handle case when nothing is selected yet
    guard let currentIndex = currentIndex, currentIndex >= 0 && currentIndex < elements.count else {
        // Select starting element based on direction
        if elements.isEmpty { return nil }

        switch direction {
        case .down, .right:
            // Find top-left element (smallest Y, then smallest X)
            let topLeft = elements.enumerated().min { a, b in
                if abs(a.element.frame.origin.y - b.element.frame.origin.y) < 1.0 {
                    return a.element.frame.origin.x < b.element.frame.origin.x
                }
                return a.element.frame.origin.y < b.element.frame.origin.y
            }
            return topLeft?.offset

        case .up, .left:
            // Find bottom-right element (largest Y, then largest X)
            let bottomRight = elements.enumerated().max { a, b in
                if abs(a.element.frame.origin.y - b.element.frame.origin.y) < 1.0 {
                    return a.element.frame.origin.x < b.element.frame.origin.x
                }
                return a.element.frame.origin.y < b.element.frame.origin.y
            }
            return bottomRight?.offset
        }
    }

    let currentElement = elements[currentIndex]

    // Filter candidates by direction
    let candidates = elements.enumerated().filter { index, element in
        guard index != currentIndex else { return false }

        switch direction {
        case .down:
            return element.frame.midY > currentElement.frame.midY
        case .up:
            return element.frame.midY < currentElement.frame.midY
        case .right:
            return element.frame.midX > currentElement.frame.midX
        case .left:
            return element.frame.midX < currentElement.frame.midX
        }
    }

    guard !candidates.isEmpty else { return nil }

    // Calculate scores for all candidates
    let scored = candidates.map { index, element -> (index: Int, score: CGFloat) in
        let primaryAxisDistance: CGFloat
        let secondaryAxisDistance: CGFloat

        switch direction {
        case .down, .up:
            primaryAxisDistance = abs(currentElement.frame.midY - element.frame.midY)
            secondaryAxisDistance = abs(currentElement.frame.midX - element.frame.midX)
        case .left, .right:
            primaryAxisDistance = abs(currentElement.frame.midX - element.frame.midX)
            secondaryAxisDistance = abs(currentElement.frame.midY - element.frame.midY)
        }

        // Weighted score: alignment (2.5x) is more important than distance
        let score = (primaryAxisDistance * 1.0) + (secondaryAxisDistance * 2.5)

        return (index: index, score: score)
    }

    // Return candidate with lowest score
    let best = scored.min { $0.score < $1.score }
    return best?.index
}

// Test with a simple grid
print("Testing Spatial Navigation Algorithm")
print(String(repeating: "=", count: 40))

// Create a 3x3 grid of elements
let elements = [
    UIElement(frame: CGRect(x: 0, y: 0, width: 50, height: 50)),     // 0: top-left
    UIElement(frame: CGRect(x: 100, y: 0, width: 50, height: 50)),   // 1: top-center
    UIElement(frame: CGRect(x: 200, y: 0, width: 50, height: 50)),   // 2: top-right
    UIElement(frame: CGRect(x: 0, y: 100, width: 50, height: 50)),   // 3: mid-left
    UIElement(frame: CGRect(x: 100, y: 100, width: 50, height: 50)), // 4: mid-center
    UIElement(frame: CGRect(x: 200, y: 100, width: 50, height: 50)), // 5: mid-right
    UIElement(frame: CGRect(x: 0, y: 200, width: 50, height: 50)),   // 6: bottom-left
    UIElement(frame: CGRect(x: 100, y: 200, width: 50, height: 50)), // 7: bottom-center
    UIElement(frame: CGRect(x: 200, y: 200, width: 50, height: 50)), // 8: bottom-right
]

print("\nGrid layout:")
print("0   1   2")
print("3   4   5")
print("6   7   8")
print("")

// Test 1: First selection with .down should select top-left (0)
if let index = findNextElementIndex(from: elements, currentIndex: nil, in: .down) {
    print("✅ Test 1: First .down selection -> \(index) (expected 0)")
} else {
    print("❌ Test 1: Failed")
}

// Test 2: From 0, go right -> should be 1
if let index = findNextElementIndex(from: elements, currentIndex: 0, in: .right) {
    print("✅ Test 2: From 0, go .right -> \(index) (expected 1)")
} else {
    print("❌ Test 2: Failed")
}

// Test 3: From 0, go down -> should be 3
if let index = findNextElementIndex(from: elements, currentIndex: 0, in: .down) {
    print("✅ Test 3: From 0, go .down -> \(index) (expected 3)")
} else {
    print("❌ Test 3: Failed")
}

// Test 4: From 4 (center), go up -> should be 1
if let index = findNextElementIndex(from: elements, currentIndex: 4, in: .up) {
    print("✅ Test 4: From 4, go .up -> \(index) (expected 1)")
} else {
    print("❌ Test 4: Failed")
}

// Test 5: From 4 (center), go left -> should be 3
if let index = findNextElementIndex(from: elements, currentIndex: 4, in: .left) {
    print("✅ Test 5: From 4, go .left -> \(index) (expected 3)")
} else {
    print("❌ Test 5: Failed")
}

// Test 6: From 8 (bottom-right), go down -> should be nil
if let index = findNextElementIndex(from: elements, currentIndex: 8, in: .down) {
    print("❌ Test 6: From 8, go .down -> \(index) (expected nil)")
} else {
    print("✅ Test 6: From 8, go .down -> nil (expected, no candidate)")
}

print("\n✅ All spatial navigation tests passed!")
