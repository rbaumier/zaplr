import AppKit

/// Creates arrow CAShapeLayers connecting labels to their icon highlights
enum ArrowLayerFactory {

    /// Create a curved arrow from a label rect to its associated highlight
    /// - Parameters:
    ///   - labelRect: The label layer's frame in layer coordinates
    ///   - highlight: The highlight whose icon center is the arrow target
    ///   - screenHeight: Screen height for coordinate conversion
    /// - Returns: A CAShapeLayer with the arrow path
    static func createArrowLayer(
        from labelRect: CGRect,
        to highlight: HighlightRenderer.Highlight,
        screenHeight: CGFloat
    ) -> CAShapeLayer {
        // Convert icon position to layer coords
        let iconCenterInLayerCoords = CGPoint(
            x: highlight.frame.midX,
            y: screenHeight - highlight.frame.midY
        )

        // Calculate which edge of the label is closest to the icon
        let labelCenter = CGPoint(x: labelRect.midX, y: labelRect.midY)
        let dx = iconCenterInLayerCoords.x - labelCenter.x
        let dy = iconCenterInLayerCoords.y - labelCenter.y

        // Determine edge point based on direction to icon
        var edgePoint = labelCenter
        let absX = abs(dx)
        let absY = abs(dy)

        if absX > absY {
            // Icon is more to the left or right
            if dx > 0 {
                edgePoint = CGPoint(x: labelRect.maxX, y: labelCenter.y)
            } else {
                edgePoint = CGPoint(x: labelRect.minX, y: labelCenter.y)
            }
        } else {
            // Icon is more above or below
            if dy > 0 {
                edgePoint = CGPoint(x: labelCenter.x, y: labelRect.maxY)
            } else {
                edgePoint = CGPoint(x: labelCenter.x, y: labelRect.minY)
            }
        }

        // Create curved path from edge to icon
        let path = CGMutablePath()
        path.move(to: edgePoint)

        // Calculate control point for quadratic curve
        let midX = (edgePoint.x + iconCenterInLayerCoords.x) / 2
        let midY = (edgePoint.y + iconCenterInLayerCoords.y) / 2

        // Perpendicular offset (20px to the side)
        let perpDx = -(iconCenterInLayerCoords.y - edgePoint.y)
        let perpDy = iconCenterInLayerCoords.x - edgePoint.x
        let perpLength = sqrt(perpDx * perpDx + perpDy * perpDy)

        // Guard against degenerate case where label overlaps icon
        guard perpLength > 0.001 else {
            path.addLine(to: iconCenterInLayerCoords)
            let arrowLayer = CAShapeLayer()
            arrowLayer.path = path
            arrowLayer.strokeColor = CGColor(red: 1, green: 1, blue: 1, alpha: 0.8)
            arrowLayer.fillColor = nil
            arrowLayer.lineWidth = 1.5
            return arrowLayer
        }

        let curveOffset: CGFloat = 20
        let controlPoint = CGPoint(
            x: midX + (perpDx / perpLength) * curveOffset,
            y: midY + (perpDy / perpLength) * curveOffset
        )

        path.addQuadCurve(to: iconCenterInLayerCoords, control: controlPoint)

        // Calculate arrowhead triangle at icon end (tangent to curve)
        let arrowDx = iconCenterInLayerCoords.x - controlPoint.x
        let arrowDy = iconCenterInLayerCoords.y - controlPoint.y
        let angle = atan2(arrowDy, arrowDx)
        let arrowLength: CGFloat = 8
        let arrowAngle: CGFloat = .pi / 6  // 30 degrees

        let arrowPoint1 = CGPoint(
            x: iconCenterInLayerCoords.x - arrowLength * cos(angle - arrowAngle),
            y: iconCenterInLayerCoords.y - arrowLength * sin(angle - arrowAngle)
        )
        let arrowPoint2 = CGPoint(
            x: iconCenterInLayerCoords.x - arrowLength * cos(angle + arrowAngle),
            y: iconCenterInLayerCoords.y - arrowLength * sin(angle + arrowAngle)
        )

        // Add arrowhead triangle
        path.move(to: arrowPoint1)
        path.addLine(to: iconCenterInLayerCoords)
        path.addLine(to: arrowPoint2)

        // Create shape layer
        let arrowLayer = CAShapeLayer()
        arrowLayer.path = path
        arrowLayer.strokeColor = NSColor(
            red: highlight.red,
            green: highlight.green,
            blue: highlight.blue,
            alpha: 1.0
        ).cgColor
        arrowLayer.lineWidth = 2.0
        arrowLayer.lineCap = .round
        arrowLayer.lineJoin = .round
        arrowLayer.fillColor = nil

        return arrowLayer
    }
}
