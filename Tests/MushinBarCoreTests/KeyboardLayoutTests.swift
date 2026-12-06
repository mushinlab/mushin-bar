import XCTest
@testable import MushinBarCore

final class KeyboardLayoutTests: XCTestCase {
    func testMapsRussianKeysToLatin() {
        XCTAssertEqual(KeyboardLayout.latin("йц"), "qw")
        XCTAssertEqual(KeyboardLayout.latin("чсщву"), "xcode")
        XCTAssertEqual(KeyboardLayout.latin("Ыфафкш"), "Safari")
    }

    func testLeavesLatinAndOtherCharactersAlone() {
        XCTAssertEqual(KeyboardLayout.latin("Visual Studio 2"), "Visual Studio 2")
    }
}
