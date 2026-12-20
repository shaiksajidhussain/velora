import BitChordCore
import XCTest
@testable import BitChord

/// YouTube Music lists a song twice (album track and video upload): the Top Picks pages keep one.
final class TopPicksRepeatTests: XCTestCase {
    private func song(_ id: String, _ title: String, _ artist: String, _ time: String) -> Song {
        Song(videoId: id, title: title, artist: artist, durationText: time)
    }

    func testTheSameSongTwiceKeepsTheFirst() {
        let songs = [song("a", "Sign of the Times", "Harry Styles", "5:41"),
                     song("b", "Sign of the Times", "Harry Styles", "5:42"),
                     song("c", "Those Eyes", "New West", "3:41")]
        XCTAssertEqual(TopPicks.withoutRepeats(songs).map(\.videoId), ["a", "c"])
    }

    func testTheSameArtistsInAnotherOrderAreTheSameSong() {
        let songs = [song("a", "Paro", "Aditya Rikhari & UNPLG'd", "1:11"),
                     song("b", "Paro", "UNPLG'd & Aditya Rikhari", "1:11")]
        XCTAssertEqual(TopPicks.withoutRepeats(songs).map(\.videoId), ["a"])
    }

    func testTheSameTitleByAnotherArtistOrAnotherLengthStays() {
        let songs = [song("a", "Mashooqa", "Pritam, Mahmood", "3:51"),
                     song("b", "Mashooqa", "Ruaa Kayy, Amitabh Bhattacharya", "2:56"),
                     song("c", "Mashooqa", "Pritam", "5:30")]
        XCTAssertEqual(TopPicks.withoutRepeats(songs).map(\.videoId), ["a", "b", "c"])
    }

    func testADifferentTitleIsADifferentSong() {
        let songs = [song("a", "Tu Mil Jaaye", "Arijit Singh", "3:43"),
                     song("b", "Tu Mil Jaaye (From \"KING\")", "Arijit Singh", "5:16")]
        XCTAssertEqual(TopPicks.withoutRepeats(songs).count, 2)
    }
}
