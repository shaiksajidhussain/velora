import BitChordCore
import InnerTube
import XCTest
@testable import BitChord

final class HistoryStatsTests: XCTestCase {
    private func song(_ id: String, _ artist: String, album: String? = nil, length: String = "3:00") -> Song {
        var song = Song(videoId: id, title: id, artist: artist, thumbnailUrl: nil, durationText: length)
        song.albumName = album
        return song
    }

    func testSummarisesEveryDayAndCountsAnArtistsSongOnce() {
        let stats = HistoryStats(days: [
            .init(title: "Today", songs: [song("a", "Pritam, Arijit Singh", album: "Metro"), song("b", "Anirudh")]),
            .init(title: "Yesterday", songs: [song("a", "Pritam", album: "Metro")]),
        ])
        XCTAssertEqual(stats.songs, 2, "distinct songs")
        XCTAssertEqual(stats.estimatedMinutes, 9, "every listed play, in full")
        XCTAssertEqual(stats.artists.map(\.name), ["Pritam", "Anirudh"])
        XCTAssertEqual(stats.artists.first?.count, 1, "one song, however often it was listed")
        XCTAssertEqual(stats.albums.map(\.name), ["Metro"])
        XCTAssertEqual(stats.days.map(\.count), [2, 1])
    }

    func testNoHistoryIsEmpty() {
        XCTAssertTrue(HistoryStats(days: []).isEmpty)
    }
}
