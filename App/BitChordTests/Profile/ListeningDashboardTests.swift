@testable import BitChord
import Replay
import XCTest

/// The dashboard reads only what the Replay recorder filed per day: heatmap, active days and streaks.
final class ListeningDashboardTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    func testNothingRecordedIsEmptyAndHasNoStreak() {
        let board = ListeningDashboard(buckets: [], today: date(2026, 12, 3), calendar: calendar)
        XCTAssertTrue(board.isEmpty)
        XCTAssertEqual(board.currentStreak, 0)
        XCTAssertEqual(board.longestStreak, 0)
        XCTAssertTrue(board.days.allSatisfy { $0.ms == 0 })
        XCTAssertEqual(board.days.count, 17 * 7 + 4) // 17 full weeks, then Monday to Thursday
    }

    func testStreaksCrossMonthsAndTodayWithoutListeningDoesNotBreakThem() {
        let buckets = [
            ReplayStoredBucket(month: "2026-11", days: [28: 60_000, 29: 120_000, 30: 30_000, 10: 5_000, 11: 5_000, 12: 5_000, 13: 5_000]),
            ReplayStoredBucket(month: "2026-12", days: [1: 90_000, 2: 45_000]),
        ]
        let board = ListeningDashboard(buckets: buckets, today: date(2026, 12, 3), calendar: calendar)
        XCTAssertEqual(board.currentStreak, 5) // 28, 29, 30 Nov, 1, 2 Dec
        XCTAssertEqual(board.longestStreak, 5)
        XCTAssertEqual(board.activeDays, 9)
        XCTAssertEqual(board.peakMs, 120_000)
        let peak = board.days.first { $0.ms == 120_000 }!
        XCTAssertEqual(board.level(peak), 4)
        XCTAssertEqual(board.level(board.days.first { $0.ms == 5_000 }!), 1)
        XCTAssertEqual(board.days.last!.date, calendar.startOfDay(for: date(2026, 12, 3)))
    }

    func testAGapEndsTheCurrentStreak() {
        let buckets = [ReplayStoredBucket(month: "2026-12", days: [1: 1_000])]
        let board = ListeningDashboard(buckets: buckets, today: date(2026, 12, 3), calendar: calendar)
        XCTAssertEqual(board.currentStreak, 0)
        XCTAssertEqual(board.longestStreak, 1)
    }
}
