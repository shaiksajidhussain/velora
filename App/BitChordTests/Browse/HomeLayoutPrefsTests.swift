import BitChordCore
import XCTest
@testable import BitChord

@MainActor
final class HomeLayoutPrefsTests: XCTestCase {
    private func prefs() -> HomeLayoutPrefs {
        let suite = UserDefaults(suiteName: "HomeLayoutPrefsTests-\(UUID().uuidString)")!
        return HomeLayoutPrefs(defaults: suite)
    }

    private func shelves(_ titles: String...) -> [HomeShelf] { titles.map { HomeShelf(title: $0, items: []) } }

    func testUntouchedHomeKeepsTheFeedsOrder() {
        let all = shelves("A", "B", "C")
        XCTAssertEqual(prefs().arranged(all).map(\.title), ["A", "B", "C"])
    }

    func testTheListenersOrderWinsAndRemovedShelvesGo() {
        let p = prefs()
        p.save(shown: ["C", "A"], removed: ["B"])
        XCTAssertEqual(p.arranged(shelves("A", "B", "C")).map(\.title), ["C", "A"])
    }

    func testANewShelfFollowsTheArrangedOnes() {
        let p = prefs()
        p.save(shown: ["C", "A"], removed: [])
        XCTAssertEqual(p.arranged(shelves("A", "N1", "C", "N2")).map(\.title), ["C", "A", "N1", "N2"])
    }

    func testResetBringsBackTheFeedsOrder() {
        let p = prefs()
        p.save(shown: ["B"], removed: ["A"])
        p.reset()
        XCTAssertFalse(p.isCustomised)
        XCTAssertEqual(p.arranged(shelves("A", "B")).map(\.title), ["A", "B"])
    }
}
