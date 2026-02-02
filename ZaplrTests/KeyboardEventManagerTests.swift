import XCTest
@testable import Zaplr

final class KeyboardEventManagerTests: XCTestCase {

    var manager: KeyboardEventManager!

    override func setUp() {
        super.setUp()
        manager = KeyboardEventManager.shared
        manager.reset()
    }

    override func tearDown() {
        manager.reset()
        manager = nil
        super.tearDown()
    }

    // MARK: - Default state

    func testDefaultStateDoesNotIntercept() {
        XCTAssertFalse(manager.shouldInterceptShortcuts())
    }

    func testDefaultStateProperties() {
        XCTAssertFalse(manager.isPreferencesOpen)
        XCTAssertFalse(manager.isOverlayVisible)
    }

    // MARK: - shouldInterceptShortcuts

    func testShouldInterceptWhenOverlayVisibleAndPrefsNotOpen() {
        manager.setOverlayVisible(true)
        manager.setPreferencesOpen(false)

        XCTAssertTrue(manager.shouldInterceptShortcuts())
    }

    func testShouldNotInterceptWhenPrefsOpen() {
        manager.setOverlayVisible(true)
        manager.setPreferencesOpen(true)

        XCTAssertFalse(manager.shouldInterceptShortcuts())
    }

    func testShouldNotInterceptWhenOverlayHidden() {
        manager.setOverlayVisible(false)
        manager.setPreferencesOpen(false)

        XCTAssertFalse(manager.shouldInterceptShortcuts())
    }

    func testShouldNotInterceptWhenBothHiddenAndOpen() {
        manager.setOverlayVisible(false)
        manager.setPreferencesOpen(true)

        XCTAssertFalse(manager.shouldInterceptShortcuts())
    }

    // MARK: - shouldInterceptShortcuts(context:)

    func testShouldInterceptWithContextMatchesParameterless() {
        manager.setOverlayVisible(true)
        manager.setPreferencesOpen(false)

        let withContext = manager.shouldInterceptShortcuts(context: "test")
        let without = manager.shouldInterceptShortcuts()

        XCTAssertEqual(withContext, without)
    }

    // MARK: - State setters

    func testSetPreferencesOpen() {
        manager.setPreferencesOpen(true)
        XCTAssertTrue(manager.isPreferencesOpen)

        manager.setPreferencesOpen(false)
        XCTAssertFalse(manager.isPreferencesOpen)
    }

    func testSetOverlayVisible() {
        manager.setOverlayVisible(true)
        XCTAssertTrue(manager.isOverlayVisible)

        manager.setOverlayVisible(false)
        XCTAssertFalse(manager.isOverlayVisible)
    }

    // MARK: - Reset

    func testResetClearsAllState() {
        manager.setOverlayVisible(true)
        manager.setPreferencesOpen(true)

        manager.reset()

        XCTAssertFalse(manager.isOverlayVisible)
        XCTAssertFalse(manager.isPreferencesOpen)
        XCTAssertFalse(manager.shouldInterceptShortcuts())
    }

    func testResetIsIdempotent() {
        manager.reset()
        manager.reset()

        XCTAssertFalse(manager.isOverlayVisible)
        XCTAssertFalse(manager.isPreferencesOpen)
    }

    // MARK: - Singleton

    func testSharedIsSingleton() {
        let a = KeyboardEventManager.shared
        let b = KeyboardEventManager.shared
        XCTAssertTrue(a === b)
    }
}
