# Week Widgets

Two small iPhone Home Screen widgets that show your week from Apple Health: how far you walked and how you slept.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/walking-dark.png">
    <img src="docs/images/walking-light.png" width="240" alt="Walking widget: a daily average of 3.7 km and one bar per day, Saturday to Friday, with a dashed line at the average">
  </picture>
  &nbsp;&nbsp;&nbsp;
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/sleep-dark.png">
    <img src="docs/images/sleep-light.png" width="240" alt="Sleep widget: a nightly average of 6 hr 55 min, from 00:01 to 06:56, and one bar per night from bedtime to wake-up time">
  </picture>
</p>

<p align="center"><sub>Shown with sample data. The widgets follow the light or dark mode of your iPhone.</sub></p>

## The widgets

| | Walking | Sleep |
| --- | --- | --- |
| **Big number** | Average distance per day, in km | Average sleep per night |
| **Bars** | Distance for each day | Bedtime to wake-up time for each night, earlier times on top |
| **Dashed lines** | The average | Average bedtime and average wake-up time |

- The week runs from Saturday to Friday, and the newest day is in color.
- The app shows the same two cards. Pull down to refresh them.
- VoiceOver reads the value for each day.
- Built with SwiftUI, WidgetKit and HealthKit, with no third-party packages.

## Requirements

- An iPhone with iOS 17 or later
- A Mac with Xcode 16 or later, in a version that supports the iOS on your iPhone
- An Apple Account (a free one works)

The app is not on the App Store, so you build it yourself.

## Install

1. Clone the project and open it in Xcode:

   ```bash
   git clone https://github.com/mrghasemi1992/week-widgets.git
   open week-widgets/WeekWidgets.xcodeproj
   ```

2. In Xcode > Settings > Accounts, add your Apple Account.
3. Click the blue project icon, open **Signing & Capabilities**, and for **both** targets (`WeekWidgets` and `WidgetsExtension`):
   - choose your own Team
   - replace `com.mrghasemi1992.weekwidgets` with a bundle ID of your own

   The ID of `WidgetsExtension` must be the app's ID plus `.widgets`, for example `com.example.weekwidgets` and `com.example.weekwidgets.widgets`.
4. Connect the iPhone by cable and trust the Mac. On the iPhone, turn on Settings > Privacy & Security > Developer Mode.
5. Select the `WeekWidgets` scheme and your iPhone, then press Run (Cmd+R).
6. If the iPhone blocks the app, open Settings > General > VPN & Device Management and trust your developer account.
7. In the app, tap **Connect Health** and allow both types.
8. On the Home Screen, hold an empty place, tap Edit > Add Widget, and search for **Week Widgets**.

With a free Apple Account the app stops after 7 days. Press Run again to renew it.

## How the numbers work

**Walking**
- Distance comes from Health's walking and running distance. Health removes duplicates between iPhone and Apple Watch.
- Today counts in the average, so the average is lower in the morning.

**Sleep**
- A night belongs to the day you wake up. It covers 6 PM the evening before to 6 PM that day, so naps in that time count too.
- The number is your total sleep. The bar shows only the longest stretch, and gaps of up to 2 hours stay inside it.
- If a night only has "In Bed" time, that time is used.
- Nights with no data are left out of the average.

**Refreshing**
- The widgets ask for new data about every 30 minutes and after midnight, but iOS decides when they really refresh. Opening the app asks both to refresh.
- Health cannot be read while the iPhone is locked, so the widgets keep the last numbers.

## Troubleshooting

- **"Open the app to connect Health"**: open the app and tap Connect Health.
- **"No data yet this week"**: Health has nothing for this week, or reading is turned off. In the Health app, tap your picture, then Apps, and allow Week Widgets to read your data.

## Privacy

Nothing leaves your iPhone. The app only reads walking distance and sleep, never writes to Health, and has no network code. It keeps the last result on the iPhone so the widgets have something to show while it is locked.

## Customize

| To change | Edit |
| --- | --- |
| Colors, titles, icons, units | [`Shared/Metric.swift`](Shared/Metric.swift) |
| Layout and chart | [`Shared/WeekCard.swift`](Shared/WeekCard.swift) |
| First day of the week | [`Shared/WeekSummary.swift`](Shared/WeekSummary.swift): change `firstWeekday`, `dayLetters` and `dayNames` together |
| What is read from Health | [`Shared/HealthReader.swift`](Shared/HealthReader.swift) |

## Project layout

```text
App/       The app: both cards and the Connect Health button
Widgets/   The widget extension: timelines and the two widgets
Shared/    Health reading, week math and the card view, used by both
Config/    Entitlements and the extension's Info.plist
docs/      Images for this README
```
