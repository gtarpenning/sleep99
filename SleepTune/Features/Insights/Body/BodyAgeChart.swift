import Charts
import SwiftUI

/// Body age week by week, under the line of the real age.
struct BodyAgeChart: View {
    let history: BodyAgeHistory

    private var domain: ClosedRange<Double> {
        let values = history.points.map(\.value) + history.points.map { history.profile.age(on: $0.date) }
        return ((values.min() ?? 0) - 1)...((values.max() ?? 1) + 1)
    }

    var body: some View {
        let points = history.points
        Chart {
            ForEach(points) { point in
                LineMark(x: .value("Week", point.date), y: .value("Age", history.profile.age(on: point.date)), series: .value("Line", "Your age"))
                    .foregroundStyle(DS.quietLine)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            }
            ForEach(points) { point in
                LineMark(x: .value("Week", point.date), y: .value("Age", point.value), series: .value("Line", "Body age"))
                    .foregroundStyle(DS.lavender)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
            if let last = points.last {
                PointMark(x: .value("Week", last.date), y: .value("Age", last.value))
                    .foregroundStyle(DS.textPrimary)
                    .symbolSize(90)
            }
            if let first = points.first {
                PointMark(x: .value("Week", first.date), y: .value("Age", history.profile.age(on: first.date)))
                    .opacity(0)
                    .annotation(position: .topTrailing, spacing: 2) {
                        Text("Your age").font(.caption).foregroundStyle(DS.textSecondary)
                    }
            }
        }
        .chartYScale(domain: domain)
        .chartXScale(range: .plotDimension(endPadding: 8))
        .chartXAxis {
            AxisMarks(values: .stride(by: .month, count: 3)) {
                AxisValueLabel(format: .dateTime.month(.abbreviated)).foregroundStyle(DS.textSecondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) {
                AxisGridLine().foregroundStyle(DS.borderFaint)
                AxisValueLabel().foregroundStyle(DS.textSecondary)
            }
        }
        .accessibilityLabel("Body age over the last year")
    }
}
