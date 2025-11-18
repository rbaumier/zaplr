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
    let result: Bool
    switch direction {
    case .left:
        // Dest must be to the left: its right edge before source's left edge
        result = dest.maxX <= source.minX
        debugLog("         isCandidate LEFT: dest.maxX(\(String(format: "%.1f", dest.maxX))) <= source.minX(\(String(format: "%.1f", source.minX))) = \(result)")
    case .right:
        // Dest must be to the right: its left edge after source's right edge
        result = dest.minX >= source.maxX
        debugLog("         isCandidate RIGHT: dest.minX(\(String(format: "%.1f", dest.minX))) >= source.maxX(\(String(format: "%.1f", source.maxX))) = \(result)")
    case .up:
        // Dest must be above: its bottom edge before source's top edge
        result = dest.maxY <= source.minY
        debugLog("         isCandidate UP: dest.maxY(\(String(format: "%.1f", dest.maxY))) <= source.minY(\(String(format: "%.1f", source.minY))) = \(result)")
    case .down:
        // Dest must be below: its top edge after source's bottom edge
        result = dest.minY >= source.maxY
        debugLog("         isCandidate DOWN: dest.minY(\(String(format: "%.1f", dest.minY))) >= source.maxY(\(String(format: "%.1f", source.maxY))) = \(result)")
    }
    return result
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

/// Calculate weighted distance: prioritize major axis (13:1 ratio like Android)
/// Combined with 10x beam bonus to favor well-aligned elements
private func getWeightedDistanceFor(_ majorAxisDistance: CGFloat, _ minorAxisDistance: CGFloat) -> CGFloat {
    return 13 * majorAxisDistance * majorAxisDistance + minorAxisDistance * minorAxisDistance
}

/// Is rect1 a better candidate than rect2 for a focus search in a particular direction?
/// This is the core routine that determines the order of focus searching
private func isBetterCandidate(_ direction: NavigationDirection, _ source: CGRect, _ rect1: CGRect, _ rect2: CGRect, _ index1: Int, _ index2: Int) -> Bool {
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
    let minorDist1 = minorAxisDistance(direction, source, rect1)
    let minorDist2 = minorAxisDistance(direction, source, rect2)

    debugLog("      Comparing [\(index1)] vs [\(index2)]:")
    debugLog("         [\(index1)] major=\(String(format: "%.1f", majorDist1)) minor=\(String(format: "%.1f", minorDist1))")
    debugLog("         [\(index2)] major=\(String(format: "%.1f", majorDist2)) minor=\(String(format: "%.1f", minorDist2))")

    // Adjacent elements (touching) only get priority if they also have beam overlap
    // This prevents elements that barely touch but are far away on minor axis from winning
    let rect1InBeam = beamsOverlap(direction, source, rect1)
    let rect2InBeam = beamsOverlap(direction, source, rect2)

    // If rect1 is adjacent AND in beam, but rect2 is not adjacent, rect1 wins
    if majorDist1 == 0 && rect1InBeam && majorDist2 > 0 {
        debugLog("         → [\(index1)] WINS (adjacent + in beam)")
        return true
    }

    // If rect2 is adjacent AND in beam, but rect1 is not adjacent, rect1 loses
    if majorDist2 == 0 && rect2InBeam && majorDist1 > 0 {
        debugLog("         → [\(index2)] WINS (adjacent + in beam)")
        return false
    }

    // For non-adjacent elements, use weighted distance with beam bonus
    // Being in the beam gives a 20x advantage (divides effective distance by 20)
    var dist1 = getWeightedDistanceFor(majorDist1, minorDist1)
    var dist2 = getWeightedDistanceFor(majorDist2, minorDist2)

    debugLog("         [\(index1)] inBeam=\(rect1InBeam) weightedDist=\(String(format: "%.1f", dist1))")
    debugLog("         [\(index2)] inBeam=\(rect2InBeam) weightedDist=\(String(format: "%.1f", dist2))")

    // Apply beam bonus (20x advantage = divide distance by 20)
    if rect1InBeam {
        dist1 = dist1 / 20.0
    }
    if rect2InBeam {
        dist2 = dist2 / 20.0
    }

    debugLog("         [\(index1)] finalDist=\(String(format: "%.1f", dist1))")
    debugLog("         [\(index2)] finalDist=\(String(format: "%.1f", dist2))")
    debugLog("         → [\(dist1 < dist2 ? index1 : index2)] WINS")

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
    var bestCandidateIndex = -1

    for (index, element) in elements.enumerated() {
        // Skip current element
        if index == currentIndex {
            continue
        }

        let candidateRect = element.frame
        candidatesChecked += 1

        debugLog("   Candidate [\(index)]: '\(element.title)' frame=\(candidateRect)")
        let isValidCandidate = isCandidate(sourceRect, candidateRect, direction)
        debugLog("      isCandidate=\(isValidCandidate)")

        if isBetterCandidate(direction, sourceRect, candidateRect, bestCandidateRect, index, bestCandidateIndex) {
            bestCandidateRect = candidateRect
            closestIndex = index
            bestCandidateIndex = index
            debugLog("   ✓ New best: [\(index)] '\(element.title)'")
        }
    }

    return closestIndex
}
