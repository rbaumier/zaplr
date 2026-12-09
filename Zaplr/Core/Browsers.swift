import ApplicationServices
import Foundation

/// Apps whose windows hold an AXWebArea and an address bar.
nonisolated enum Browsers {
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
    static func currentURL(in window: AXUIElement, deadline: Date) -> String? {
        if let document = AX.text(window, kAXDocumentAttribute) { return document }
        var budget = NodeBudget(nodes: 300, deadline: deadline)
        return addressBarURL(in: window, budget: &budget)
    }

    private static func addressBarURL(in element: AXUIElement, budget: inout NodeBudget) -> String? {
        for child in AX.children(element) {
            guard budget.spend() else { return nil }
            let role = AX.role(child)
            // The page itself can be huge and never holds the address bar.
            if role == "AXWebArea" { continue }
            if role == "AXTextField", let value = AX.string(child, kAXValueAttribute),
               value.hasPrefix("http://") || value.hasPrefix("https://") {
                return value
            }
            if let url = addressBarURL(in: child, budget: &budget) { return url }
        }
        return nil
    }
}

/// Finder: rows are containers and items open on double-click.
enum Finder {
    static let bundleIdentifier = "com.apple.finder"
}
