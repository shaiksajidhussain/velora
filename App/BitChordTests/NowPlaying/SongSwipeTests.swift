import XCTest
@testable import BitChord

final class SongSwipeTests: XCTestCase {
    func testProgressRunsFromRestToFullAndStops() {
        XCTAssertEqual(SongSwipe.progress(0, span: 100), 0)
        XCTAssertEqual(SongSwipe.progress(-50, span: 100), 0.5)
        XCTAssertEqual(SongSwipe.progress(300, span: 100), 1)
    }

    func testTheRowGivesAQuarterWhereThereIsNoSongToGoTo() {
        XCTAssertEqual(SongSwipe.travel(-80, hasNeighbour: true), -80)
        XCTAssertEqual(SongSwipe.travel(-80, hasNeighbour: false), -20)
    }

    func testAReleaseCommitsFarEnoughOrFlickedTheSameWay() {
        XCTAssertTrue(SongSwipe.commits(translation: -70, predictedEnd: -70, threshold: 60))
        XCTAssertFalse(SongSwipe.commits(translation: -20, predictedEnd: -60, threshold: 60))
        XCTAssertTrue(SongSwipe.commits(translation: -20, predictedEnd: -200, threshold: 60))
        // A flick the other way from where the finger is does not count.
        XCTAssertFalse(SongSwipe.commits(translation: -20, predictedEnd: 200, threshold: 60))
    }

    func testDraggingLeftIsForwardExceptRightToLeft() {
        XCTAssertTrue(SongSwipe.isForward(-10))
        XCTAssertFalse(SongSwipe.isForward(10))
        XCTAssertTrue(SongSwipe.isForward(10, rightToLeft: true))
    }
}
