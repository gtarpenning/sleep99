import SwiftUI

/// One metric over time. The same page for every metric, so it only has to be
/// learned once.
struct MetricPage: View {
    let metric: HomeMetric
    let category: SleepIndicatorCategory
    let viewModel: DashboardViewModel
    let insights: InsightsViewModel
    let bodyModel: BodyViewModel
    @State private var history: MetricHistory?
    @State private var range = MetricRange.month
    @State private var selected: Date?

    private var reading: MetricReading? { viewModel.home.reading(metric, in: category) }

    private var insight: Insight<InsightBehaviour>? {
        guard let measure = metric.insightMetric else { return nil }
        return insights.report.entries.lazy.compactMap { entry in
            entry.insights.first { $0.metric == measure && $0.confidence != .learning }
        }.first
    }

    var body: some View {
        DetailPage(title: metric.name) {
            if let history {
                let points = history.points(range)
                let picked = selected.flatMap { date in points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) } }
                if let picked {
                    BigValue(value: metric.text(picked.value), line: pickedText(picked.date))
                } else {
                    BigValue(value: reading?.text ?? "–", line: reading?.standing ?? "No reading this night")
                }
                VStack(spacing: 14) {
                    UsualChart(metric: metric, points: points, usual: history.usual, picked: picked, selected: $selected)
                        .frame(height: 200)
                    Picker("Range", selection: $range) {
                        ForEach(MetricRange.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(14)
                .dsCard()
                if metric == .overnightHRV, let halves = viewModel.hrvHalves { HRVHalvesCard(halves: halves) }
                MetricFacts(metric: metric, reading: reading, history: history,
                            target: viewModel.targets[metric.rawValue], insight: insight,
                            best: metric == .bedtime ? bodyModel.findings.bedtime : nil)
            }
        }
        .sensoryFeedback(.selection, trigger: selected.map { Calendar.current.startOfDay(for: $0) })
        // Again when more nights come in, as during the first import.
        .task(id: viewModel.pastNights.count) {
            let nights = (try? await viewModel.nightStore.latest(MetricRange.year.rawValue, endingAt: viewModel.selectedDate)) ?? []
            history = MetricHistory(metric: metric, nights: nights, date: viewModel.selectedDate, reading: reading)
            if !insights.hasLoaded { await insights.refresh() }
            if metric == .bedtime, !bodyModel.hasLoaded { await bodyModel.refresh() }
        }
    }

    private func pickedText(_ date: Date) -> String {
        let day = date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        return range == .year ? "Average, week to \(day)" : day
    }
}
