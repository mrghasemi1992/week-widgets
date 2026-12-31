# Week Widgets

iPhone app plus WidgetKit extension with two `systemSmall` widgets (walking, sleep) that read Apple Health. SwiftUI, iOS 17+, no dependencies. User-facing behavior is described in `README.md`; keep it in step with the code.

## Build

```bash
xcodebuild -project WeekWidgets.xcodeproj -scheme WeekWidgets -destination 'generic/platform=iOS Simulator' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
```

There are no tests. Check visual changes with the `#Preview`s in `Widgets/WeekWidgets.swift`, in light and dark. Real Health data needs a signed build on an iPhone.

## Structure

- `App/`: the app target. `Widgets/`: the `WidgetsExtension` target. `Shared/` compiles into both.
- These three are file-system-synchronized groups: a new file joins its target without editing `project.pbxproj`. Keep docs and images out of them.
- `Metric` holds everything that differs between walking and sleep (text, colors, units, sample data). `WeekCard` is the one view used by both the app and the widgets.

## Rules

- Health is read-only (`toShare: []`), and there is no network code. The README promises both.
- The extension's bundle ID must be the app's bundle ID plus `.widgets`.
- Both targets need the HealthKit entitlement and `NSHealthShareUsageDescription`.
- `Metric.sample` is only for the widget gallery, previews and README images. Never show it as real data.

## Things that are easy to get wrong

- Health does not report a refused read; it returns nothing. So `.empty` means "no data or no permission", and `.needsAccess` only means the user was never asked.
- Health cannot be read while the iPhone is locked. `HealthReader.load` then returns the last saved week with `isFresh: false`.
- There is no App Group. The app and the extension each keep their own cache in `UserDefaults.standard`.
- `WeekSummary` is stored as JSON in that cache. New fields must be optional, or old caches stop decoding.
- Arrays always have 7 items, index 0 is Saturday, and `nil` means no data. To change the first day, change `firstWeekday`, `dayLetters` and `dayNames` in `WeekMath` together.
- A night runs from 6 PM to 6 PM and belongs to the wake-up day.
- `SleepSpan` is in minutes from midnight of the wake-up day, so times before midnight are negative. Sleep `values` are total hours asleep, while spans cover only the longest stretch, so the two can differ.
- The walking chart (`WalkingChart`) has vertical bars that grow upward from zero. Sleep (`SleepRows`) has one row per night, with time running left to right. Small iPhones have a 148 pt widget, so check that the sleep header and times still fit there.

## README images

`docs/images/{walking,sleep}-{light,dark}.png` are `WeekCard` with `Metric.sample`, 170 pt square with 14 pt padding, exported at 3x with `ImageRenderer`. Redo all four when the card's look changes. Never use real Health data.
