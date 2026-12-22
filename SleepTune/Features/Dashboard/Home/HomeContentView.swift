import SwiftUI

/// The Sleep tab from top to bottom: the score, the night, what made the score,
/// what is carried over from other days, and what the user can add.
struct HomeContentView: View {
    let viewModel: DashboardViewModel
    let tagStore: SleepTagStore
    let ratingStore: SubjectiveRatingStore
    let onShiftDay: (Int) -> Void
    let onAlcoholTap: () -> Void

    var body: some View {
        let night = viewModel.home
        let isLoading = viewModel.isSyncing && !night.hasScore
        VStack(spacing: 16) {
            VStack(spacing: 14) {
                VStack(spacing: 4) {
                    HomeDateRow(date: viewModel.selectedDate, isSyncing: viewModel.isSyncing && night.hasScore, onShift: onShiftDay)
                    HomeScoreView(night: night, isLoading: isLoading)
                    if let alcohol = viewModel.alcoholResult, !isLoading {
                        AlcoholCalloutPill(result: alcohol, confirmed: viewModel.alcoholConfirmed, onTap: onAlcoholTap)
                    }
                }
                if let timeline = NightTimeline(stages: viewModel.lastNightStages) {
                    NightCard(timeline: timeline,
                              heartRate: SignalCurve(series: viewModel.lastNightHeartRateSeries, interval: timeline.interval),
                              usualHeartRate: night.usualHeartRate)
                }
            }
            .contentShape(.rect)
            .modifier(DaySwipe(onShift: onShiftDay))

            if night.hasScore {
                SideBySide {
                    ScoreCard(breakdown: night.sleep)
                    if !night.recovery.readings.isEmpty { ScoreCard(breakdown: night.recovery) }
                }
                SideBySide {
                    if let debt = viewModel.sleepDebt { SleepDebtTile(debt: debt) }
                    if let wake = viewModel.wakeSummary { WakeTile(wake: wake) }
                }
            }
            if !night.yesterday.isEmpty {
                YesterdayCard(title: viewModel.dayBeforeTitle, readings: night.yesterday)
            }
            SleepTagBarView(store: tagStore, date: viewModel.selectedDate)
                .padding(.horizontal, -20)   // Scrolls edge to edge.
            SubjectiveRatingButton(store: ratingStore, date: viewModel.selectedDate)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 24)
    }
}
