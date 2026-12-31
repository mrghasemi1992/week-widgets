import SwiftUI
import UIKit

enum Metric: String {
    case walking
    case sleep

    var title: String {
        switch self {
        case .walking: return "Walking"
        case .sleep: return "Sleep"
        }
    }

    var caption: String {
        switch self {
        case .walking: return "Daily average"
        case .sleep: return "Nightly average"
        }
    }

    var symbol: String {
        switch self {
        case .walking: return "figure.walk"
        case .sleep: return "bed.double.fill"
        }
    }

    /// The title and the newest bar use this color.
    var color: Color {
        switch self {
        case .walking: return Color(light: 0xF2541B, dark: 0xFF6A33)
        case .sleep: return Color(light: 0x5A63E8, dark: 0x707AF6)
        }
    }

    /// Numbers and their units, for example [("3.7", "km")] or [("6", "hr"), ("55", "min")].
    func parts(for value: Double) -> [(number: String, unit: String)] {
        switch self {
        case .walking:
            return [(String(format: "%.1f", value), "km")]
        case .sleep:
            let minutes = Int((value * 60).rounded())
            return [("\(minutes / 60)", "hr"), ("\(minutes % 60)", "min")]
        }
    }

    func text(for value: Double) -> String {
        parts(for: value).map { "\($0.number) \($0.unit)" }.joined(separator: " ")
    }

    /// Sample data for the widget gallery and Xcode previews only.
    var sample: WeekSummary {
        let values: [Double?]
        var spans: [SleepSpan?]?
        switch self {
        case .walking:
            values = [3.2, 4.5, 2.8, 5.1, 2.9, 3.7, nil]
        case .sleep:
            let nights: [SleepSpan?] = [
                SleepSpan(start: -30, end: 400),
                SleepSpan(start: 10, end: 420),
                SleepSpan(start: -10, end: 390),
                SleepSpan(start: 60, end: 450),
                SleepSpan(start: -45, end: 410),
                SleepSpan(start: 20, end: 425),
                nil
            ]
            spans = nights
            values = nights.map { night in night.map { ($0.end - $0.start) / 60 } }
        }
        return WeekSummary(
            weekStart: WeekMath.weekStart(for: Date()),
            values: values,
            average: WeekMath.average(of: values),
            spans: spans
        )
    }
}

/// Colors shared by the widgets and the app.
enum Palette {
    static let card = Color(light: 0xFFFFFF, dark: 0x161616)
    static let bar = Color(light: 0xD1D1D6, dark: 0x48484A)
    static let grid = Color(light: 0xE5E5EA, dark: 0x2C2C2E)
    static let label = Color(light: 0x6C6C70, dark: 0x8E8E93)
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
