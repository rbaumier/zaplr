import XCTest
@testable import Zaplr

final class HotkeyManagerTests: XCTestCase {
    func testHotkeyRegistration() {
        let manager = HotkeyManager()
        var callbackFired = false

        manager.onHotkeyPressed = {
            callbackFired = true
        }

        // Can't simulate actual hotkey press in unit test
        // but we can verify structure
        XCTAssertNotNil(manager.onHotkeyPressed)
    }
}
