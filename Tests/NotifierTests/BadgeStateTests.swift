import XCTest
@testable import Notifier

final class BadgeStateTests: XCTestCase {
    func testBadgeDescriptionsDistinguishUnknownFromClear() {
        XCTAssertEqual(BadgeState.badge("12").description, "Badge: 12")
        XCTAssertEqual(BadgeState.clear.description, "No badge")
        XCTAssertEqual(BadgeState.unavailable("Not found in Dock").description, "Not found in Dock")
    }

    func testOnlyBadgedAppsAreShown() {
        XCTAssertTrue(BadgeState.badge("1").hasBadge)
        XCTAssertFalse(BadgeState.clear.hasBadge)
        XCTAssertFalse(BadgeState.unavailable("Permission required").hasBadge)
    }

    func testInvisibleModeHidesNotifierFromBothLocations() {
        XCTAssertFalse(IconLocation.hidden.showsDock)
        XCTAssertFalse(IconLocation.hidden.showsMenuBar)
    }
}
