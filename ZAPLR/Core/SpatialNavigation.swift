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
/// A rect is a candidate if it's at least partially in the given direction from source
private func isCandidate(_ source: CGRect, _ dest: CGRect, _ direction: NavigationDirection) -> Bool {
    switch direction {
    case .left:
        return (source.minX > dest.maxX || source.maxX >= dest.maxX)
            && source.minX > dest.minX
    case .right:
        return (source.maxX < dest.minX || source.minX <= dest.minX)
            && source.maxX < dest.maxX
    case .up:
        return (source.minY > dest.maxY || source.maxY >= dest.maxY)
            && source.minY > dest.minY
    case .down:
        return (source.maxY < dest.minY || source.minY <= dest.minY)
            && source.maxY < dest.maxY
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

    // If rect2 is in beam or rect1 is not in beam, rect1 doesn't win
    if rect2InSrcBeam || !rect1InSrcBeam {
        return false
    }

    // We know rect1 is in the beam, and rect2 is not

    // If rect1 is to the direction of source, and rect2 is not, rect1 wins
    if !isToDirectionOf(direction, source, rect2) {
        return true
    }

    // For horizontal directions, being exclusively in beam always wins
    if direction == .left || direction == .right {
        return true
    }

    // For vertical directions, beams only beat up to a point:
    // rect1 wins as long as rect2 isn't completely closer
    return majorAxisDistance(direction, source, rect1)
        < majorAxisDistanceToFarEdge(direction, source, rect2)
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

/// Calculate weighted distance: heavily prioritize major axis (13:1 ratio)
/// This is the "fudge factor" from Android - finely tuned!
private func getWeightedDistanceFor(_ majorAxisDistance: CGFloat, _ minorAxisDistance: CGFloat) -> CGFloat {
    return 13 * majorAxisDistance * majorAxisDistance + minorAxisDistance * minorAxisDistance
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

    // If rect1 is better by beam, it wins
    if beamBeats(direction, source, rect1, rect2) {
        return true
    }

    // If rect2 is better by beam, rect1 can't be better
    if beamBeats(direction, source, rect2, rect1) {
        return false
    }

    // Otherwise, compare weighted distances (major axis heavily weighted)
    let dist1 = getWeightedDistanceFor(
        majorAxisDistance(direction, source, rect1),
        minorAxisDistance(direction, source, rect1)
    )
    let dist2 = getWeightedDistanceFor(
        majorAxisDistance(direction, source, rect2),
        minorAxisDistance(direction, source, rect2)
    )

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
    for (index, element) in elements.enumerated() {
        // Skip current element
        if index == currentIndex {
            continue
        }

        let candidateRect = element.frame

        if isBetterCandidate(direction, sourceRect, candidateRect, bestCandidateRect) {
            bestCandidateRect = candidateRect
            closestIndex = index
        }
    }

    return closestIndex
}
