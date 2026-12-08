import XCTest
@testable import StreamResolution

final class VideoFormatTests: XCTestCase {
    func testTheTallestH264UnderTheCeilingIsPicked() throws {
        let response = try PlayerResponse.decode(Data("""
        {"streamingData":{"adaptiveFormats":[
          {"itag":313,"mimeType":"video/webm; codecs=\\"vp9\\"","width":3840,"height":2160,"url":"https://a"},
          {"itag":137,"mimeType":"video/mp4; codecs=\\"avc1.640028\\"","width":1920,"height":1080,"url":"https://b"},
          {"itag":136,"mimeType":"video/mp4; codecs=\\"avc1.4d401f\\"","width":1280,"height":720,"url":"https://c"},
          {"itag":134,"mimeType":"video/mp4; codecs=\\"avc1.4d401e\\"","width":640,"height":360,"url":"https://d"}
        ]}}
        """.utf8))
        XCTAssertEqual(response.videoFormat(maxHeight: 720)?.itag, 136)
        XCTAssertEqual(response.videoFormat(maxHeight: 480)?.itag, 134)
        XCTAssertEqual(response.videoFormat(maxHeight: 100)?.itag, 134)
    }
}
