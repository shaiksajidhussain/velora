import XCTest
@testable import BitChord

/// A lyric line's own direction, read from its letters (no language model: it runs on every layout).
final class LyricTextDirectionTests: XCTestCase {
    func testRightToLeftScripts() {
        XCTAssertTrue(LyricTextLayout.isRightToLeft("שלום עולם"))
        XCTAssertTrue(LyricTextLayout.isRightToLeft("حبيبي يا نور العين"))
        XCTAssertTrue(LyricTextLayout.isRightToLeft("دل دیوانه"))
    }

    func testLeftToRightScripts() {
        XCTAssertFalse(LyricTextLayout.isRightToLeft("Like a lighthouse in the dark"))
        XCTAssertFalse(LyricTextLayout.isRightToLeft("तुम ही हो"))
        XCTAssertFalse(LyricTextLayout.isRightToLeft("君の名は"))
        XCTAssertFalse(LyricTextLayout.isRightToLeft(""))
        XCTAssertFalse(LyricTextLayout.isRightToLeft("♪ 123 ..."))
    }

    func testMixedLineFollowsTheMajority() {
        XCTAssertTrue(LyricTextLayout.isRightToLeft("حبيبي حبيبي يا habibi"))
        XCTAssertFalse(LyricTextLayout.isRightToLeft("Habibi, I love you so much حبيبي"))
    }
}
