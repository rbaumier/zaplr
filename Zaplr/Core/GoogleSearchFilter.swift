import ApplicationServices
import Foundation

/// Google results are `<a><h3>Title</h3>…</a>`: target the heading, drop what sits inside the result link,
/// and list results first (top to bottom) so ⌘1 is the first result.
enum GoogleSearchFilter {
    /// A results page: a `google` host label (www.google.com, google.co.uk…) and the `/search` path.
    static func applies(to url: String?) -> Bool {
        guard let url, let components = URLComponents(string: url), let host = components.host?.lowercased() else { return false }
        return host.split(separator: ".").contains("google") && components.path == "/search"
    }

    static func apply(_ elements: [UIElement]) -> [UIElement] {
        let results: [(link: UIElement, heading: UIElement)] = elements.compactMap { element in
            guard element.role == "AXLink", let heading = headingChild(of: element) else { return nil }
            return (element, heading)
        }
        guard !results.isEmpty else { return elements }

        let others = elements.filter { element in
            !results.contains { $0.link.isSame(as: element) || $0.link.frame.contains(element.frame) }
        }
        return results.map(\.heading).sorted { $0.frame.minY < $1.frame.minY } + others
    }

    private static func headingChild(of link: UIElement) -> UIElement? {
        guard let axElement = link.axElement,
              let heading = AX.children(axElement).first(where: { AX.role($0) == "AXHeading" }) else { return nil }
        return ElementFactory.element(
            heading,
            title: AX.string(heading, kAXTitleAttribute) ?? "",
            role: "AXHeading",
            frame: AX.frame(heading),
            isFromMainContent: link.isFromMainContent,
            children: AX.children(heading)
        )
    }
}
