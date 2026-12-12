import XCTest
@testable import Rivulet

final class ForkDetailBadgesTests: XCTestCase {
    func testHDR10PlusDisplaysAsHDR() {
        XCTAssertEqual(ForkDetailBadges.labels(for: ["4K", "HDR10+", "Atmos", "CC"]),
                       ["4K", "HDR", "Atmos", "CC"])
    }

    func testDolbyVisionTakesPrecedenceOverHDR10Plus() {
        XCTAssertEqual(ForkDetailBadges.labels(for: ["4K", "DV", "HDR10+", "Atmos", "SDH"]),
                       ["4K", "DV", "Atmos", "SDH"])
    }

    func testOtherBadgesKeepTheirOrderWithoutDuplicatingHDR() {
        XCTAssertEqual(ForkDetailBadges.labels(for: ["HD", "HLG", "DTS:X", "AD"]),
                       ["HD", "HLG", "DTS:X", "AD"])
        XCTAssertEqual(ForkDetailBadges.labels(for: ["4K", "HDR", "HDR10+"]), ["4K", "HDR"])
        XCTAssertEqual(ForkDetailBadges.labels(for: []), [])
    }
}
