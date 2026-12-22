import SwiftUI

/// The night picture opened up: any signal over the stages, how long each stage
/// lasted, and the times around it.
struct NightPage: View {
    let viewModel: DashboardViewModel
    @State private var signal = NightSignal.heartRate

    private var available: [NightSignal] { NightSignal.allCases.filter { series($0) != nil } }

    var body: some View {
        DetailPage(title: "\(viewModel.selectedDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))") {
            if let timeline = NightTimeline(stages: viewModel.lastNightStages) {
                NightChart(timeline: timeline, signal: signal,
                           curve: SignalCurve(series: series(signal), interval: timeline.interval))
                if available.count > 1 {
                    Picker("Signal", selection: $signal) {
                        ForEach(available) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                StageTotals(timeline: timeline, sleep: viewModel.home.sleep)
                FactCard {
                    if let inBed = viewModel.inBedInterval { FactRow("In bed", Self.text(inBed)) }
                    FactRow("Asleep", Self.text(timeline.interval))
                    if let timing = viewModel.wakeTiming {
                        FactRow("Alarm, going by your mornings", HomeMetric.clockText(minuteOfDay: timing.alarmMinute))
                    }
                }
            }
        }
    }

    private func series(_ signal: NightSignal) -> SleepChartSeries? {
        switch signal {
        case .heartRate: viewModel.lastNightHeartRateSeries
        case .hrv: viewModel.lastNightHRVSeries
        case .breathing: viewModel.lastNightRespiratoryRateSeries
        }
    }

    private static func text(_ interval: DateInterval) -> String {
        "\(HomeMetric.clockText(interval.start)) to \(HomeMetric.clockText(interval.end))"
    }
}
