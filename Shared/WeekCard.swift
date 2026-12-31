import SwiftUI
import WidgetKit

/// The content of the square widget. The app shows the same view.
struct WeekCard: View {
    let metric: Metric
    let state: WeekState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Image(systemName: metric.symbol)
                    .font(.system(size: 13, weight: .semibold))
                Text(metric.title)
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(metric.color)
            .widgetAccentable()
            .lineLimit(1)

            switch state {
            case .data(let summary):
                numbers(summary)
                    .padding(.top, 2)
                WeekChart(metric: metric, summary: summary)
                    .padding(.top, 8)
            case .needsAccess:
                message("Open the app to connect Health")
            case .empty:
                message("No data yet this week")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func numbers(_ summary: WeekSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(styledValue(summary.average ?? 0))
                .minimumScaleFactor(0.7)
                .privacySensitive()
            Text(caption(summary))
                .font(.system(size: 10))
                .foregroundStyle(Palette.label)
                .minimumScaleFactor(0.7)
                .privacySensitive()
        }
        .lineLimit(1)
    }

    /// For sleep, also the average bedtime and wake-up time (the two dashed lines).
    private func caption(_ summary: WeekSummary) -> String {
        guard let span = summary.averageSpan else { return metric.caption }
        return "\(metric.caption) · \(WeekMath.clock(span.start))–\(WeekMath.clock(span.end))"
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 15))
            .foregroundStyle(Palette.label)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }

    private func styledValue(_ value: Double) -> AttributedString {
        var result = AttributedString()
        for (index, part) in metric.parts(for: value).enumerated() {
            var number = AttributedString((index == 0 ? "" : " ") + part.number)
            number.font = Font.system(size: 24, weight: .semibold, design: .rounded)
            var unit = AttributedString((metric == .walking ? " " : "") + part.unit)
            unit.font = Font.system(size: 14, weight: .semibold, design: .rounded)
            unit.foregroundColor = Palette.label
            result.append(number)
            result.append(unit)
        }
        return result
    }
}

/// Seven days, Saturday to Friday, with a vertical axis on the right.
/// Walking: bars from zero, in km. Sleep: bars from bedtime to wake-up time.
struct WeekChart: View {
    let metric: Metric
    let summary: WeekSummary

    private struct Scale {
        var low: Double
        var high: Double
        var ticks: [Double]
    }

    private let axisWidth: CGFloat = 16

    private var scale: Scale {
        switch metric {
        case .walking:
            let highest = max(summary.values.compactMap { $0 }.max() ?? 0, 1)
            let steps: [Double] = [1, 2, 4, 5, 10, 20]
            let step = steps.first { highest <= $0 * 3 } ?? (highest / 3).rounded(.up)
            let top = (highest / step).rounded(.up) * step
            return Scale(low: 0, high: top, ticks: Array(stride(from: 0, through: top, by: step)))
        case .sleep:
            // Minutes from midnight. 00:00 to 08:00, wider if a night needs it.
            // Only every 4th hour is labeled, so the numbers stay readable.
            let spans = (summary.spans ?? []).compactMap { $0 }
            let first = min(spans.map { $0.start }.min() ?? 0, 0)
            let last = max(spans.map { $0.end }.max() ?? 480, 480)
            let low = (first / 120).rounded(.down) * 120
            let high = (last / 120).rounded(.up) * 120
            let step: Double = high - low <= 16 * 60 ? 240 : 360
            return Scale(low: low, high: high, ticks: Array(stride(from: low, through: high, by: step)))
        }
    }

    private var newest: Int? {
        summary.values.lastIndex { $0 != nil }
    }

    var body: some View {
        VStack(spacing: 3) {
            GeometryReader { proxy in
                plot(size: proxy.size)
            }
            .padding(.vertical, 4)
            .privacySensitive()

            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { index in
                    Text(WeekMath.dayLetters[index])
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(index == newest ? metric.color : Palette.label)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.trailing, axisWidth)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenWeek)
    }

    private func plot(size: CGSize) -> some View {
        let scale = self.scale
        let width = size.width - axisWidth
        let slot = width / 7

        // Walking grows upward from zero. Sleep reads downward: earlier times are on top.
        func y(_ value: Double) -> CGFloat {
            let fraction = CGFloat((value - scale.low) / (scale.high - scale.low))
            return metric == .walking ? size.height * (1 - fraction) : size.height * fraction
        }

        func line(at value: Double) -> Path {
            Path { path in
                path.move(to: CGPoint(x: 0, y: y(value)))
                path.addLine(to: CGPoint(x: width, y: y(value)))
            }
        }

        return ZStack(alignment: .topLeading) {
            ForEach(scale.ticks, id: \.self) { tick in
                line(at: tick)
                    .stroke(Palette.grid, lineWidth: 0.5)
                Text(tickLabel(tick))
                    .font(.system(size: 8))
                    .foregroundStyle(Palette.label)
                    .position(x: width + axisWidth / 2 + 1, y: y(tick))
            }

            ForEach(0..<7, id: \.self) { index in
                if let range = barRange(index) {
                    let top = min(y(range.from), y(range.to))
                    let height = max(2, abs(y(range.to) - y(range.from)))
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(index == newest ? metric.color : Palette.bar)
                        .frame(width: slot * 0.5, height: height)
                        .position(x: slot * (CGFloat(index) + 0.5), y: top + height / 2)
                        .widgetAccentable(index == newest)
                }
            }

            ForEach(Array(averages.enumerated()), id: \.offset) { _, value in
                line(at: value)
                    .stroke(Palette.label, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
    }

    private func barRange(_ index: Int) -> (from: Double, to: Double)? {
        switch metric {
        case .walking:
            guard let value = summary.values[index], value > 0 else { return nil }
            return (0, value)
        case .sleep:
            guard let span = summary.spans?[index] else { return nil }
            return (span.start, span.end)
        }
    }

    private var averages: [Double] {
        switch metric {
        case .walking:
            return summary.average.map { [$0] } ?? []
        case .sleep:
            return summary.averageSpan.map { [$0.start, $0.end] } ?? []
        }
    }

    private func tickLabel(_ tick: Double) -> String {
        switch metric {
        case .walking: return String(Int(tick))
        case .sleep: return String(WeekMath.clock(tick).prefix(2))
        }
    }

    private var spokenWeek: String {
        (0..<7).compactMap { index -> String? in
            guard let value = summary.values[index] else { return nil }
            var text = "\(WeekMath.dayNames[index]) \(metric.text(for: value))"
            if let span = summary.spans?[index] {
                text += ", \(WeekMath.clock(span.start)) to \(WeekMath.clock(span.end))"
            }
            return text
        }
        .joined(separator: ", ")
    }
}
