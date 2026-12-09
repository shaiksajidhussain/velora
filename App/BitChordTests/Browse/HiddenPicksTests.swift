import BitChordCore
import InnerTube
import XCTest
@testable import BitChord

@MainActor
final class HiddenPicksTests: XCTestCase {
    func testHiddenCardsLeaveTheShelvesAndStayHidden() {
        let name = "hidden.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        func card(_ id: String) -> ShelfItem {
            ShelfItem(title: id, subtitle: "", thumbnailUrl: nil, videoId: nil, browseId: id)
        }
        let shelves = [HomeShelf(title: "A", items: [card("VL1"), card("VL2")]),
                       HomeShelf(title: "B", items: [card("VL1")])]

        HiddenPicks(defaults: defaults).hide("VL1")
        let shown = HiddenPicks(defaults: defaults).visible(shelves)

        XCTAssertEqual(shown.map(\.title), ["A"])
        XCTAssertEqual(shown.first?.items.map(\.title), ["VL2"])
    }
}
