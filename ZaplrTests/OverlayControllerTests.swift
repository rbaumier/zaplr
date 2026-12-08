import AppKit
import XCTest
@testable import Zaplr

/// Extractions that land only when the test resumes them, delivered in call order.
private final class PendingScans: Sendable {
    struct Request: Sendable {
        let app: NSRunningApplication
        let land: CheckedContinuation<Result<[UIElement], AccessibilityError>, Never>
    }

    let requests: AsyncStream<Request>
    private let continuation: AsyncStream<Request>.Continuation

    init() { (requests, continuation) = AsyncStream.makeStream(of: Request.self) }

    func extract(_ app: NSRunningApplication) async -> Result<[UIElement], AccessibilityError> {
        await withCheckedContinuation { continuation.yield(Request(app: app, land: $0)) }
    }
}

@MainActor
final class OverlayControllerTests: XCTestCase {
    private let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock")[0]

    /// Covers every screen, so the overlay's screen filter keeps it.
    private func onScreen(_ title: String, role: String = "AXTextField") -> UIElement {
        element(title, role: role, x: -50_000, y: -50_000, width: 100_000, height: 100_000)
    }

    func testStaleScanIsDropped() async {
        let scans = PendingScans()
        var requests = scans.requests.makeAsyncIterator()
        let overlay = OverlayController(extract: { await scans.extract($0) })
        overlay.show(targetApp: dock)
        let stale = await requests.next()!
        let staleScan = overlay.scan
        overlay.rescan()
        let current = await requests.next()!

        current.land.resume(returning: .success([onScreen("Current")]))
        await overlay.scan?.value
        stale.land.resume(returning: .success([onScreen("Stale")]))
        await staleScan?.value

        XCTAssertEqual(overlay.results.map(\.title), ["Current"])
    }

    func testRescanDropsThePreviousElementsBeforeTheScanLands() async {
        let scans = PendingScans()
        var requests = scans.requests.makeAsyncIterator()
        let overlay = OverlayController(extract: { await scans.extract($0) })
        overlay.show(targetApp: dock)
        await requests.next()!.land.resume(returning: .success([onScreen("Old")]))
        await overlay.scan?.value
        XCTAssertEqual(overlay.results.map(\.title), ["Old"])

        overlay.show(targetApp: dock)
        _ = await requests.next()
        overlay.search("Old")
        overlay.setFilterMode(.all)

        XCTAssertEqual(overlay.results.count, 0, "a rescan in flight must not act on the previous scan's frames")
    }

    func testFailedRescanLeavesNoBoxesBehindTheError() async {
        let scans = PendingScans()
        var requests = scans.requests.makeAsyncIterator()
        let overlay = OverlayController(extract: { await scans.extract($0) })
        overlay.show(targetApp: dock)
        await requests.next()!.land.resume(returning: .success([onScreen("Old")]))
        await overlay.scan?.value

        overlay.rescan()
        await requests.next()!.land.resume(returning: .failure(.permissionDenied))
        await overlay.scan?.value
        overlay.setFilterMode(.input)

        XCTAssertEqual(overlay.error, .permissionDenied)
        XCTAssertEqual(overlay.results.count, 0)
    }

    func testFilterSwitchRefiltersWithoutRescanning() async {
        let scans = PendingScans()
        var requests = scans.requests.makeAsyncIterator()
        let overlay = OverlayController(extract: { await scans.extract($0) })
        overlay.show(targetApp: dock)
        await requests.next()!.land.resume(returning: .success([onScreen("Field"), onScreen("Button", role: "AXButton")]))
        await overlay.scan?.value

        overlay.setFilterMode(.input)
        XCTAssertNil(overlay.scan, "no extraction may start")
        XCTAssertEqual(overlay.results.map(\.title), ["Field"])
        overlay.setFilterMode(.all)
        XCTAssertEqual(Set(overlay.results.map(\.title)), ["Field", "Button"])
    }

    func testEmptyQueryShowsEveryElementUncapped() async {
        let scans = PendingScans()
        var requests = scans.requests.makeAsyncIterator()
        let overlay = OverlayController(extract: { await scans.extract($0) })
        overlay.show(targetApp: dock)
        await requests.next()!.land.resume(returning: .success((1...60).map { onScreen("Item\($0)") }))
        await overlay.scan?.value

        XCTAssertEqual(overlay.results.count, 60)
        overlay.search("Item")
        XCTAssertEqual(overlay.results.count, 50, "matches are capped")
        overlay.search("")
        XCTAssertEqual(overlay.results.count, 60)
        overlay.search(" ")
        XCTAssertEqual(overlay.results.count, 60, "a whitespace-only query is empty")
        overlay.search("\u{3000}")
        XCTAssertEqual(overlay.results.count, 60, "the IME's full-width space is whitespace")
    }

    func testElementsOffTheOverlayScreenAreDropped() async {
        let scans = PendingScans()
        var requests = scans.requests.makeAsyncIterator()
        let overlay = OverlayController(extract: { await scans.extract($0) })
        overlay.show(targetApp: dock)
        let farAway = element("Elsewhere", x: 1_000_000, y: 1_000_000, width: 50, height: 20)
        await requests.next()!.land.resume(returning: .success([onScreen("Here"), farAway]))
        await overlay.scan?.value

        XCTAssertEqual(overlay.results.map(\.title), ["Here"])
    }

    func testHotkeyFromZaplrTargetsTheLastExternalApp() async {
        let scans = PendingScans()
        var requests = scans.requests.makeAsyncIterator()
        let overlay = OverlayController(extract: { await scans.extract($0) })
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didActivateApplicationNotification, object: NSWorkspace.shared,
                                                   userInfo: [NSWorkspace.applicationUserInfoKey: dock])
        overlay.show(targetApp: .current)

        let request = await requests.next()!
        XCTAssertEqual(request.app.processIdentifier, dock.processIdentifier)
        request.land.resume(returning: .success([]))
        await overlay.scan?.value
    }

    /// A visible overlay over the Dock, recording the apps it activates.
    private func visibleOverlay(isZaplrActive: Bool = false, activated: @escaping (NSRunningApplication) -> Void) -> OverlayController {
        let overlay = OverlayController(extract: { _ in .success([]) }, activate: activated, isZaplrActive: { isZaplrActive })
        overlay.show(targetApp: dock)
        return overlay
    }

    /// A visible overlay over the Dock showing a left and a right element, recording the elements Escape focuses.
    private func overlayWithResults(focused: @escaping (UIElement) -> Void) async -> OverlayController {
        let scans = PendingScans()
        var requests = scans.requests.makeAsyncIterator()
        let overlay = OverlayController(extract: { await scans.extract($0) }, activate: { _ in }, focus: focused)
        overlay.show(targetApp: dock)
        let left = element("Left", x: -50_000, y: -50_000, width: 50_100, height: 100_000)
        let right = element("Right", x: 100, y: -50_000, width: 50_000, height: 100_000)
        await requests.next()!.land.resume(returning: .success([left, right]))
        await overlay.scan?.value
        return overlay
    }

    func testLeavingForAnotherAppDoesNotReactivateTheTarget() {
        var activated: [NSRunningApplication] = []
        let overlay = visibleOverlay { activated.append($0) }

        NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)

        XCTAssertFalse(overlay.isVisible)
        XCTAssertEqual(activated, [], "the app the user switched to must stay frontmost")
    }

    func testAnotherZaplrWindowTakingKeyHidesWithoutReactivating() {
        var activated: [NSRunningApplication] = []
        let overlay = visibleOverlay { activated.append($0) }

        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: NSWindow())

        XCTAssertFalse(overlay.isVisible)
        XCTAssertEqual(activated, [])
    }

    func testEscapeReactivatesTheTarget() {
        var activated: [NSRunningApplication] = []
        let overlay = visibleOverlay { activated.append($0) }

        overlay.hideAndFocusSelected()

        XCTAssertFalse(overlay.isVisible)
        XCTAssertEqual(activated.map(\.processIdentifier), [dock.processIdentifier])
    }

    func testPlainEscapeCancelsWithoutMovingFocus() async {
        var focused: [String] = []
        let overlay = await overlayWithResults { focused.append($0.title) }

        overlay.search(" ")
        overlay.hideAndFocusSelected()

        XCTAssertFalse(overlay.isVisible)
        XCTAssertEqual(focused, [], "the first result was never chosen")
    }

    func testEscapeAfterTypingFocusesTheSelectedMatch() async {
        var focused: [String] = []
        let overlay = await overlayWithResults { focused.append($0.title) }

        overlay.search("Right")
        overlay.hideAndFocusSelected()

        XCTAssertEqual(focused, ["Right"])
    }

    func testEscapeAfterArrowsFocusesTheSelectedElement() async {
        var focused: [String] = []
        let overlay = await overlayWithResults { focused.append($0.title) }

        overlay.moveSelection(.right)
        overlay.hideAndFocusSelected()

        XCTAssertEqual(focused, ["Right"])
    }

    func testScrollOutsideReactivatesTheTarget() {
        for event in [NSEvent.EventType.scrollWheel, .swipe] {
            var activated: [NSRunningApplication] = []
            let overlay = visibleOverlay { activated.append($0) }

            overlay.hide(afterOutside: event)

            XCTAssertFalse(overlay.isVisible)
            XCTAssertEqual(activated.map(\.processIdentifier), [dock.processIdentifier], "\(event)")
            XCTAssertNil(overlay.outsideClickFollowUp)
        }
    }

    func testClickThatActivatedAnotherAppLeavesFocusThere() async {
        for click in [NSEvent.EventType.leftMouseDown, .rightMouseDown, .otherMouseDown] {
            var activated: [NSRunningApplication] = []
            let overlay = visibleOverlay(isZaplrActive: false) { activated.append($0) }

            overlay.hide(afterOutside: click)
            XCTAssertFalse(overlay.isVisible)
            await overlay.outsideClickFollowUp?.value

            XCTAssertEqual(activated, [], "\(click)")
        }
    }

    func testClickThatActivatedNoAppReactivatesTheTarget() async {
        var activated: [NSRunningApplication] = []
        let overlay = visibleOverlay(isZaplrActive: true) { activated.append($0) }

        overlay.hide(afterOutside: .leftMouseDown)
        XCTAssertEqual(activated, [], "the clicked app gets time to activate first")
        await overlay.outsideClickFollowUp?.value

        XCTAssertEqual(activated.map(\.processIdentifier), [dock.processIdentifier])
    }

    func testHotkeyRightAfterAnOutsideClickKeepsTheNewOverlay() async {
        var activated: [NSRunningApplication] = []
        let overlay = visibleOverlay(isZaplrActive: true) { activated.append($0) }

        overlay.hide(afterOutside: .leftMouseDown)
        let followUp = overlay.outsideClickFollowUp
        overlay.show(targetApp: dock)
        await followUp?.value

        XCTAssertTrue(overlay.isVisible)
        XCTAssertEqual(activated, [])
    }

    func testRetryClearsTheErrorWhileScanning() async {
        let scans = PendingScans()
        var requests = scans.requests.makeAsyncIterator()
        let overlay = OverlayController(extract: { await scans.extract($0) })
        overlay.show(targetApp: dock)
        await requests.next()!.land.resume(returning: .failure(.notResponding))
        await overlay.scan?.value
        XCTAssertEqual(overlay.error, .notResponding)

        overlay.rescan()

        XCTAssertNil(overlay.error, "the old error must not stay on screen during the retry")
        XCTAssertNotNil(overlay.scan, "the panel shows the scanning state")
        await requests.next()!.land.resume(returning: .success([]))
        await overlay.scan?.value
    }

    func testPanelStaysInsideTheVisibleFrame() {
        let visible = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let size = CGSize(width: 300, height: 70)
        XCTAssertEqual(OverlayController.panelFrame(size: size, centeredOn: CGPoint(x: 500, y: 400), within: visible), CGRect(x: 350, y: 365, width: 300, height: 70))
        XCTAssertEqual(OverlayController.panelFrame(size: size, centeredOn: CGPoint(x: 10, y: 790), within: visible), CGRect(x: 0, y: 730, width: 300, height: 70))
        XCTAssertEqual(OverlayController.panelFrame(size: size, centeredOn: CGPoint(x: 990, y: 5), within: visible), CGRect(x: 700, y: 0, width: 300, height: 70))
    }
}
