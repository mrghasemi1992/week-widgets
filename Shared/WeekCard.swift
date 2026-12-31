import SwiftUI
import WidgetKit

/// The content of the square widget. The app shows the same view.
struct WeekCard: View {
    let metric: Metric
    let state: WeekState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                title
                Spacer(minLength: 6)
                if metric == .sleep, case .data(let summary) = state {
                    sleepAverage(summary.average ?? 0)
                }
            }

            switch state {
            case .data(let summary):
                switch metric {
                case .walking:
                    numbers(summary)
                        .padding(.top, 2)
                    WalkingChart(summary: summary)
                        .padding(.top, 8)
                case .sleep:
                    SleepRows(summary: summary)
                        .padding(.top, 6)
                }
            case .needsAccess:
                message("Open the app to connect Health")
            case .empty:
                message("No data yet this week")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var title: some View {
        HStack(spacing: 5) {
            Image(systemName: metric.symbol)
                .font(.system(size: 13, weight: .semibold))
            Text(metric.title)
                .font(.system(size: 15, weight: .semibold))
        }
        .foregroundStyle(metric.color)
        .widgetAccentable()
        .lineLimit(1)
        .fixedSize()
    }

    /// Short, so it fits next to the title: "avg 6h 55m".
    private func sleepAverage(_ hours: Double) -> some View {
        let minutes = Int((hours * 60).rounded())
        return Text("avg \(minutes / 60)h \(minutes % 60)m")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Palette.label)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .privacySensitive()
            .accessibilityLabel("\(metric.caption) \(metric.text(for: hours))")
    }

    private func numbers(_ summary: WeekSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(styledValue(summary.average ?? 0))
                .minimumScaleFactor(0.7)
                .privacySensitive()
            Text(metric.caption)
                .font(.system(size: 10))
                .foregroundStyle(Palette.label)
                .minimumScaleFactor(0.7)
                .privacySensitive()
        }
        .lineLimit(1)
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
            var unit = AttributedString(" " + part.unit)
            unit.font = Font.system(size: 14, weight: .semibold, design: .rounded)
            unit.foregroundColor = Palette.label
            result.append(number)
            result.append(unit)
        }
        return result
    }
}

/// Seven days, Saturday to Friday: bars from zero, in km, with a vertical axis on the right.
struct WalkingChart: View {
    private let metric = Metric.walking
    let summary: WeekSummary

    private struct Scale {
        var high: Double
        var ticks: [Double]
    }

    private let axisWidth: CGFloat = 16

    private var scale: Scale {
        let highest = max(summary.values.compactMap { $0 }.max() ?? 0, 1)
        let steps: [Double] = [1, 2, 4, 5, 10, 20]
        let step = steps.first { highest <= $0 * 3 } ?? (highest / 3).rounded(.up)
        let top = (highest / step).rounded(.up) * step
        return Scale(high: top, ticks: Array(stride(from: 0, through: top, by: step)))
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
                        .foregroundStyle(index == summary.newest ? metric.color : Palette.label)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.trailing, axisWidth)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary.spoken(as: metric))
    }

    private func plot(size: CGSize) -> some View {
        let scale = self.scale
        let width = size.width - axisWidth
        let slot = width / 7

        func y(_ value: Double) -> CGFloat {
            size.height * (1 - CGFloat(value / scale.high))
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
                Text(String(Int(tick)))
                    .font(.system(size: 8))
                    .foregroundStyle(Palette.label)
                    .position(x: width + axisWidth / 2 + 1, y: y(tick))
            }

            ForEach(0..<7, id: \.self) { index in
                if let value = summary.values[index], value > 0 {
                    let top = y(value)
                    let height = max(2, size.height - top)
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(index == summary.newest ? metric.color : Palette.bar)
                        .frame(width: slot * 0.5, height: height)
                        .position(x: slot * (CGFloat(index) + 0.5), y: top + height / 2)
                        .widgetAccentable(index == summary.newest)
                }
            }

            if let average = summary.average {
                line(at: average)
                    .stroke(Palette.label, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
    }
}

/// Seven nights, Saturday to Friday, one per row: bedtime, a bar, wake-up time.
struct SleepRows: View {
    private let metric = Metric.sleep
    let summary: WeekSummary

    /// Minutes from midnight at the two ends of the bar column.
    /// 00:00 to 08:00, wider if a night needs it, so one short night does not fill the column.
    private var scale: (low: Double, high: Double) {
        let spans = (summary.spans ?? []).compactMap { $0 }
        return (
            low: min(spans.map { $0.start }.min() ?? 0, 0),
            high: max(spans.map { $0.end }.max() ?? 480, 480)
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { index in
                row(index)
                    .frame(maxHeight: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary.spoken(as: metric))
    }

    private func row(_ index: Int) -> some View {
        let isNewest = index == summary.newest
        let span = summary.spans?[index]

        return HStack(spacing: 4) {
            Text(WeekMath.dayLetters[index])
                .foregroundStyle(isNewest ? metric.color : Palette.label)
                .frame(width: 11, alignment: .leading)
            Group {
                if let span {
                    time(span.start)
                    bar(span, isNewest: isNewest)
                    time(span.end)
                } else {
                    Text("–")
                        .foregroundStyle(Palette.label)
                    Spacer(minLength: 0)
                }
            }
            .foregroundStyle(isNewest ? metric.color : Color.primary)
            .privacySensitive()
        }
        .font(.system(size: 10, weight: .medium))
        .lineLimit(1)
        .widgetAccentable(isNewest)
    }

    private func time(_ minutes: Double) -> some View {
        Text(WeekMath.clock(minutes))
            .monospacedDigit()
            .fixedSize()
    }

    private func bar(_ span: SleepSpan, isNewest: Bool) -> some View {
        let scale = self.scale
        return GeometryReader { proxy in
            let perMinute = proxy.size.width / CGFloat(scale.high - scale.low)
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(isNewest ? metric.color : Palette.bar)
                .frame(width: max(2, CGFloat(span.end - span.start) * perMinute))
                .offset(x: CGFloat(span.start - scale.low) * perMinute)
        }
        .frame(height: 7)
    }
}

private extension WeekSummary {
    /// The last day with data. It is shown in color.
    var newest: Int? {
        values.lastIndex { $0 != nil }
    }

    /// The whole week for VoiceOver.
    func spoken(as metric: Metric) -> String {
        (0..<7).compactMap { index -> String? in
            guard let value = values[index] else { return nil }
            var text = "\(WeekMath.dayNames[index]) \(metric.text(for: value))"
            if let span = spans?[index] {
                text += ", \(WeekMath.clock(span.start)) to \(WeekMath.clock(span.end))"
            }
            return text
        }
        .joined(separator: ", ")
    }
}
