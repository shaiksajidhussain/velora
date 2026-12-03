import Foundation
import Replay

/// The day-level half of the listening dashboard, worked out from the Replay month files: the
/// heatmap, active days and streaks. Only what the app recorded (time played per calendar day, as
/// the Replay recorder files it); nothing is estimated, sampled or filled in.
nonisolated struct ListeningDashboard: Equatable, Sendable {
    struct Day: Hashable, Sendable {
        let date: Date
        let ms: Int64
    }

    /// `weeks` whole weeks ending with the week of `today`, oldest first; future days are absent.
    let days: [Day]
    /// Days with any listening, over everything kept.
    let activeDays: Int
    /// Consecutive days with listening up to today (today not yet listened does not break it).
    let currentStreak: Int
    let longestStreak: Int
    /// The most listened single day in the heatmap, for its scale.
    let peakMs: Int64

    var isEmpty: Bool { activeDays == 0 }

    init(buckets: [ReplayStoredBucket], today: Date = Date(), calendar base: Calendar = .current, weeks: Int = 18) {
        // Gregorian in the device's zone, as the recorder files months and days.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = base.timeZone
        calendar.firstWeekday = base.firstWeekday

        var perDay: [Date: Int64] = [:]
        for bucket in buckets {
            let parts = bucket.month.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 2 else { continue }
            for (day, ms) in bucket.days where ms > 0 {
                if let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: day)) {
                    perDay[calendar.startOfDay(for: date), default: 0] += ms
                }
            }
        }

        let todayStart = calendar.startOfDay(for: today)
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: todayStart)?.start ?? todayStart
        let first = calendar.date(byAdding: .day, value: -7 * (weeks - 1), to: weekStart) ?? weekStart
        var list: [Day] = []
        var cursor = first
        while cursor <= todayStart {
            list.append(Day(date: cursor, ms: perDay[cursor] ?? 0))
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        days = list
        peakMs = list.map(\.ms).max() ?? 0

        let active = Set(perDay.keys)
        activeDays = active.count
        var streak = 0
        var day = active.contains(todayStart) ? todayStart : (calendar.date(byAdding: .day, value: -1, to: todayStart) ?? todayStart)
        while active.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        currentStreak = streak
        var longest = 0, run = 0
        var previous: Date?
        for date in active.sorted() {
            if let previous, calendar.date(byAdding: .day, value: 1, to: previous) == date { run += 1 } else { run = 1 }
            longest = max(longest, run)
            previous = date
        }
        longestStreak = longest
    }

    /// 0…4: the heatmap's shade for a day, relative to the busiest day shown.
    func level(_ day: Day) -> Int {
        guard day.ms > 0, peakMs > 0 else { return 0 }
        return min(4, 1 + Int(Double(day.ms) / Double(peakMs) * 3.999))
    }
}
