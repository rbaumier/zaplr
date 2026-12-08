import CoreGraphics

/// Swift entry points for the Rust library. swift-bridge 0.1 cannot pass vectors of structs,
/// so frames and label geometry travel as one vector per field.
enum Rust {
    private static let frameFields: [KeyPath<CGRect, CGFloat>] = [\.minX, \.minY, \.width, \.height]

    /// Search over one element list: texts are normalized once here, not on every keystroke.
    final class SearchIndex {
        private let index: RustSearchIndex

        init(_ elements: [UIElement]) {
            let titles = RustVec<RustString>()
            let aliases = RustVec<RustString>()
            let aliasCounts = RustVec<UInt>()
            for element in elements {
                titles.push(value: RustString(element.title))
                for alias in element.searchAliases { aliases.push(value: RustString(alias)) }
                aliasCounts.push(value: UInt(element.searchAliases.count))
            }
            let frames = Rust.columns(elements.map(\.frame), Rust.frameFields)
            index = RustSearchIndex(titles, aliases, aliasCounts, frames[0], frames[1], frames[2], frames[3])
        }

        /// Indices of the elements matching `query` (titles and aliases), best first; every index, in order, for a blank query.
        /// "parent child" first looks for `child` next to the best match for `parent`, then ranks the whole query.
        func search(_ query: String) -> [Int] {
            index.search(query).map { Int($0) }
        }
    }

    // TODO: delete at merge; OverlayController switches to SearchIndex in the same round.
    static func search(_ query: String, in elements: [UIElement], focusedIndex _: Int?) -> [Int] {
        SearchIndex(elements).search(query)
    }

    /// Index of the nearest element from `current` in `direction`, or nil when there is none.
    /// Without `current`, starts from a corner.
    static func neighbor(of current: Int?, in elements: [UIElement], direction: NavigationDirection) -> Int? {
        let frames = columns(elements.map(\.frame), frameFields)
        let next = spatial_navigation_bridge(frames[0], frames[1], frames[2], frames[3], current.flatMap(UInt.init(exactly:)), direction)
        return next.map { Int($0) }
    }

    typealias LabelInput = (anchor: CGPoint, iconSize: CGSize, labelSize: CGSize)

    /// Places each label near its icon (`anchor` = icon center) without overlapping the others.
    /// One position per label, in input order; `isDefaultPosition` means centered on the icon.
    /// Empty when the screen size is not positive and finite.
    static func placeLabels(screenSize: CGSize, labels: [LabelInput]) -> [(point: CGPoint, isDefaultPosition: Bool)] {
        let fields = columns(labels, [\LabelInput.anchor.x, \.anchor.y, \.iconSize.width, \.iconSize.height, \.labelSize.width, \.labelSize.height])
        let positions = place_labels_bridge(screenSize.width, screenSize.height, fields[0], fields[1], fields[2], fields[3], fields[4], fields[5])
        return positions.map { (point: CGPoint(x: $0.x(), y: $0.y()), isDefaultPosition: $0.is_default_position()) }
    }

    /// One Rust vector per field, in `fields` order.
    private static func columns<Row>(_ rows: [Row], _ fields: [KeyPath<Row, CGFloat>]) -> [RustVec<Double>] {
        fields.map { field in
            let column = RustVec<Double>()
            for row in rows { column.push(value: Double(row[keyPath: field])) }
            return column
        }
    }
}
