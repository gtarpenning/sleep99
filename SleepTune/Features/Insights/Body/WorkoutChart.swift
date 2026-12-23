import Charts
import SwiftUI

/// Every workout by the morning's recovery and how it compared with those around it.
struct WorkoutChart: View {
    let finding: WorkoutReadiness.Finding
    let limit: Double

    private func middle(_ isGood: Bool) -> (from: Double, to: Double, value: Double)? {
        let points = finding.points.filter { ($0.recovery >= limit) == isGood }
        guard let from = points.map(\.recovery).min(), let to = points.map(\.recovery).max(),
              let value = TrendMath.median(points.map(\.difference)) else { return nil }
        return (from, to, value)
    }

    var body: some View {
        Chart {
            RuleMark(y: .value("Usual", 0)).foregroundStyle(DS.quietLine).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            ForEach(finding.points.enumerated(), id: \.offset) { _, point in
                PointMark(x: .value("Recovery", point.recovery), y: .value(finding.measure.rawValue, point.difference))
                    .foregroundStyle(point.recovery >= limit ? DS.recoveryArc : DS.quietBar)
                    .symbolSize(26)
                    .opacity(0.75)
            }
            ForEach([false, true], id: \.self) { isGood in
                if let middle = middle(isGood) {
                    RuleMark(xStart: .value("From", middle.from), xEnd: .value("To", middle.to), y: .value("Middle", middle.value))
                        .foregroundStyle(isGood ? DS.recoveryArc : DS.textSecondary)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                }
            }
        }
        .chartXScale(domain: .automatic(includesZero: false))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 5)) { AxisValueLabel().foregroundStyle(DS.textSecondary) }
        }
        .chartXAxisLabel(position: .bottom, alignment: .center) {
            Text("Recovery that morning").font(.caption).foregroundStyle(DS.textSecondary)
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { mark in
                AxisValueLabel {
                    if let value = mark.as(Double.self) {
                        Text((value / 100).formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always(includingZero: false))))
                    }
                }
                .foregroundStyle(DS.textSecondary)
            }
        }
        .accessibilityLabel("\(finding.measure.rawValue) of \(finding.points.count) workouts by recovery")
        .accessibilityValue(finding.changeText)
    }
}
