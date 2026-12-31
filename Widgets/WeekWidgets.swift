import SwiftUI
import WidgetKit

struct WeekEntry: TimelineEntry {
    let date: Date
    let state: WeekState
}

struct WeekProvider: TimelineProvider {
    let metric: Metric

    func placeholder(in context: Context) -> WeekEntry {
        WeekEntry(date: Date(), state: .data(metric.sample))
    }

    func getSnapshot(in context: Context, completion: @escaping (WeekEntry) -> Void) {
        // The widget gallery shows sample numbers.
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task {
            let result = await HealthReader.load(metric)
            completion(WeekEntry(date: Date(), state: result.state))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeekEntry>) -> Void) {
        Task {
            let now = Date()
            let result = await HealthReader.load(metric, now: now)
            let calendar = WeekMath.calendar
            let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
            // Ask again in 30 minutes, or in 15 if Health was locked, and right after midnight.
            let next = now.addingTimeInterval(result.isFresh ? 30 * 60 : 15 * 60)
            let refresh = min(next, midnight.addingTimeInterval(60))
            completion(Timeline(entries: [WeekEntry(date: now, state: result.state)], policy: .after(refresh)))
        }
    }
}

struct WalkingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WalkingWidget", provider: WeekProvider(metric: .walking)) { entry in
            WeekCard(metric: .walking, state: entry.state)
                .padding(14)
                .containerBackground(Palette.card, for: .widget)
        }
        .configurationDisplayName("Walking")
        .description("Your daily average and each day of this week.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct SleepWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SleepWidget", provider: WeekProvider(metric: .sleep)) { entry in
            WeekCard(metric: .sleep, state: entry.state)
                .padding(14)
                .containerBackground(Palette.card, for: .widget)
        }
        .configurationDisplayName("Sleep")
        .description("Your nightly average and each night of this week.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

@main
struct WeekWidgetsBundle: WidgetBundle {
    var body: some Widget {
        WalkingWidget()
        SleepWidget()
    }
}

#Preview("Walking", as: .systemSmall) {
    WalkingWidget()
} timeline: {
    WeekEntry(date: Date(), state: .data(Metric.walking.sample))
}

#Preview("Sleep", as: .systemSmall) {
    SleepWidget()
} timeline: {
    WeekEntry(date: Date(), state: .data(Metric.sleep.sample))
}
