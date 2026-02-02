import XCTest
@testable import Zaplr

<<<<<<< HEAD
<<<<<<< HEAD
// NOTE: ElementCacheRepository was removed from codebase.
// These tests are disabled until rewritten for AccessibilityCache.
#if false

||||||| 736de4e
=======
// TODO: ElementCacheRepository was removed - these tests need updating
#if false
>>>>>>> test/swift-extraction
||||||| 736de4e
=======
// NOTE: ElementCacheRepository was removed from the codebase.
// These tests are disabled until the type is reintroduced or tests are rewritten.
#if false

>>>>>>> test/swift-ui-pure-functions
/// Unit tests for ElementCacheRepository and caching logic
final class ElementCacheTests: XCTestCase {

    var cacheRepository: ElementCacheRepository!

    override func setUp() {
        super.setUp()
        cacheRepository = ElementCacheRepository()
    }

    override func tearDown() {
        cacheRepository.clear()
        cacheRepository = nil
        super.tearDown()
    }

    // MARK: - Visible Text Cache Tests

    func testVisibleTextCacheSetAndGet() {
        let key = "test-key"
        cacheRepository.setVisibleText(key: key, value: true)

        let retrieved = cacheRepository.getVisibleText(key: key)
        XCTAssertNotNil(retrieved)
        XCTAssertEqual(retrieved, true)
    }

    func testVisibleTextCacheMiss() {
        let retrieved = cacheRepository.getVisibleText(key: "nonexistent-key")
        XCTAssertNil(retrieved)
    }

    func testVisibleTextCacheOverwrite() {
        let key = "test-key"
        cacheRepository.setVisibleText(key: key, value: true)
        cacheRepository.setVisibleText(key: key, value: false)

        let retrieved = cacheRepository.getVisibleText(key: key)
        XCTAssertEqual(retrieved, false)
    }

    func testVisibleTextCacheExpiration() {
        // This test would require mocking time or waiting for TTL
        // For now, we'll test that the cache respects TTL by checking expiration logic

        let key = "test-key"
        cacheRepository.setVisibleText(key: key, value: true)

        // Immediately after setting, value should be present
        XCTAssertNotNil(cacheRepository.getVisibleText(key: key))

        // Note: Full TTL testing would require dependency injection for time
        // or using a shorter TTL for testing purposes
    }

    // MARK: - Parent Role Cache Tests

    func testParentRoleCacheSetAndGet() {
        let elementHash = 12345
        cacheRepository.setParentRole(elementHash: elementHash, role: "AXButton")

        let retrieved = cacheRepository.getParentRole(elementHash: elementHash)
        XCTAssertNotNil(retrieved)
        XCTAssertEqual(retrieved, "AXButton")
    }

    func testParentRoleCacheWithNilValue() {
        let elementHash = 12345
        cacheRepository.setParentRole(elementHash: elementHash, role: nil)

        let retrieved = cacheRepository.getParentRole(elementHash: elementHash)
        // Should return the cached nil value (not missing)
        // This is a tricky case - need to verify behavior
        XCTAssertNotNil(retrieved)
    }

    func testParentRoleCacheMiss() {
        let retrieved = cacheRepository.getParentRole(elementHash: 99999)
        XCTAssertNil(retrieved)
    }

    // MARK: - Cache Clearing Tests

    func testClearRemovesAllCachedData() {
        // Populate cache
        cacheRepository.setVisibleText(key: "key1", value: true)
        cacheRepository.setVisibleText(key: "key2", value: false)
        cacheRepository.setParentRole(elementHash: 111, role: "AXButton")
        cacheRepository.setParentRole(elementHash: 222, role: "AXLink")

        // Verify data is present
        XCTAssertNotNil(cacheRepository.getVisibleText(key: "key1"))
        XCTAssertNotNil(cacheRepository.getParentRole(elementHash: 111))

        // Clear cache
        cacheRepository.clear()

        // Verify all data is removed
        XCTAssertNil(cacheRepository.getVisibleText(key: "key1"))
        XCTAssertNil(cacheRepository.getVisibleText(key: "key2"))
        XCTAssertNil(cacheRepository.getParentRole(elementHash: 111))
        XCTAssertNil(cacheRepository.getParentRole(elementHash: 222))
    }

    // MARK: - Bundle ID Change Detection Tests

    func testClearIfNeededWithSameBundleID() {
        let bundleID = "com.apple.Safari"

        // First call should clear and return true
        let firstClear = cacheRepository.clearIfNeeded(for: bundleID)
        XCTAssertTrue(firstClear)

        // Add some data
        cacheRepository.setVisibleText(key: "test", value: true)

        // Second call with same bundle ID should not clear
        let secondClear = cacheRepository.clearIfNeeded(for: bundleID)
        XCTAssertFalse(secondClear)

        // Data should still be present
        XCTAssertNotNil(cacheRepository.getVisibleText(key: "test"))
    }

    func testClearIfNeededWithDifferentBundleID() {
        let bundleID1 = "com.apple.Safari"
        let bundleID2 = "com.google.Chrome"

        // First call
        _ = cacheRepository.clearIfNeeded(for: bundleID1)
        cacheRepository.setVisibleText(key: "test", value: true)

        // Switch to different bundle ID should clear
        let cleared = cacheRepository.clearIfNeeded(for: bundleID2)
        XCTAssertTrue(cleared)

        // Data should be removed
        XCTAssertNil(cacheRepository.getVisibleText(key: "test"))
    }

    func testClearIfNeededWithNilBundleID() {
        // Set initial bundle ID
        _ = cacheRepository.clearIfNeeded(for: "com.apple.Safari")
        cacheRepository.setVisibleText(key: "test", value: true)

        // Switch to nil bundle ID should clear
        let cleared = cacheRepository.clearIfNeeded(for: nil)
        XCTAssertTrue(cleared)

        // Data should be removed
        XCTAssertNil(cacheRepository.getVisibleText(key: "test"))
    }

    // MARK: - Cache Size Tests

    func testCacheHandlesMultipleEntries() {
        // Add many entries to test cache capacity
        for i in 0..<100 {
            cacheRepository.setVisibleText(key: "key-\(i)", value: i % 2 == 0)
            cacheRepository.setParentRole(elementHash: i, role: "Role-\(i)")
        }

        // Verify random samples
        XCTAssertNotNil(cacheRepository.getVisibleText(key: "key-50"))
        XCTAssertNotNil(cacheRepository.getParentRole(elementHash: 75))
        XCTAssertEqual(cacheRepository.getVisibleText(key: "key-50"), true)
        XCTAssertEqual(cacheRepository.getParentRole(elementHash: 75), "Role-75")
    }

    // MARK: - Thread Safety Tests

    func testCacheConcurrentAccess() {
        let expectation = XCTestExpectation(description: "Concurrent cache access")
        expectation.expectedFulfillmentCount = 100

        // Simulate concurrent access from multiple threads
        DispatchQueue.concurrentPerform(iterations: 100) { i in
            cacheRepository.setVisibleText(key: "concurrent-\(i)", value: true)
            _ = cacheRepository.getVisibleText(key: "concurrent-\(i)")
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 5.0)

        // Verify some entries are present
        XCTAssertNotNil(cacheRepository.getVisibleText(key: "concurrent-50"))
    }

    // MARK: - Cache Key Generation Tests

    func testDifferentKeysForDifferentValues() {
        cacheRepository.setVisibleText(key: "key1", value: true)
        cacheRepository.setVisibleText(key: "key2", value: false)

        XCTAssertEqual(cacheRepository.getVisibleText(key: "key1"), true)
        XCTAssertEqual(cacheRepository.getVisibleText(key: "key2"), false)
    }

    func testCacheIsolationBetweenTypes() {
        // Ensure visible text cache and parent role cache are independent
        cacheRepository.setVisibleText(key: "shared-key", value: true)
        cacheRepository.setParentRole(elementHash: 12345, role: "AXButton")

        // Both should be independently retrievable
        XCTAssertNotNil(cacheRepository.getVisibleText(key: "shared-key"))
        XCTAssertNotNil(cacheRepository.getParentRole(elementHash: 12345))

        // Clearing one shouldn't affect the other (if we had separate clear methods)
        cacheRepository.clear() // Currently clears all

        XCTAssertNil(cacheRepository.getVisibleText(key: "shared-key"))
        XCTAssertNil(cacheRepository.getParentRole(elementHash: 12345))
    }
}
<<<<<<< HEAD
<<<<<<< HEAD

#endif
||||||| 736de4e
=======
#endif
>>>>>>> test/swift-extraction
||||||| 736de4e
=======

#endif
>>>>>>> test/swift-ui-pure-functions
