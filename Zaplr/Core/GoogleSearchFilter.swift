import ApplicationServices
import Foundation

/// Google results are `<a><h3>Title</h3>…</a>`: target the heading, drop what sits inside the result link,
/// and list results first (top to bottom) so ⌘1 is the first result.
nonisolated enum GoogleSearchFilter {
    /// A results page: a `google` host label (www.google.com, google.co.uk…) and the `/search` path.
    static func applies(to url: String?) -> Bool {
        guard let url, let components = URLComponents(string: url), let host = components.host?.lowercased() else { return false }
        return host.split(separator: ".").contains("google") && components.path == "/search"
    }

    /// Links whose heading is not a valid target (no frame, hidden…) stay as plain links.
    static func apply(_ elements: [UIElement], deadline: Date) -> [UIElement] {
        var results: [(link: UIElement, heading: UIElement)] = []
        for link in elements where link.role == "AXLink" {
            guard !ElementExtractor.isOutOfTime(deadline) else { break }
            if let heading = heading(of: link, deadline: deadline) { results.append((link, heading)) }
        }
        guard !results.isEmpty else { return elements }

        let others = elements.filter { element in
            !results.contains { $0.link.isSame(as: element) || $0.link.frame.contains(element.frame) }
        }
        return results.map(\.heading).sorted { $0.frame.minY < $1.frame.minY } + others
    }

    private static func heading(of link: UIElement, deadline: Date) -> UIElement? {
        guard let axElement = link.axElement,
              let heading = AX.children(axElement).first(where: { AX.role($0) == "AXHeading" }) else { return nil }
        let attributes = AX.attributes(heading, ElementFactory.batchedAttributes)
        // The link's frame is already clipped to the web area, and the heading lies inside the link.
        return try? ElementFactory.make(from: heading, attributes: attributes, isWebContent: true, visibleFrame: link.frame, deadline: deadline).get()
    }
}
