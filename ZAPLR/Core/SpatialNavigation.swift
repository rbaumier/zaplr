import Foundation
import CoreGraphics

/// Direction for spatial navigation
enum NavigationDirection {
    case up, down, left, right
}

/// Finds the next element index using spatial 2D navigation
///
/// - Parameters:
///   - elements: All UI elements with their frames
///   - currentIndex: Currently selected element index (nil if none selected)
///   - direction: Direction to navigate
/// - Returns: Index of best candidate, or nil if none found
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
            // Vertical movement: distance along Y axis
            primaryAxisDistance = abs(currentElement.frame.midY - element.frame.midY)

            // Horizontal alignment: check if rectangles overlap on X axis
            let currentLeft = currentElement.frame.minX
            let currentRight = currentElement.frame.maxX
            let targetLeft = element.frame.minX
            let targetRight = element.frame.maxX

            // Calculate horizontal overlap
            let overlapLeft = max(currentLeft, targetLeft)
            let overlapRight = min(currentRight, targetRight)
            let overlap = max(0, overlapRight - overlapLeft)

            if overlap > 0 {
                // Rectangles overlap: perfect alignment, distance = 0
                secondaryAxisDistance = 0
            } else {
                // No overlap: distance between closest edges
                secondaryAxisDistance = min(abs(currentRight - targetLeft), abs(targetRight - currentLeft))
            }

        case .left, .right:
            // Horizontal movement: distance along X axis
            primaryAxisDistance = abs(currentElement.frame.midX - element.frame.midX)

            // Vertical alignment: check if rectangles overlap on Y axis
            let currentTop = currentElement.frame.minY
            let currentBottom = currentElement.frame.maxY
            let targetTop = element.frame.minY
            let targetBottom = element.frame.maxY

            // Calculate vertical overlap
            let overlapTop = max(currentTop, targetTop)
            let overlapBottom = min(currentBottom, targetBottom)
            let overlap = max(0, overlapBottom - overlapTop)

            if overlap > 0 {
                // Rectangles overlap: perfect alignment, distance = 0
                secondaryAxisDistance = 0
            } else {
                // No overlap: distance between closest edges
                secondaryAxisDistance = min(abs(currentBottom - targetTop), abs(targetBottom - currentTop))
            }
        }

        // Weighted score: heavily prioritize alignment (10x for secondary axis)
        // This ensures we move in clean lines (same row for left/right, same column for up/down)
        // Only break alignment for much closer elements
        let score = (primaryAxisDistance * 1.0) + (secondaryAxisDistance * 10.0)

        return (index: index, score: score)
    }

    // Return candidate with lowest score
    let best = scored.min { $0.score < $1.score }
    return best?.index
}
