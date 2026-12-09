import BitChordCore
import XCTest
@testable import BitChord

final class RadioMixTests: XCTestCase {
    private func mix(_ title: String) -> ShelfItem {
        ShelfItem(title: title, subtitle: "", thumbnailUrl: nil, videoId: nil, browseId: "VL\(title)")
    }

    func testMixesSortIntoStationsYourMixesAndMoodRows() {
        let sections = MixSections([
            "Liked Music", "Melancholy Heartstrings", "Feel Good Mix 2", "My Supermix", "Chill Mix 1",
            "Feel Good Supermix", "Feel Good Mix 1", "Discover Mix", "My Supermix",
        ].map(mix))
        XCTAssertEqual(sections.stations.map(\.title), ["My Supermix", "Discover Mix", "Liked Music"])
        XCTAssertEqual(sections.yours.map(\.title), ["Melancholy Heartstrings"])
        XCTAssertEqual(sections.moods.map(\.name), ["Feel Good", "Chill"])
        XCTAssertEqual(sections.moods.first?.items.map(\.title), ["Feel Good Supermix", "Feel Good Mix 1", "Feel Good Mix 2"])
    }

    func testNoMixesIsEmpty() {
        XCTAssertTrue(MixSections([]).isEmpty)
    }
}
