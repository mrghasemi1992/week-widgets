import Foundation
import HealthKit

enum WeekState {
    case data(WeekSummary)
    case needsAccess
    case empty
}

/// Reads this week's walking distance and sleep from Apple Health. It never writes.
enum HealthReader {
    static let store = HKHealthStore()

    static let readTypes: Set<HKObjectType> = [
        HKQuantityType(.distanceWalkingRunning),
        HKCategoryType(.sleepAnalysis)
    ]

    static func requestAccess() async throws {
        try await store.requestAuthorization(toShare: [], read: readTypes)
    }

    /// Returns the week to show. `isFresh` is false when Health could not be read,
    /// for example because the iPhone is locked, and the last saved week is used.
    static func load(_ metric: Metric, now: Date = Date()) async -> (state: WeekState, isFresh: Bool) {
        guard HKHealthStore.isHealthDataAvailable() else { return (.empty, true) }
        let weekStart = WeekMath.weekStart(for: now)

        do {
            let status = try await store.statusForAuthorizationRequest(toShare: [], read: readTypes)
            if status == .shouldRequest { return (.needsAccess, true) }

            let values: [Double?]
            var spans: [SleepSpan?]?
            switch metric {
            case .walking:
                values = try await walking(weekStart: weekStart, now: now)
            case .sleep:
                let nights = try await sleep(weekStart: weekStart, now: now)
                values = nights.hours
                spans = nights.spans
            }

            if let average = WeekMath.average(of: values) {
                let summary = WeekSummary(weekStart: weekStart, values: values, average: average, spans: spans)
                save(summary, for: metric)
                return (.data(summary), true)
            }
            // Health does not say when reading was refused: it just returns nothing.
            return (.empty, true)
        } catch {
            if let last = saved(metric), last.weekStart == weekStart {
                return (.data(last), false)
            }
            return (.empty, false)
        }
    }

    // MARK: - Walking

    /// Kilometers per day. Health removes duplicates between iPhone and Apple Watch.
    private static func walking(weekStart: Date, now: Date) async throws -> [Double?] {
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(
                type: HKQuantityType(.distanceWalkingRunning),
                predicate: HKQuery.predicateForSamples(withStart: weekStart, end: now, options: .strictStartDate)
            ),
            options: .cumulativeSum,
            anchorDate: weekStart,
            intervalComponents: DateComponents(day: 1)
        )
        let result = try await query.result(for: store)
        let today = WeekMath.dayIndex(of: now, from: weekStart)
        let unit = HKUnit.meterUnit(with: .kilo)

        var values = [Double?](repeating: nil, count: 7)
        for index in 0...today {
            let day = WeekMath.day(index, from: weekStart)
            values[index] = result.statistics(for: day)?.sumQuantity()?.doubleValue(for: unit)
        }
        // If there is any data, a past day with none is a real zero.
        if values.contains(where: { $0 != nil }) {
            for index in 0...today where values[index] == nil { values[index] = 0 }
        }
        return values
    }

    // MARK: - Sleep

    /// Hours per night. A night belongs to the day you wake up:
    /// Sunday's bar is the sleep from Saturday 6 PM to Sunday 6 PM.
    private static func sleep(weekStart: Date, now: Date) async throws -> (hours: [Double?], spans: [SleepSpan?]) {
        let evening: TimeInterval = 6 * 60 * 60
        let firstEvening = weekStart.addingTimeInterval(-evening)
        let query = HKSampleQueryDescriptor(
            predicates: [
                .categorySample(
                    type: HKCategoryType(.sleepAnalysis),
                    predicate: HKQuery.predicateForSamples(withStart: firstEvening, end: now, options: .strictStartDate)
                )
            ],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let samples = try await query.result(for: store)
        let asleepValues = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map { $0.rawValue })
        let inBedValue = HKCategoryValueSleepAnalysis.inBed.rawValue

        var values = [Double?](repeating: nil, count: 7)
        var spans = [SleepSpan?](repeating: nil, count: 7)
        for index in 0..<7 {
            let start = WeekMath.day(index, from: weekStart).addingTimeInterval(-evening)
            let end = WeekMath.day(index + 1, from: weekStart).addingTimeInterval(-evening)
            let night = samples.filter { $0.startDate >= start && $0.startDate < end }

            let asleep = night.filter { asleepValues.contains($0.value) }
            let inBed = night.filter { $0.value == inBedValue }
            // Use real sleep. If a night only has "In Bed" time, use that.
            let chosen = asleep.isEmpty ? inBed : asleep
            let intervals = chosen.map { DateInterval(start: $0.startDate, end: max($0.startDate, $0.endDate)) }
            let seconds = WeekMath.mergedDuration(intervals)
            if seconds > 0 {
                values[index] = seconds / 3600
                if let main = WeekMath.mainSleep(intervals) {
                    let midnight = WeekMath.day(index, from: weekStart)
                    spans[index] = SleepSpan(
                        start: main.start.timeIntervalSince(midnight) / 60,
                        end: main.end.timeIntervalSince(midnight) / 60
                    )
                }
            }
        }
        return (values, spans)
    }

    // MARK: - Last good result, kept on this iPhone only

    private static func save(_ summary: WeekSummary, for metric: Metric) {
        guard let data = try? JSONEncoder().encode(summary) else { return }
        UserDefaults.standard.set(data, forKey: "week." + metric.rawValue)
    }

    private static func saved(_ metric: Metric) -> WeekSummary? {
        guard let data = UserDefaults.standard.data(forKey: "week." + metric.rawValue) else { return nil }
        return try? JSONDecoder().decode(WeekSummary.self, from: data)
    }
}
