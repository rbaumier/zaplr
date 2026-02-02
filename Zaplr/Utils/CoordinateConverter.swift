import AppKit

// MARK: - Coordinate Conversion Utility

/// Utility for converting between different coordinate systems in macOS
///
/// Coordinate Systems:
/// - AXUIElement: Y=0 at TOP of screen (standard macOS)
/// - NSScreen:    Y=0 at BOTTOM of screen (OpenGL/Metal style)
struct CoordinateConverter {

    /// Convert from AXUIElement coordinates to NSScreen coordinates
    static func axToScreen(axPosition: CGPoint, size: CGSize, screenHeight: CGFloat) -> CGPoint {
        // Formula: NSScreen_Y = screen_height - AX_Y - window_height
        let screenY = screenHeight - axPosition.y - size.height
        return CGPoint(x: axPosition.x, y: screenY)
    }

    /// Convert from NSScreen coordinates to AXUIElement coordinates
    static func screenToAX(screenPosition: CGPoint, size: CGSize, screenHeight: CGFloat) -> CGPoint {
        // Inverse formula: AX_Y = screen_height - NSScreen_Y - window_height
        let axY = screenHeight - screenPosition.y - size.height
        return CGPoint(x: screenPosition.x, y: axY)
    }

    /// Get the screen height for a given screen, with safe fallbacks
    static func getScreenHeight(for screen: NSScreen? = nil) -> CGFloat {
        return screen?.frame.height ?? NSScreen.main?.frame.height ?? NSScreen.screens.first?.frame.height ?? 0
    }
}
