import CoreGraphics

/// Swift entry points for the Rust library. swift-bridge 0.1 cannot pass vectors of structs,
/// so frames and label geometry travel as one vector per field.
enum Rust {
    /// Elements matching `query` (titles and aliases), best first. A query with a space searches around `focusedIndex`.
    static func search(_ query: String, in elements: [UIElement], focusedIndex: Int) -> [UIElement] {
        guard !query.isEmpty else { return elements }
        let titles = RustVec<RustString>()
        let aliases = RustVec<RustString>()
        for element in elements {
            titles.push(value: RustString(element.title))
            aliases.push(value: RustString(element.searchAliases.joined(separator: "|")))
        }
        let frames = columns(elements.map { [$0.frame.minX, $0.frame.minY, $0.frame.width, $0.frame.height] }, count: 4)
        let indices = search_with_context_bridge(RustString(query), titles, aliases, frames[0], frames[1], frames[2], frames[3], UInt(focusedIndex))
        return indices.map(Int.init).filter(elements.indices.contains).map { elements[$0] }
    }

    /// Index of the nearest frame from `current` in `direction`, or nil when there is none.
    static func neighbor(of current: Int, in frames: [CGRect], direction: NavigationDirection) -> Int? {
        let rects = columns(frames.map { [$0.minX, $0.minY, $0.width, $0.height] }, count: 4)
        let next = spatial_navigation_bridge(rects[0], rects[1], rects[2], rects[3], Int32(current), direction.rawValue)
        return next >= 0 ? Int(next) : nil
    }

    /// Places each label near its icon (`anchor` = icon center) without overlapping the others.
    /// One position per label, in input order; `isDefaultPosition` means centered on the icon.
    /// Empty when the screen size is not positive and finite.
    static func placeLabels(screenSize: CGSize, labels: [(anchor: CGPoint, iconSize: CGSize, labelSize: CGSize)]) -> [(point: CGPoint, isDefaultPosition: Bool)] {
        let fields = columns(labels.map { [$0.anchor.x, $0.anchor.y, $0.iconSize.width, $0.iconSize.height, $0.labelSize.width, $0.labelSize.height] }, count: 6)
        let positions = place_labels_bridge(screenSize.width, screenSize.height, fields[0], fields[1], fields[2], fields[3], fields[4], fields[5])
        return positions.map { (point: CGPoint(x: $0.x(), y: $0.y()), isDefaultPosition: $0.is_default_position()) }
    }

    private static func columns(_ rows: [[CGFloat]], count: Int) -> [RustVec<Double>] {
        let columns = (0..<count).map { _ in RustVec<Double>() }
        for row in rows {
            for (column, value) in zip(columns, row) { column.push(value: Double(value)) }
        }
        return columns
    }
}
