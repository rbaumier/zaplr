import ApplicationServices

/// Google results are `<a><h3>Title</h3>…</a>`: target the heading, drop what sits inside the result link,
/// and list results first (top to bottom) so ⌘1 is the first result.
enum GoogleSearchFilter {
    static func applies(to url: String?) -> Bool {
        guard let url else { return false }
        return url.contains("google.") && url.contains("/search")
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
        return UIElement(
            title: AX.string(heading, kAXTitleAttribute) ?? "",
            role: "AXHeading",
            frame: AX.frame(heading),
            axElement: heading,
            isFromMainContent: link.isFromMainContent
        )
    }
}
