import SwiftUI

/// What the nights so far say about the user's habits. The Sleep tab says how
/// last night went; this one says what moves it.
struct InsightsView: View {
    /// Anything that calls for a new report.
    private struct Trigger: Equatable {
        let inputs: InsightsViewModel.Inputs
        let savedNights: Int
        let backfill: HistoryBackfill.State
    }

    let viewModel: InsightsViewModel
    let bodyModel: BodyViewModel
    let savedNights: Int
    let backfill: HistoryBackfill.State

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if let since = bodyModel.historyLimit {
                        HistoryLimitCard(since: since)
                            .padding(.horizontal, 20)
                    }
                    BeforeLastNightView(viewModel: viewModel)
                    if bodyModel.hasLoaded {
                        BodyGroupView(findings: bodyModel.findings)
                            .padding(.horizontal, 20)
                    }
                    if viewModel.hasLoaded {
                        InsightListView(report: viewModel.report)
                            .padding(.horizontal, 20)
                    }
                }
                .padding(.vertical, 12)
            }
            .background(DS.bg)
            .navigationTitle("Insights")
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationDestination(for: InsightBehaviour.self) { behaviour in
                InsightDetailView(report: viewModel.report, behaviour: behaviour)
            }
            .navigationDestination(for: BodyRoute.self) { route in
                BodyDestinationView(route: route, findings: bodyModel.findings)
            }
            .navigationDestination(for: AutoTag.self) { tag in
                AutoTagDetailView(viewModel: viewModel, tag: tag)
            }
        }
        .task(id: Trigger(inputs: viewModel.inputs, savedNights: savedNights, backfill: backfill)) {
            await viewModel.refresh()
            await bodyModel.refresh()
        }
    }
}
