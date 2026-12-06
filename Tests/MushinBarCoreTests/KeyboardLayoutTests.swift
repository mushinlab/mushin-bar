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

    private let pairs: [(Character, Character)] = {
        let latin = "qwertyuiop[]asdfghjkl;'zxcvbnm,./QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>?"
        let cyrillic = "йцукенгшщзхъфывапролджэячсмитьбю.ЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,"
        return Array(zip(latin, cyrillic))
    }()

    func testSwapsLatinTypedTextToCyrillic() {
        XCTAssertEqual(KeyboardLayout.swap("Ghbdtn vbh!", pairs: pairs), "Привет мир!")
    }

    func testSwapsCyrillicTypedTextToLatin() {
        XCTAssertEqual(KeyboardLayout.swap("руддщ цщкдв", pairs: pairs), "hello world")
    }

    func testPicksDirectionByMajority() {
        XCTAssertEqual(KeyboardLayout.swap("Ыфафкш", pairs: pairs), "Safari")
        XCTAssertEqual(KeyboardLayout.swap("ntrcn", pairs: pairs), "текст")
    }
}
