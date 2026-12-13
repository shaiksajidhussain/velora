import BitChordCore
import XCTest
@testable import BitChord

/// The themed, Library and Monthly Pulse widgets: what the app hands them and where a tap goes.
@MainActor
final class DesignedWidgetTests: XCTestCase {
    private func library(mixes: Int) -> WidgetLibrary {
        var library = WidgetLibrary(downloadCount: 3)
        library.mixes = (0..<mixes).map { .init(title: "Mix \($0)", link: SharedConstants.openPlayerURL) }
        return library
    }

    func testEveryLibraryTileOpensAScreenTheAppKnows() {
        for tile in LibraryWidgetView.tiles(library(mixes: 0), limit: 6) {
            XCTAssertNotNil(DeepLink.parse(tile.link), tile.title)
        }
    }

    func testMixesFollowLikedAndDownloadsAndTheRestFillTheGaps() {
        let without = LibraryWidgetView.tiles(library(mixes: 0), limit: 4).map(\.title)
        XCTAssertEqual(without, [SharedStrings.widgetLikedSongs, SharedStrings.widgetDownloads,
                                 SharedStrings.widgetHistory, SharedStrings.widgetReplay])
        let with = LibraryWidgetView.tiles(library(mixes: 4), limit: 4).map(\.title)
        XCTAssertEqual(with, [SharedStrings.widgetLikedSongs, SharedStrings.widgetDownloads, "Mix 0", "Mix 1"])
    }

    func testAMixLinksToItsPageOrItsTrack() throws {
        let page = ShelfItem(title: "My Mix", subtitle: "", thumbnailUrl: nil, videoId: nil, browseId: "VLRDTMAK5uy_x")
        let link = try XCTUnwrap(WidgetPublisher.link(to: page))
        XCTAssertEqual(DeepLink.parse(link), .page(browseId: "VLRDTMAK5uy_x"))
        let song = ShelfItem(title: "Song", subtitle: "", thumbnailUrl: nil, videoId: "5NV6Rdv1a3I", browseId: nil)
        XCTAssertEqual(DeepLink.parse(try XCTUnwrap(WidgetPublisher.link(to: song))), .track(videoId: "5NV6Rdv1a3I"))
    }

    func testSavingTheSameValueAgainAsksForNoRedraw() throws {
        let suite = "bitchord.widget.data.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        let value = library(mixes: 1)
        XCTAssertTrue(WidgetStore.save(value, WidgetLibrary.defaultsKey, to: defaults))
        XCTAssertFalse(WidgetStore.save(value, WidgetLibrary.defaultsKey, to: defaults))
        XCTAssertEqual(WidgetStore.load(WidgetLibrary.self, WidgetLibrary.defaultsKey, from: defaults), value)
    }
}
