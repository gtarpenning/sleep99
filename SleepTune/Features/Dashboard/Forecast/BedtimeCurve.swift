import Charts
import SwiftUI

/// The expected sleeping heart rate by when one falls asleep, with the likely range around it.
struct BedtimeCurve: View {
    let tonight: TonightForecast
    let step: TonightForecast.Step
    /// With hours under it, and to be dragged along.
    var chosen: Binding<Date?>?

    private var domain: ClosedRange<Double> {
        let low = tonight.steps.map(\.forecast.low).min() ?? tonight.usual, high = tonight.steps.map(\.forecast.high).max() ?? tonight.usual
        return min(low, tonight.usual) - 2...max(high, tonight.usual) + 2
    }

    private var hours: [Date] {
        tonight.steps.map(\.bedtime).filter { Calendar.current.component(.minute, from: $0) == 0 }
    }

    var body: some View {
        Chart {
            range
            usual
            line
            marker
        }
        .chartYScale(domain: domain)
        .chartXScale(range: .plotDimension(startPadding: chosen == nil ? 0 : 12, endPadding: 12))
        .chartYAxis(.hidden)
        .chartXAxis {
            if chosen != nil {
                AxisMarks(values: hours) { _ in
                    AxisValueLabel(format: .dateTime.hour(), anchor: .top)
                        .foregroundStyle(DS.textSecondary)
                }
            }
        }
        .chartXSelection(value: touched)
        .allowsHitTesting(chosen != nil)
        .accessibilityElement()
        .accessibilityLabel("Asleep by")
        .accessibilityValue("\(HomeMetric.clockText(step.bedtime)), \(HeartForecast.whole(step.forecast.expected)) beats per minute")
        .accessibilityAdjustableAction { direction in
            guard let index = tonight.steps.firstIndex(where: { $0.id == step.id }) else { return }
            let next = index + (direction == .increment ? 1 : -1)
            if tonight.steps.indices.contains(next) { chosen?.wrappedValue = tonight.steps[next].bedtime }
        }
        .accessibilityHidden(chosen == nil)
    }

    private var touched: Binding<Date?> {
        Binding {
            nil
        } set: { date in
            // Letting go reports nothing, which must not undo the choice.
            if let date { chosen?.wrappedValue = tonight.step(at: date).bedtime }
        }
    }

    private var range: some ChartContent {
        ForEach(tonight.steps) { step in
            AreaMark(x: .value("Asleep by", step.bedtime), yStart: .value("Low", step.forecast.low), yEnd: .value("High", step.forecast.high))
                .foregroundStyle(DS.lavender.opacity(0.16))
        }
    }

    private var usual: some ChartContent {
        RuleMark(y: .value("Usual", tonight.usual))
            .foregroundStyle(DS.quietBar)
            .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 4]))
            .annotation(position: .bottom, alignment: .leading, spacing: 3) {
                if chosen != nil {
                    Text("usual \(HeartForecast.whole(tonight.usual))")
                        .font(.caption)
                        .foregroundStyle(DS.textSecondary)
                }
            }
    }

    private var line: some ChartContent {
        ForEach(tonight.steps) { step in
            LineMark(x: .value("Asleep by", step.bedtime), y: .value("Heart rate", step.forecast.expected))
                .foregroundStyle(DS.lavender)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
    }

    @ChartContentBuilder private var marker: some ChartContent {
        if chosen != nil {
            RuleMark(x: .value("Asleep by", step.bedtime))
                .foregroundStyle(DS.textPrimary.opacity(0.35))
                .lineStyle(StrokeStyle(lineWidth: 1))
        }
        PointMark(x: .value("Asleep by", step.bedtime), y: .value("Heart rate", step.forecast.expected))
            .foregroundStyle(DS.textPrimary)
            .symbolSize(chosen == nil ? 110 : 280)
    }
}
