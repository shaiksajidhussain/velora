import XCTest
@testable import BitChord

final class YouTubeEmbedTests: XCTestCase {
    func testOnlyElevenCharacterIdsAreEmbedded() {
        XCTAssertTrue(YouTubeEmbed.isVideoId("dQw4w9WgXcQ"))
        XCTAssertTrue(YouTubeEmbed.isVideoId("a-b_c1D2e3F"))
        XCTAssertFalse(YouTubeEmbed.isVideoId(""))
        XCTAssertFalse(YouTubeEmbed.isVideoId("short"))
        XCTAssertFalse(YouTubeEmbed.isVideoId("dQw4w9WgXcQ\"><script>"))
        XCTAssertFalse(YouTubeEmbed.isVideoId("/local/file.mp3"))
    }

    func testTheEmbedIsYouTubesOwnWithTheStartTime() throws {
        let url = try XCTUnwrap(YouTubeEmbed.embedURL(videoId: "dQw4w9WgXcQ", startSeconds: 93))
        XCTAssertEqual(url.host, "www.youtube.com")
        XCTAssertEqual(url.path, "/embed/dQw4w9WgXcQ")
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "start" }?.value, "93")
        XCTAssertEqual(items.first { $0.name == "playsinline" }?.value, "1")
    }

    func testANegativeStartIsZeroAndABadIdHasNoURL() {
        let url = YouTubeEmbed.embedURL(videoId: "dQw4w9WgXcQ", startSeconds: -5)
        XCTAssertTrue(url?.absoluteString.contains("start=0") == true)
        XCTAssertNil(YouTubeEmbed.embedURL(videoId: "nope", startSeconds: 0))
        XCTAssertNil(YouTubeEmbed.watchURL(videoId: "nope"))
        XCTAssertEqual(YouTubeEmbed.watchURL(videoId: "dQw4w9WgXcQ")?.absoluteString, "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
    }
}
