import AppKit

/// Creates label CATextLayers and computes their sizes
enum LabelLayerFactory {

    /// Calculate the pixel size needed for a label string
    static func calculateLabelSize(for labelText: String) -> CGSize {
        let fontSize: CGFloat = 12

        let font = NSFont.boldSystemFont(ofSize: fontSize)
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let textSize = (labelText as NSString).size(withAttributes: attributes)

        // Add padding around text (12px horizontal, 2px vertical)
        return CGSize(
            width: textSize.width + 12,
            height: textSize.height + 2
        )
    }

    /// Create a CATextLayer for a highlight label
    /// - Parameters:
    ///   - highlight: The highlight containing label text and color
    ///   - position: Position in screen coordinates (bottom-left origin)
    ///   - size: Pre-calculated label size
    ///   - screenHeight: Screen height for coordinate conversion
    /// - Returns: A configured CATextLayer, or nil if highlight has no label
    static func createLabelLayer(
        for highlight: HighlightRenderer.Highlight,
        at position: CGPoint,
        size: CGSize,
        screenHeight: CGFloat
    ) -> CATextLayer? {
        guard let labelText = highlight.label else {
            return nil
        }

        // Convert position from screen coords (bottom-left) to layer coords (top-left)
        let layerY = screenHeight - position.y - size.height

        let fontSize: CGFloat = 12

        let textLayer = CATextLayer()
        textLayer.frame = CGRect(
            x: position.x,
            y: layerY,
            width: size.width,
            height: size.height
        )
        textLayer.string = labelText
        textLayer.fontSize = fontSize
        textLayer.font = NSFont.boldSystemFont(ofSize: fontSize)
        textLayer.alignmentMode = .center
        // Black text on highlight-colored background
        textLayer.foregroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        textLayer.backgroundColor = CGColor(
            red: highlight.red,
            green: highlight.green,
            blue: highlight.blue,
            alpha: 0.8
        )
        textLayer.cornerRadius = 0
        textLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0

        return textLayer
    }
}
