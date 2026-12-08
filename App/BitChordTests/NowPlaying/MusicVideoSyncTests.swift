import BitChordCore
import InnerTube
import XCTest
@testable import BitChord

final class MusicVideoSyncTests: XCTestCase {
    func testSmallDriftIsNudgedAndLargeDriftSeeks() {
        XCTAssertEqual(MusicVideoSync.correction(drift: 0.01, speed: 1), .rate(1))
        guard case .rate(let faster) = MusicVideoSync.correction(drift: 0.2, speed: 1) else { return XCTFail() }
        XCTAssertGreaterThan(faster, 1)
        guard case .rate(let slower) = MusicVideoSync.correction(drift: -0.2, speed: 1) else { return XCTFail() }
        XCTAssertLessThan(slower, 1)
        XCTAssertEqual(MusicVideoSync.correction(drift: 3, speed: 1), .seek)
        XCTAssertEqual(MusicVideoSync.correction(drift: -3, speed: 1), .seek)
    }

    func testAudioAndLyricUploadsAreNotOfferedAsTheVideo() {
        func song(_ title: String) -> Song {
            Song(videoId: title, title: title, artist: "Harry Styles", thumbnailUrl: nil)
        }
        let found = YTMusicRepository.watchable([
            song("Harry Styles - Watermelon Sugar (Official Audio)"),
            song("Watermelon Sugar (Clean With Lyrics + Visual)"),
            song("Watermelon Sugar (Live)"),
            song("Harry Styles - Watermelon Sugar (Official Video)"),
        ])
        XCTAssertEqual(found.official.map(\.title), ["Harry Styles - Watermelon Sugar (Official Video)"])
        XCTAssertEqual(found.rest.map(\.title), ["Watermelon Sugar (Live)"])
    }
}
