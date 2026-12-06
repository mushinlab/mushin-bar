import XCTest
@testable import MushinBarCore

final class HistoryTests: XCTestCase {
    func testNewItemGoesFirst() {
        XCTAssertEqual(History.recording("c", in: ["a", "b"], limit: 4), ["c", "a", "b"])
    }

    func testRepeatedItemMovesToTop() {
        XCTAssertEqual(History.recording("b", in: ["a", "b", "c"], limit: 4), ["b", "a", "c"])
    }

    func testOldestItemDropsOverLimit() {
        XCTAssertEqual(History.recording("e", in: ["a", "b", "c", "d"], limit: 4), ["e", "a", "b", "c"])
    }
}
