import SwiftUI
import WidgetKit

@main
struct WeekWidgetsApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var walking: WeekState?
    @State private var sleep: WeekState?
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 16) {
                        card(.walking, walking)
                        card(.sleep, sleep)
                    }

                    if needsAccess {
                        Button {
                            Task { await connect() }
                        } label: {
                            Text("Connect Health")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    } else {
                        Text("To add the widgets, hold an empty place on your Home Screen, tap Edit, then Add Widget, and search for Week Widgets.")
                        Text("If a card stays empty, open the Health app, tap your picture, then Apps, and allow Week Widgets to read your data.")
                    }

                    if let errorText {
                        Text(errorText).foregroundStyle(.red)
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("This Week")
            .refreshable { await reload() }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active {
                Task { await reload() }
            }
        }
    }

    private var needsAccess: Bool {
        if case .needsAccess = walking { return true }
        return false
    }

    private func card(_ metric: Metric, _ state: WeekState?) -> some View {
        Group {
            if let state {
                WeekCard(metric: metric, state: state)
            } else {
                Color.clear
            }
        }
        .foregroundStyle(Color.primary)
        .padding(14)
        .frame(maxWidth: .infinity)
        .frame(height: 170)
        .background(
            Palette.card,
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
    }

    private func connect() async {
        do {
            try await HealthReader.requestAccess()
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
        await reload()
    }

    private func reload() async {
        walking = await HealthReader.load(.walking).state
        sleep = await HealthReader.load(.sleep).state
        WidgetCenter.shared.reloadAllTimelines()
    }
}
