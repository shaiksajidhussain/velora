import XCTest
@testable import InnerTube

/// A podcast show page lists its episodes in a renderer of their own; unread, the page said
/// "No tracks here".
final class PodcastParsingTests: XCTestCase {
    func testAShowPagesEpisodesArePlayableAndCreditedToTheShow() throws {
        let response = try InnerTubeJSON.parse("""
        {"contents":{"musicDetailHeaderRenderer":{"title":{"runs":[{"text":"The Show"}]}},
         "rows":[{"musicMultiRowListItemRenderer":{
           "title":{"runs":[{"text":"Episode one"}]},
           "onTap":{"watchEndpoint":{"videoId":"ep1"}},
           "playbackProgress":{"musicPlaybackProgressRenderer":{"durationText":{"runs":[{"text":"2 hr 43 min"}]}}}
         }}]}}
        """)
        let songs = YTMusicRepository.page(of: response).songs
        XCTAssertEqual(songs.map(\.videoId), ["ep1"])
        XCTAssertEqual(songs.first?.artist, "The Show")
        XCTAssertEqual(songs.first?.durationText, "2:43:00")
        XCTAssertEqual(songs.first?.isVideo, false)
    }

    func testRuntimes() {
        XCTAssertEqual(InnerTubeParser.episodeRuntime("45 min"), "45:00")
        XCTAssertEqual(InnerTubeParser.episodeRuntime("1 hr 5 min"), "1:05:00")
        XCTAssertNil(InnerTubeParser.episodeRuntime("Played"))
    }
}

/// YouTube Music's own Song/Video pairing, read off the watch queue.
final class VersionPairParsingTests: XCTestCase {
    func testThePairIsReadFromEitherSide() throws {
        let response = try InnerTubeJSON.parse("""
        {"playlistPanelVideoWrapperRenderer":{
          "primaryRenderer":{"playlistPanelVideoRenderer":{"videoId":"song","title":{"runs":[{"text":"Sugar"}]},
            "navigationEndpoint":{"watchEndpoint":{"watchEndpointMusicSupportedConfigs":{"watchEndpointMusicConfig":{"musicVideoType":"MUSIC_VIDEO_TYPE_ATV"}}}}}},
          "counterpart":[{"counterpartRenderer":{"playlistPanelVideoRenderer":{"videoId":"clip","title":{"runs":[{"text":"Sugar"}]},
            "navigationEndpoint":{"watchEndpoint":{"watchEndpointMusicSupportedConfigs":{"watchEndpointMusicConfig":{"musicVideoType":"MUSIC_VIDEO_TYPE_OMV"}}}}}}}]}}
        """)
        XCTAssertEqual(InnerTubeParser.parseVersionPair(response, videoId: "song", wantAudio: false)?.videoId, "clip")
        XCTAssertEqual(InnerTubeParser.parseVersionPair(response, videoId: "clip", wantAudio: true)?.videoId, "song")
        XCTAssertNil(InnerTubeParser.parseVersionPair(response, videoId: "other", wantAudio: false))
    }
}
