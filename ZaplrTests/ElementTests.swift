import ApplicationServices
import XCTest
@testable import Zaplr

final class ElementTests: XCTestCase {
    func testInputModeShowsOnlyTextInputs() {
        let field = element("Name", role: "AXTextField", x: 0, y: 0, width: 50, height: 20)
        let button = element("OK", x: 0, y: 0, width: 50, height: 20)
        XCTAssertTrue(button.isVisible(in: .all))
        XCTAssertFalse(button.isVisible(in: .input))
        XCTAssertTrue(field.isVisible(in: .input))
    }

    func testTextRolesAreTextInputsWhateverTheirSettability() {
        for role in ["AXTextField", "AXTextArea", "AXSearchField"] {
            XCTAssertEqual(ElementKind(role: role, subrole: nil, isValueSettable: false, isInEditableContent: false), .textInput, role)
        }
    }

    func testEditableComboBoxIsATextInput() {
        // Google's search box is `<textarea role=combobox>`: Return must focus it, and ⌥I must list it.
        XCTAssertEqual(ElementKind(role: "AXComboBox", subrole: nil, isValueSettable: true, isInEditableContent: false), .textInput)
        XCTAssertEqual(ElementKind(role: "AXComboBox", subrole: nil, isValueSettable: false, isInEditableContent: false), .popUp)
    }

    func testSettableNumericControlsAreNotTextInputs() {
        // A slider's settable value is a number: Return must click it, not focus it.
        for role in ["AXSlider", "AXIncrementor", "AXScrollBar", "AXColorWell"] {
            XCTAssertEqual(ElementKind(role: role, subrole: nil, isValueSettable: true, isInEditableContent: false), .other, role)
        }
    }

    func testControlsWithASettableStateAreNotTextInputs() {
        // Their settable value is a state (checked, selected…), not text: they stay out of ⌥I.
        XCTAssertEqual(ElementKind(role: "AXCheckBox", subrole: nil, isValueSettable: true, isInEditableContent: false), .toggle)
        XCTAssertEqual(ElementKind(role: "AXRadioButton", subrole: nil, isValueSettable: true, isInEditableContent: false), .toggle)
        XCTAssertEqual(ElementKind(role: "AXRadioButton", subrole: "AXTabButton", isValueSettable: true, isInEditableContent: false), .tab)
        XCTAssertEqual(ElementKind(role: "AXTab", subrole: nil, isValueSettable: true, isInEditableContent: false), .tab)
        XCTAssertEqual(ElementKind(role: "AXPopUpButton", subrole: nil, isValueSettable: true, isInEditableContent: false), .popUp)
        XCTAssertEqual(ElementKind(role: "AXButton", subrole: nil, isValueSettable: true, isInEditableContent: false), .button)
        XCTAssertEqual(ElementKind(role: "AXRadioGroup", subrole: nil, isValueSettable: true, isInEditableContent: false), .other)
    }

    func testOtherRolesAreTextInputsOnlyWhenSettableInsideEditableContent() {
        // Chrome's contenteditable (measured: AXGroup, settable value, AXEditableAncestor set).
        XCTAssertEqual(ElementKind(role: "AXGroup", subrole: nil, isValueSettable: true, isInEditableContent: true), .textInput)
        // Google Docs' "Font" menu button (measured in Safari: pressable AXGroup, settable empty value, no editable
        // ancestor): Return must click it, and ⌥I must not list it.
        XCTAssertEqual(ElementKind(role: "AXGroup", subrole: nil, isValueSettable: true, isInEditableContent: false), .other)
        // Chromium's native views and web splitters report a settable value outside any editable content.
        XCTAssertEqual(ElementKind(role: "AXImage", subrole: nil, isValueSettable: true, isInEditableContent: false), .other)
        XCTAssertEqual(ElementKind(role: "AXGroup", subrole: nil, isValueSettable: false, isInEditableContent: true), .other)
        XCTAssertEqual(ElementKind(role: "AXLink", subrole: nil, isValueSettable: false, isInEditableContent: false), .link)
        XCTAssertEqual(ElementKind(role: "AXMenuItem", subrole: nil, isValueSettable: false, isInEditableContent: false), .menuItem)
        XCTAssertEqual(ElementKind(role: "AXRow", subrole: nil, isValueSettable: false, isInEditableContent: false), .listItem)
    }

    func testAXReadsHappenOnlyWhenTheRoleNeedsThem() {
        var reads: [String] = []
        func settable(_ value: Bool) -> Bool { reads.append("settable"); return value }
        func editable(_ value: Bool = true) -> Bool { reads.append("editable"); return value }
        _ = ElementKind(role: "AXLink", subrole: nil, isValueSettable: settable(true), isInEditableContent: editable())
        _ = ElementKind(role: "AXTextField", subrole: nil, isValueSettable: settable(true), isInEditableContent: editable())
        XCTAssertEqual(reads, [], "each read is an IPC to the target app")
        _ = ElementKind(role: "AXComboBox", subrole: nil, isValueSettable: settable(true), isInEditableContent: editable())
        XCTAssertEqual(reads, ["settable"])
        reads = []
        // Editable content comes with the target's batched read; settability costs its own IPC.
        _ = ElementKind(role: "AXGroup", subrole: nil, isValueSettable: settable(true), isInEditableContent: editable(false))
        XCTAssertEqual(reads, ["editable"], "outside editable content the settability read is skipped")
    }

    func testMakeReadsNothingPastTheDeadline() {
        // An unanswered read would cost a messaging timeout each: past the deadline the factory gives up first.
        let attributes: [String: AnyObject] = [kAXRoleAttribute: "AXButton" as NSString]
        let result = ElementFactory.make(from: AXUIElementCreateApplication(getpid()), attributes: attributes, isWebContent: false, visibleFrame: nil, deadline: .distantPast)
        guard case .failure(.outOfTime) = result else { return XCTFail("expected outOfTime, got \(result)") }
    }

    func testNodeBudgetStopsAtItsNodeCount() {
        var budget = NodeBudget(nodes: 2, deadline: .distantFuture)
        XCTAssertEqual([budget.spend(), budget.spend(), budget.spend()], [true, true, false])
    }

    func testNodeBudgetStopsAtTheDeadline() {
        var budget = NodeBudget(nodes: 100, deadline: .distantPast)
        XCTAssertFalse(budget.spend())
    }

    /// A stopped process: AX reports `.cannotComplete` for it, as for a hung app's messaging timeout.
    private func unansweringApp() throws -> AXUIElement {
        try XCTSkipUnless(AXIsProcessTrusted(), "AX reads need the Accessibility permission")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sleep")
        process.arguments = ["60"]
        try process.run()
        let pid = process.processIdentifier
        kill(pid, SIGSTOP)
        addTeardownBlock { kill(pid, SIGKILL) }
        return AXUIElementCreateApplication(pid)
    }

    func testUnansweredBatchReadThrowsInsteadOfReadingAsEmpty() throws {
        let app = try unansweringApp()
        XCTAssertThrowsError(try AX.respondingAttributes(app, ElementFactory.batchedAttributes))
        XCTAssertEqual(AX.attributes(app, ElementFactory.batchedAttributes).count, 0)
    }

    func testUnansweredWebAreaIsNotRespondingRatherThanEmpty() throws {
        let app = try unansweringApp()
        XCTAssertThrowsError(try WebAreaExtractor.extract(from: app, visibleFrame: nil, deadline: Date().addingTimeInterval(2)))
    }

    func testOverlapRemovalMatchesThePairwiseRuleOnRandomLayouts() {
        var generator = SplitMix64(seed: 42)
        for _ in 0..<50 {
            let elements = (0..<120).map { index in
                element(
                    "\(index)",
                    role: ["AXButton", "AXGroup", "AXLink"][Int(generator.next() % 3)],
                    x: CGFloat(generator.next() % 300), y: CGFloat(generator.next() % 300),
                    width: CGFloat(generator.next() % 120 + 1), height: CGFloat(generator.next() % 60 + 1)
                )
            }
            XCTAssertEqual(WebAreaExtractor.removingOverlaps(elements).map(\.title), pairwiseRemovingOverlaps(elements).map(\.title))
        }
    }

    func testOverlapRemovalScalesToLargePages() {
        // 5,000 targets in a 50-column grid with an overlapping twin each: 1.3 s with the pairwise scan, 50 ms swept (debug build).
        let elements = (0..<5000).map { index in
            let cell = index / 2
            return element("\(index)", x: CGFloat(cell % 50) * 40 + CGFloat(index % 2), y: CGFloat(cell / 50) * 30, width: 38, height: 28)
        }
        let start = Date()
        XCTAssertEqual(WebAreaExtractor.removingOverlaps(elements).count, 2500)
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.2)
    }

    func testIdentityWithoutAXNodeIsTitleAndFrame() {
        XCTAssertTrue(element("A", x: 0, y: 0, width: 10, height: 10).isSame(as: element("A", x: 0, y: 0, width: 10, height: 10)))
        XCTAssertFalse(element("A", x: 0, y: 0, width: 10, height: 10).isSame(as: element("B", x: 0, y: 0, width: 10, height: 10)))
        XCTAssertFalse(element("A", x: 0, y: 0, width: 10, height: 10).isSame(as: element("A", x: 1, y: 0, width: 10, height: 10)))
    }

    func testOverlapKeepsTheInteractiveElement() {
        let container = element("Card", role: "AXGroup", x: 0, y: 0, width: 100, height: 40)
        let button = element("Buy", x: 0, y: 0, width: 90, height: 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([container, button]).map(\.title), ["Buy"])
    }

    func testOverlapKeepsAnyControlKindOverAContainer() {
        for role in ["AXMenuButton", "AXTab", "AXCell"] {
            let container = element("Card", role: "AXGroup", x: 0, y: 0, width: 100, height: 40)
            let control = element("Control", role: role, x: 0, y: 0, width: 90, height: 40)
            XCTAssertEqual(WebAreaExtractor.removingOverlaps([container, control]).map(\.title), ["Control"], role)
        }
    }

    func testOverlapBetweenPeersKeepsTheLarger() {
        let small = element("Small", x: 0, y: 0, width: 90, height: 40)
        let large = element("Large", x: 0, y: 0, width: 100, height: 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([small, large]).map(\.title), ["Large"])
    }

    func testSmallElementInsideLargeOneIsKept() {
        let banner = element("Banner", role: "AXGroup", x: 0, y: 0, width: 1000, height: 100)
        let link = element("Home", role: "AXLink", x: 10, y: 10, width: 60, height: 20)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([banner, link]).count, 2)
    }

    func testLightOverlapKeepsBoth() {
        let a = element("A", x: 0, y: 0, width: 100, height: 40)
        let b = element("B", x: 70, y: 0, width: 100, height: 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([a, b]).count, 2)
    }

    func testRemovedElementNoLongerRemovesOthers() {
        let card = element("Card", role: "AXGroup", x: 0, y: 0, width: 100, height: 40)
        let button = element("Buy", x: 0, y: 0, width: 85, height: 40)
        // Covered by the card, but only 79% by the button that stays.
        let badge = element("Badge", role: "AXGroup", x: 30, y: 0, width: 70, height: 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([card, button, badge]).map(\.title), ["Buy", "Badge"])
    }

    func testGoogleFilterAppliesToSearchPagesOnly() {
        XCTAssertTrue(GoogleSearchFilter.applies(to: "https://www.google.com/search?q=zaplr"))
        XCTAssertTrue(GoogleSearchFilter.applies(to: "https://www.google.fr/search?q=zaplr"))
        XCTAssertTrue(GoogleSearchFilter.applies(to: "https://google.co.uk/search?q=zaplr"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: "https://www.google.com/maps"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: "https://github.com/search?q=google.com"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: "https://www.bing.com/search?q=google.fr"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: "https://www.google.com/searchbox"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: nil))
    }

    func testSearchThroughRust() {
        let elements = [element("Hacker News", role: "AXLink", x: 0, y: 0, width: 100, height: 20), element("Submit", x: 0, y: 30, width: 60, height: 20), element("Search", role: "AXTextField", x: 0, y: 60, width: 200, height: 20, aliases: ["query"])]
        let index = Rust.SearchIndex(elements)
        XCTAssertEqual(index.search(""), [0, 1, 2])
        XCTAssertEqual(index.search("submit"), [1])
        XCTAssertEqual(index.search("query"), [2], "aliases are searchable")
        XCTAssertEqual(Rust.SearchIndex([]).search(""), [])
    }

    func testAliasContainingSeparatorStaysWhole() {
        let elements = [element("Link", role: "AXLink", x: 0, y: 0, width: 100, height: 20, aliases: ["Home|Acme", "Docs"]), element("Pricing", role: "AXLink", x: 0, y: 30, width: 100, height: 20, aliases: ["Plans"])]
        let index = Rust.SearchIndex(elements)
        XCTAssertEqual(index.search("home|acme"), [0])
        XCTAssertEqual(index.search("plans"), [1], "aliases stay with their element")
    }

    func testContextualSearchThroughRust() {
        let elements = [element("Helm 4.0", role: "AXLink", x: 0, y: 0, width: 100, height: 20), element("94 comments", role: "AXLink", x: 280, y: 23, width: 80, height: 14), element("Other", role: "AXLink", x: 0, y: 300, width: 100, height: 20), element("573 comments", role: "AXLink", x: 270, y: 300, width: 87, height: 14)]
        let index = Rust.SearchIndex(elements)
        XCTAssertEqual(index.search("helm comment"), [1])
        XCTAssertEqual(index.search("other comment"), [3])
        XCTAssertEqual(index.search("helm\u{3000}comment"), [1], "the Japanese IME separates words with U+3000")
        XCTAssertEqual(index.search("\u{3000}"), [0, 1, 2, 3], "whitespace-only is blank, as in Swift")
    }

    func testMultiWordTitleFarFromTheFirstWordMatchIsFound() {
        let elements = [element("new", role: "AXLink", x: 0, y: 10, width: 30, height: 14), element("New York Times sues over AI training", role: "AXLink", x: 0, y: 400, width: 300, height: 14)]
        let index = Rust.SearchIndex(elements)
        XCTAssertEqual(index.search("new york").first, 1)
        XCTAssertEqual(index.search("new "), index.search("new"), "a trailing space searches the trimmed query")
    }

    func testSpatialNavigationThroughRust() {
        let elements = [element("Top", x: 0, y: 0, width: 50, height: 20), element("Bottom", x: 0, y: 100, width: 50, height: 20)]
        XCTAssertEqual(Rust.neighbor(of: 0, in: elements, direction: .down), 1)
        XCTAssertNil(Rust.neighbor(of: 0, in: elements, direction: .up))
        XCTAssertEqual(Rust.neighbor(of: nil, in: elements, direction: .up), 1, "without a selection, starts from a corner")
    }

    func testPlaceLabelsKeepsColumnOrder() {
        // The second label collides with the first and moves above its icon, so its position reads every column.
        // bridge.rs `place_labels_keeps_column_order` checks that any two swapped columns change it.
        let labels = [
            (anchor: CGPoint(x: 100, y: 200), iconSize: CGSize(width: 30, height: 24), labelSize: CGSize(width: 40, height: 16)),
            (anchor: CGPoint(x: 104, y: 207), iconSize: CGSize(width: 26, height: 22), labelSize: CGSize(width: 44, height: 18)),
        ]
        let positions = Rust.placeLabels(screenSize: CGSize(width: 1000, height: 1000), labels: labels)
        XCTAssertEqual(positions.map(\.point), [CGPoint(x: 80, y: 192), CGPoint(x: 82, y: 168)])
        XCTAssertEqual(positions.map(\.isDefaultPosition), [true, false])
    }
}

/// The original O(n²) overlap rule, kept as the oracle for the sweep.
private func pairwiseRemovingOverlaps(_ elements: [UIElement]) -> [UIElement] {
    func area(_ rect: CGRect) -> CGFloat { rect.width * rect.height }
    var removed = Set<Int>()
    for i in elements.indices where !removed.contains(i) {
        for j in elements.indices.dropFirst(i + 1) where !removed.contains(j) {
            let a = elements[i], b = elements[j]
            let overlap = a.frame.intersection(b.frame)
            guard !overlap.isNull else { continue }
            let smaller = min(area(a.frame), area(b.frame))
            let larger = max(area(a.frame), area(b.frame))
            guard smaller > 0, area(overlap) / smaller > 0.8, larger <= smaller * 4 else { continue }
            let aInteractive = a.kind != .other
            let loser = aInteractive != (b.kind != .other)
                ? (aInteractive ? j : i)
                : (area(a.frame) >= area(b.frame) ? j : i)
            removed.insert(loser)
            if loser == i { break }
        }
    }
    return elements.indices.filter { !removed.contains($0) }.map { elements[$0] }
}

/// Deterministic pseudo-random numbers, so a failing layout reproduces.
private struct SplitMix64 {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
