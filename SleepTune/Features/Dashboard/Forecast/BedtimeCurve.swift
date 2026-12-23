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

    /// Leaves the other side of the usual line free for its label.
    private var startsLow: Bool { (tonight.steps.first?.forecast.expected ?? 0) < tonight.usual }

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
        .chartXScale(range: .plotDimension(startPadding: 14, endPadding: 14))
        .chartYAxis(.hidden)
        .chartXAxis {
            if chosen != nil {
                AxisMarks(values: hours) { mark in
                    AxisValueLabel(anchor: .top) {
                        if let hour = mark.as(Date.self) { Text(HomeMetric.clockText(hour).replacing(":00", with: "")) }
                    }
                    .foregroundStyle(DS.textSecondary)
                }
            }
        }
        .chartOverlay { proxy in
            if let chosen {
                Color.clear
                    .contentShape(.rect)
                    .modifier(SidewaysDrag { x in
                        if let date = proxy.value(atX: x, as: Date.self) { chosen.wrappedValue = tonight.step(at: date).bedtime }
                    })
            }
        }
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
            .annotation(position: startsLow ? .top : .bottom, alignment: .leading, spacing: 3) {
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
