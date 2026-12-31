import Foundation

/// One night's main sleep, in minutes from midnight of the wake-up day.
/// A negative start means before midnight: -30 is 23:30 the evening before.
struct SleepSpan: Codable, Equatable {
    var start: Double
    var end: Double
}

/// One week (Saturday to Friday) of a single metric.
/// `values` always has 7 items. `nil` means "no data for this day".
/// Walking is in kilometers, sleep is in hours.
struct WeekSummary: Codable, Equatable {
    var weekStart: Date
    var values: [Double?]
    var average: Double?
    /// Sleep only: when each night started and ended. 7 items.
    var spans: [SleepSpan?]? = nil

    var averageSpan: SleepSpan? {
        let known = (spans ?? []).compactMap { $0 }
        guard !known.isEmpty else { return nil }
        let count = Double(known.count)
        return SleepSpan(
            start: known.reduce(0) { $0 + $1.start } / count,
            end: known.reduce(0) { $0 + $1.end } / count
        )
    }
}

enum WeekMath {
    static let dayLetters = ["S", "S", "M", "T", "W", "T", "F"]
    static let dayNames = ["Saturday", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = 7 // 7 = Saturday. Use 2 for Monday (and reorder the names above).
        return calendar
    }

    static func weekStart(for date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// Midnight at the start of day `index`, where 0 is Saturday.
    static func day(_ index: Int, from weekStart: Date) -> Date {
        calendar.date(byAdding: .day, value: index, to: weekStart) ?? weekStart
    }

    /// 0 for Saturday ... 6 for Friday.
    static func dayIndex(of date: Date, from weekStart: Date) -> Int {
        let days = calendar.dateComponents([.day], from: weekStart, to: date).day ?? 0
        return min(max(days, 0), 6)
    }

    /// Total length of the intervals. Time covered by two sources is counted once.
    static func mergedDuration(_ intervals: [DateInterval]) -> TimeInterval {
        var total: TimeInterval = 0
        var coveredUntil = Date.distantPast
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            let start = max(interval.start, coveredUntil)
            if interval.end > start {
                total += interval.end.timeIntervalSince(start)
                coveredUntil = interval.end
            }
        }
        return total
    }

    /// The longest stretch of sleep, so a daytime nap does not stretch the bar.
    /// Gaps of up to 2 hours (waking up at night) stay inside one stretch.
    static func mainSleep(_ intervals: [DateInterval]) -> DateInterval? {
        var blocks: [DateInterval] = []
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            if let last = blocks.last, interval.start.timeIntervalSince(last.end) <= 2 * 60 * 60 {
                blocks[blocks.count - 1] = DateInterval(start: last.start, end: max(last.end, interval.end))
            } else {
                blocks.append(interval)
            }
        }
        return blocks.max(by: { $0.duration < $1.duration })
    }

    /// "23:40" from minutes relative to midnight.
    static func clock(_ minutes: Double) -> String {
        let day = 24 * 60
        let total = ((Int(minutes.rounded()) % day) + day) % day
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    static func average(of values: [Double?]) -> Double? {
        let known = values.compactMap { $0 }
        guard !known.isEmpty else { return nil }
        return known.reduce(0, +) / Double(known.count)
    }
}
