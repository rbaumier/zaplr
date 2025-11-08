import Foundation
import CoreGraphics

/// Direction for spatial navigation
enum NavigationDirection {
    case up, down, left, right
}

// MARK: - Android FocusFinder Algorithm
// Based on Android's proven FocusFinder implementation
// https://github.com/aosp-mirror/platform_frameworks_base/blob/master/core/java/android/view/FocusFinder.java

/// Check if destRect is a candidate for the next focus given the direction
/// A rect is a candidate only if it's truly in the given direction (no overlapping elements)
private func isCandidate(_ source: CGRect, _ dest: CGRect, _ direction: NavigationDirection) -> Bool {
    switch direction {
    case .left:
        // Dest must be to the left: its right edge before source's left edge
        return dest.maxX <= source.minX
    case .right:
        // Dest must be to the right: its left edge after source's right edge
        return dest.minX >= source.maxX
    case .up:
        // Dest must be above: its bottom edge before source's top edge
        return dest.maxY <= source.minY
    case .down:
        // Dest must be below: its top edge after source's bottom edge
        return dest.minY >= source.maxY
    }
}

/// Do the "beams" w.r.t the given direction's axis of rect1 and rect2 overlap?
/// For horizontal directions (left/right): check vertical overlap
/// For vertical directions (up/down): check horizontal overlap
private func beamsOverlap(_ direction: NavigationDirection, _ rect1: CGRect, _ rect2: CGRect) -> Bool {
    switch direction {
    case .left, .right:
        // Vertical overlap
        return (rect2.maxY > rect1.minY) && (rect2.minY < rect1.maxY)
    case .up, .down:
        // Horizontal overlap
        return (rect2.maxX > rect1.minX) && (rect2.minX < rect1.maxX)
    }
}

/// One rectangle may be a better candidate than another by virtue of being
/// exclusively in the beam of the source rect
private func beamBeats(_ direction: NavigationDirection, _ source: CGRect, _ rect1: CGRect, _ rect2: CGRect) -> Bool {
    let rect1InSrcBeam = beamsOverlap(direction, source, rect1)
    let rect2InSrcBeam = beamsOverlap(direction, source, rect2)

    // If only rect1 is in beam, it wins ALWAYS (absolute priority)
    if rect1InSrcBeam && !rect2InSrcBeam {
        return true
    }

    // If only rect2 is in beam, rect1 loses
    if rect2InSrcBeam && !rect1InSrcBeam {
        return false
    }

    // If both or neither in beam, fall through to distance comparison
    return false
}

/// Check if dest is in the given direction from src (completely in that direction)
private func isToDirectionOf(_ direction: NavigationDirection, _ src: CGRect, _ dest: CGRect) -> Bool {
    switch direction {
    case .left:
        return src.minX >= dest.maxX
    case .right:
        return src.maxX <= dest.minX
    case .up:
        return src.minY >= dest.maxY
    case .down:
        return src.maxY <= dest.minY
    }
}

/// Distance from the edge furthest in the given direction of source
/// to the edge nearest in the given direction of dest
private func majorAxisDistance(_ direction: NavigationDirection, _ source: CGRect, _ dest: CGRect) -> CGFloat {
    return max(0, majorAxisDistanceRaw(direction, source, dest))
}

private func majorAxisDistanceRaw(_ direction: NavigationDirection, _ source: CGRect, _ dest: CGRect) -> CGFloat {
    switch direction {
    case .left:
        return source.minX - dest.maxX
    case .right:
        return dest.minX - source.maxX
    case .up:
        return source.minY - dest.maxY
    case .down:
        return dest.minY - source.maxY
    }
}

/// Distance along the major axis from the edge of source to the far edge of dest
private func majorAxisDistanceToFarEdge(_ direction: NavigationDirection, _ source: CGRect, _ dest: CGRect) -> CGFloat {
    return max(1, majorAxisDistanceToFarEdgeRaw(direction, source, dest))
}

private func majorAxisDistanceToFarEdgeRaw(_ direction: NavigationDirection, _ source: CGRect, _ dest: CGRect) -> CGFloat {
    switch direction {
    case .left:
        return source.minX - dest.minX
    case .right:
        return dest.maxX - source.maxX
    case .up:
        return source.minY - dest.minY
    case .down:
        return dest.maxY - source.maxY
    }
}

/// Find the distance on the minor axis (perpendicular to direction)
/// This is the distance between the centers
private func minorAxisDistance(_ direction: NavigationDirection, _ source: CGRect, _ dest: CGRect) -> CGFloat {
    switch direction {
    case .left, .right:
        // Distance between vertical centers
        let sourceCenter = source.minY + source.height / 2
        let destCenter = dest.minY + dest.height / 2
        return abs(sourceCenter - destCenter)
    case .up, .down:
        // Distance between horizontal centers
        let sourceCenter = source.minX + source.width / 2
        let destCenter = dest.minX + dest.width / 2
        return abs(sourceCenter - destCenter)
    }
}

/// Calculate weighted distance: heavily prioritize major axis (25:1 ratio)
/// Increased from Android's 13:1 to better prioritize direct alignment
private func getWeightedDistanceFor(_ majorAxisDistance: CGFloat, _ minorAxisDistance: CGFloat) -> CGFloat {
    return 25 * majorAxisDistance * majorAxisDistance + minorAxisDistance * minorAxisDistance
}

/// Is rect1 a better candidate than rect2 for a focus search in a particular direction?
/// This is the core routine that determines the order of focus searching
private func isBetterCandidate(_ direction: NavigationDirection, _ source: CGRect, _ rect1: CGRect, _ rect2: CGRect) -> Bool {
    // To be a better candidate, need to at least be a candidate in the first place
    if !isCandidate(source, rect1, direction) {
        return false
    }

    // If rect1 is a candidate and rect2 is not, rect1 is better
    if !isCandidate(source, rect2, direction) {
        return true
    }

    // Adjacent elements (touching or very close) have priority over everything
    // This ensures reversibility: A → B → A should work when elements are adjacent
    let majorDist1 = majorAxisDistance(direction, source, rect1)
    let majorDist2 = majorAxisDistance(direction, source, rect2)

    // If rect1 is adjacent (distance 0) and rect2 is not, rect1 wins
    if majorDist1 == 0 && majorDist2 > 0 {
        return true
    }

    // If rect2 is adjacent and rect1 is not, rect1 loses
    if majorDist2 == 0 && majorDist1 > 0 {
        return false
    }

    // For non-adjacent elements, use weighted distance with beam bonus
    // Being in the beam gives a 3x advantage (divides effective distance by 3)
    let rect1InBeam = beamsOverlap(direction, source, rect1)
    let rect2InBeam = beamsOverlap(direction, source, rect2)

    var dist1 = getWeightedDistanceFor(majorDist1, minorAxisDistance(direction, source, rect1))
    var dist2 = getWeightedDistanceFor(majorDist2, minorAxisDistance(direction, source, rect2))

    // Apply beam bonus (3x advantage = divide distance by 3)
    if rect1InBeam {
        dist1 = dist1 / 3.0
    }
    if rect2InBeam {
        dist2 = dist2 / 3.0
    }

    return dist1 < dist2
}

/// Finds the next element index using spatial 2D navigation
/// Based on Android's FocusFinder algorithm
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
    let sourceRect = currentElement.frame

    debugLog("🧭 findNextElementIndex: current=\(currentIndex), direction=\(direction)")
    debugLog("   Source frame: \(sourceRect)")
    debugLog("   Elements count: \(elements.count)")

    // Initialize best candidate to something impossible
    var bestCandidateRect = sourceRect
    switch direction {
    case .left:
        bestCandidateRect = bestCandidateRect.offsetBy(dx: sourceRect.width + 1, dy: 0)
    case .right:
        bestCandidateRect = bestCandidateRect.offsetBy(dx: -(sourceRect.width + 1), dy: 0)
    case .up:
        bestCandidateRect = bestCandidateRect.offsetBy(dx: 0, dy: sourceRect.height + 1)
    case .down:
        bestCandidateRect = bestCandidateRect.offsetBy(dx: 0, dy: -(sourceRect.height + 1))
    }

    var closestIndex: Int? = nil

    // Find best candidate
    var candidatesChecked = 0
    for (index, element) in elements.enumerated() {
        // Skip current element
        if index == currentIndex {
            continue
        }

        let candidateRect = element.frame
        candidatesChecked += 1

        // Log first 3 candidates for debugging
        if candidatesChecked <= 3 {
            debugLog("   Candidate \(index): frame=\(candidateRect)")
            let isValidCandidate = isCandidate(sourceRect, candidateRect, direction)
            debugLog("      isCandidate=\(isValidCandidate)")
        }

        if isBetterCandidate(direction, sourceRect, candidateRect, bestCandidateRect) {
            bestCandidateRect = candidateRect
            closestIndex = index
            debugLog("   ✓ New best: index=\(index)")
        }
    }

    return closestIndex
}
