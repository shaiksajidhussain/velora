import BitChordCore
import XCTest
@testable import BitChord

final class ArtistShelvesTests: XCTestCase {
    private func item(_ title: String, _ subtitle: String = "", video: String? = nil, browse: String? = nil) -> ShelfItem {
        ShelfItem(title: title, subtitle: subtitle, thumbnailUrl: "https://example.com/\(title).jpg", videoId: video, browseId: browse)
    }

    private func page(_ name: String, sections: [HomeShelf]) -> ArtistPage {
        ArtistPage(songs: [], moreSongsBrowseId: nil, sections: sections, thumbnailUrl: "https://example.com/\(name).jpg", name: name)
    }

    func testReleasesComeNewestFirstWithJustTheYear() {
        let a = page("A", sections: [HomeShelf(title: "Albums", items: [item("Old", "Album • 2019", browse: "MPREold"), item("New", "Album • 2026", browse: "MPREnew")], subtitle: "")])
        let shelves = ArtistShelves.make(from: [a])
        XCTAssertEqual(shelves.releases.map(\.title), ["New", "Old"])
        XCTAssertEqual(shelves.releases.first?.subtitle, "2026")
    }

    func testLiveShowsComeFromSectionsNamedLiveAndNeedAVideo() {
        let a = page("A", sections: [HomeShelf(title: "Live performances", items: [item("Show", video: "v1"), item("NoVideo")], subtitle: "")])
        XCTAssertEqual(ArtistShelves.make(from: [a]).live.map(\.title), ["Show"])
    }

    func testPanelsNeedThreeTilesAndOnlyTwoAreMade() {
        let tiles = (1...4).map { item("t\($0)") }
        let pages = ["A", "B", "C"].map { page($0, sections: [HomeShelf(title: "Fans might also like", items: tiles, subtitle: "")]) }
        let shelves = ArtistShelves.make(from: pages)
        XCTAssertEqual(shelves.panels.map(\.artist), ["A", "B"])
        XCTAssertEqual(shelves.moreLike?.artist, "C")
        XCTAssertTrue(ArtistShelves.make(from: [page("D", sections: [])]).isEmpty)
    }
}
