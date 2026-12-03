@testable import BitChord
import Replay
import XCTest

final class SmartCollectionsTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_796_000_000) // 2026-11-30
    private var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }

    private func entry(_ id: String, plays: Int, ms: Int64, daysAgo: Double) -> ReplayTrackEntry {
        ReplayTrackEntry(id: id, title: id, artist: "A", ms: ms, plays: plays, last: Int64((now.timeIntervalSince1970 - daysAgo * 86_400) * 1000))
    }

    func testNothingRecordedMeansNoCollections() {
        XCTAssertTrue(SmartCollection.build(buckets: [], now: now, calendar: calendar).isEmpty)
    }

    func testCollectionsFollowTheirRules() {
        let buckets = [
            ReplayStoredBucket(month: "2026-11", tracks: [entry("loop", plays: 5, ms: 900_000, daysAgo: 1), entry("once", plays: 1, ms: 200_000, daysAgo: 2)]),
            ReplayStoredBucket(month: "2026-06", tracks: [entry("old", plays: 4, ms: 1_200_000, daysAgo: 160), entry("loop", plays: 1, ms: 100_000, daysAgo: 170)]),
        ]
        let result = SmartCollection.build(buckets: buckets, now: now, calendar: calendar)
        XCTAssertEqual(result[.onRepeat]?.map(\.videoId), ["loop"])
        XCTAssertEqual(result[.forgotten]?.map(\.videoId), ["old"])
        XCTAssertEqual(result[.topSongs]?.map(\.videoId), ["old", "loop", "once"])
    }
}
