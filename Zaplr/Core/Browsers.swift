import ApplicationServices

/// Apps whose windows hold an AXWebArea and an address bar.
enum Browsers {
    static let bundleIdentifiers: Set<String> = [
        "com.apple.Safari",
        "com.google.Chrome",
        "com.microsoft.edgemac",
        "org.mozilla.firefox",
        "com.brave.Browser",
        "com.vivaldi.Vivaldi",
        "company.thebrowser.Browser", // Arc
        "company.thebrowser.dia",
        "app.zen-browser.zen",
        "net.imput.helium",
        "com.operasoftware.Opera",
        "org.chromium.Chromium",
    ]

    static func contains(_ bundleIdentifier: String?) -> Bool {
        bundleIdentifier.map(bundleIdentifiers.contains) ?? false
    }

    /// The window's AXDocument (Safari, Chrome), else its address bar: an http(s) text field outside the page.
    static func currentURL(in window: AXUIElement) -> String? {
        if let document = AX.text(window, kAXDocumentAttribute) { return document }
        var visited = 0
        return addressBarURL(in: window, visited: &visited)
    }

    private static func addressBarURL(in element: AXUIElement, visited: inout Int) -> String? {
        let nodeBudget = 300
        for child in AX.children(element) {
            guard visited < nodeBudget else { return nil }
            visited += 1
            let role = AX.role(child)
            // The page itself can be huge and never holds the address bar.
            if role == "AXWebArea" { continue }
            if role == "AXTextField", let value = AX.string(child, kAXValueAttribute),
               value.hasPrefix("http://") || value.hasPrefix("https://") {
                return value
            }
            if let url = addressBarURL(in: child, visited: &visited) { return url }
        }
        return nil
    }
}

/// Finder: rows are containers and items open on double-click.
enum Finder {
    static let bundleIdentifier = "com.apple.finder"
}
