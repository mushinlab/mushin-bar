import XCTest
@testable import MushinBarCore

final class RankerTests: XCTestCase {
    private func app(_ name: String) -> AppEntry {
        AppEntry(name: name, url: URL(fileURLWithPath: "/Applications/\(name).app"))
    }

    private lazy var apps = ["Safari", "Calculator", "Calendar", "Visual Studio Code", "Xcode", "System Settings", "Music"].map(app)

    private func names(_ query: String, recents: [String] = []) -> [String] {
        Ranker.rank(apps, query: query, recents: recents).map(\.name)
    }

    func testMatchesFromFirstLetter() {
        XCTAssertEqual(names("c"), ["Calendar", "Calculator", "Visual Studio Code", "Music", "Xcode"])
    }

    func testPrefixBeatsSubstring() {
        XCTAssertEqual(names("code").first, "Visual Studio Code")
        XCTAssertEqual(names("x").first, "Xcode")
    }

    func testInitialsAndFuzzy() {
        XCTAssertEqual(names("vsc").first, "Visual Studio Code")
        XCTAssertEqual(names("sysset").first, "System Settings")
        XCTAssertEqual(names("clcltr"), ["Calculator"])
    }

    func testNoMatchAndEmptyQuery() {
        XCTAssertEqual(names("zzz"), [])
        XCTAssertEqual(names("  "), [])
    }

    func testRecentlyLaunchedComesFirst() {
        XCTAssertEqual(names("cal").first, "Calendar")
        XCTAssertEqual(names("cal", recents: ["/Applications/Calculator.app"]).first, "Calculator")
    }

    func testRecordingMovesToFrontAndCaps() {
        let recents = (0..<25).map { "/a/\($0).app" }
        let updated = Ranker.recording("/a/7.app", in: recents)
        XCTAssertEqual(updated.first, "/a/7.app")
        XCTAssertEqual(updated.count, Ranker.maxRecents)
        XCTAssertEqual(updated.filter { $0 == "/a/7.app" }.count, 1)
    }

    func testScannerFindsSystemApps() {
        let found = AppScanner.scan().map(\.fileName)
        XCTAssertTrue(found.contains("Calculator"))
        XCTAssertTrue(found.contains("Terminal"))
        XCTAssertEqual(found.count, Set(AppScanner.scan().map(\.url.path)).count)
    }
}
