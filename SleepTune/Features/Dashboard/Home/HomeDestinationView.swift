import SwiftUI

/// The page behind a `HomeRoute`.
struct HomeDestinationView: View {
    let route: HomeRoute
    let viewModel: DashboardViewModel
    let insights: InsightsViewModel
    let bodyModel: BodyViewModel

    var body: some View {
        switch route {
        case .trends:
            TrendsView(viewModel: TrendsViewModel(store: viewModel.nightStore))
        case .night:
            NightPage(viewModel: viewModel)
        case .score(let category):
            ScorePage(breakdown: viewModel.home.breakdown(category))
        case .yesterday:
            YesterdayPage(readings: viewModel.home.yesterday, activity: viewModel.activitySnapshot)
        case .evening:
            if let evening = viewModel.evening {
                EveningPage(evening: evening, outlook: viewModel.eveningOutlook, isTonight: false)
            }
        case .tonight:
            if let evening = viewModel.tonight {
                EveningPage(evening: evening, outlook: viewModel.eveningOutlook, isTonight: true)
            }
        case .metric(let metric, let category):
            MetricPage(metric: metric, category: category, viewModel: viewModel, insights: insights, bodyModel: bodyModel)
        case .insight(let behaviour):
            InsightDetailView(report: insights.report, behaviour: behaviour)
        case .debt:
            SleepDebtPage(viewModel: viewModel)
        case .debtNights:
            DebtNightsPage(viewModel: viewModel)
        case .bestBedtime:
            BodyDestinationView(route: .bestBedtime, findings: bodyModel.findings)
        }
    }
}
