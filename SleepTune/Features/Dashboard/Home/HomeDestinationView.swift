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
                EveningPage(evening: evening, outlook: viewModel.eveningOutlook)
            }
        case .tonight:
            if let tonight = viewModel.tonight {
                @Bindable var viewModel = viewModel
                TonightPage(tonight: tonight, evening: viewModel.tonightEvening,
                            isHot: viewModel.tonightEvening.map { viewModel.eveningOutlook?.isHot($0.difference) == true } ?? false,
                            record: viewModel.forecastRecord, chosenBedtime: $viewModel.chosenBedtime)
            }
        case .forecast:
            if let forecast = viewModel.forecast {
                ForecastPage(forecast: forecast, record: viewModel.forecastRecord) {
                    if let tagStore = viewModel.tagStore {
                        CausePicker(causes: NightCallout.causes, date: viewModel.selectedDate, tagStore: tagStore, onToggle: viewModel.toggleCause)
                    }
                }
            }
        case .metric(let metric, let category):
            MetricPage(metric: metric, category: category, viewModel: viewModel, insights: insights, bodyModel: bodyModel)
        case .insight(let behaviour):
            InsightDetailView(report: insights.report, behaviour: behaviour)
        case .autoTag(let tag):
            AutoTagDetailView(viewModel: insights, tag: tag)
        case .debt:
            SleepDebtPage(viewModel: viewModel)
        case .debtNights:
            DebtNightsPage(viewModel: viewModel)
        case .bestBedtime:
            BodyDestinationView(route: .bestBedtime, findings: bodyModel.findings)
        }
    }
}
