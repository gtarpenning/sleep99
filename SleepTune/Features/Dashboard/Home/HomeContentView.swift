import SwiftUI

/// The Sleep tab from top to bottom: the score, the night, what made the score,
/// what is carried over from other days, and what the user can add.
struct HomeContentView: View {
    let viewModel: DashboardViewModel
    let tagStore: SleepTagStore
    let ratingStore: SubjectiveRatingStore
    let onShiftDay: (Int) -> Void
    let onCalloutTap: () -> Void

    var body: some View {
        let night = viewModel.home
        let isLoading = viewModel.isSyncing && !night.hasScore
        VStack(spacing: 22) {
            VStack(spacing: 20) {
                VStack(spacing: 4) {
                    HomeDateRow(date: viewModel.selectedDate, isSyncing: viewModel.isSyncing && night.hasScore, onShift: onShiftDay)
                    HomeScoreView(night: night, isLoading: isLoading)
                    if let callout = viewModel.callout, !isLoading, !tagStore.isUnexplained(viewModel.selectedDate) {
                        NightCalloutPill(callout: callout, answers: tagStore.activeTags(for: viewModel.selectedDate).map(\.name),
                                         onTap: onCalloutTap)
                    }
                    if let tonight = viewModel.tonight, viewModel.eveningOutlook?.isHot(tonight.difference) == true, !isLoading {
                        EveningPill(rise: tonight.difference)
                    }
                }
                if let timeline = NightTimeline(stages: viewModel.lastNightStages) {
                    NightCard(timeline: timeline,
                              heartRate: SignalCurve(series: viewModel.lastNightHeartRateSeries, interval: timeline.interval))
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
                    if let stress = viewModel.stress { StressTile(stress: stress) }
                }
                if let evening = viewModel.evening {
                    EveningCard(evening: evening, isHot: viewModel.eveningOutlook?.isHot(evening.difference) == true)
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
