import SwiftUI

struct AppRootView: View {
    @Environment(AppContainer.self) private var container
    @Environment(\.scenePhase) private var scenePhase
    @State private var wasInBackground = false

    var body: some View {
        TabView {
            Tab("Sleep", systemImage: "moon.fill") {
                SleepDashboardView(viewModel: container.dashboardViewModel)
            }

            Tab("Insights", systemImage: "sparkles") {
                InsightsView(viewModel: container.insightsViewModel,
                             savedNights: container.dashboardViewModel.savedNights,
                             backfill: container.historyBackfill.state)
            }

            Tab("Family", systemImage: "person.2.fill") {
                FamilyFeedView(viewModel: container.familyFeedViewModel)
                    .onAppear {
                        syncCurrentUserScore()
                        Task { await container.familyFeedViewModel.refresh() }
                    }
                    .onChange(of: container.dashboardViewModel.summary.score) { _, _ in syncCurrentUserScore() }
            }

            Tab("Settings", systemImage: "gearshape.fill") {
                NavigationStack {
                    SettingsView(viewModel: container.settingsViewModel)
                }
            }
        }
        .tint(DS.purple)
        .colorScheme(.dark)
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                wasInBackground = true
            case .active where wasInBackground:
                wasInBackground = false
                Task { await container.dashboardViewModel.refreshAfterBackground() }
            default:
                break
            }
        }
    }

    private func syncCurrentUserScore() {
        let dash = container.dashboardViewModel
        guard dash.summary.score > 0 else { return }
        let today = Date().startOfDay
        let selectedDay = dash.selectedDate.startOfDay
        // Family should reflect the latest nightly value, not whichever historical day
        // the user is currently browsing on the Sleep tab.
        guard selectedDay == today else { return }

        let totalMinutes = dash.indicators.first(where: { $0.name == "Sleep Duration" })
            .map { DurationText.minutes($0.value) } ?? 0
        let avgHR  = dash.indicators.first(where: { $0.name == "Overnight Heart Rate" }).map { Int($0.value.rounded()) }
        let avgHRV = dash.indicators.first(where: { $0.name == "HRV" }).map { Int($0.value.rounded()) }
        container.familyFeedViewModel.currentUserScore = DailySleepScore(
            id: "current-user",
            memberID: container.authService.userID ?? "me",
            date: selectedDay,
            score: dash.summary.score,
            sleepScore: dash.summary.sleepScore,
            recoveryScore: dash.summary.recoveryScore,
            totalSleepMinutes: totalMinutes,
            primarySource: .appleHealth,
            avgHR: avgHR,
            avgHRV: avgHRV
        )
    }
}
