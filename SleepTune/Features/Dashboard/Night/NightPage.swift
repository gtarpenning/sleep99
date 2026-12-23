import SwiftUI

/// The night picture opened up: all signals or one of them over the stages, how
/// long each stage lasted, and the times around it.
struct NightPage: View {
    let viewModel: DashboardViewModel
    /// Nil for all of them.
    @State private var signal: NightSignal?

    var body: some View {
        DetailPage(title: "\(viewModel.selectedDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))") {
            if let timeline = NightTimeline(stages: viewModel.lastNightStages) {
                let lines = viewModel.nightLines(in: timeline.interval)
                NightChart(timeline: timeline, lines: lines.filter { signal == nil || $0.signal == signal })
                if lines.count > 1 {
                    Picker("Signal", selection: $signal) {
                        Text("All").tag(NightSignal?.none)
                        ForEach(lines) { Text($0.signal.rawValue).tag(NightSignal?.some($0.signal)) }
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

    private static func text(_ interval: DateInterval) -> String {
        "\(HomeMetric.clockText(interval.start)) to \(HomeMetric.clockText(interval.end))"
    }
}
