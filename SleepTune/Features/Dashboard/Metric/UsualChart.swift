import Charts
import SwiftUI

/// A metric's nights as dots over the band of its usual range.
struct UsualChart: View {
    let metric: HomeMetric
    let points: [MetricHistory.Point]
    let usual: UsualRange?
    let picked: MetricHistory.Point?
    @Binding var selected: Date?

    private var domain: ClosedRange<Double> {
        let values = points.map(\.value) + (usual.map { [$0.low, $0.high] } ?? [])
        let low = values.min() ?? 0, high = values.max() ?? 1
        let margin = max((high - low) * 0.08, metric.step)
        return (low - margin)...(high + margin)
    }

    /// The band's edges, or its middle when they would be written over each other.
    private var labels: [Double] {
        guard let usual else { return [] }
        let isNarrow = usual.high - usual.low < (domain.upperBound - domain.lowerBound) * 0.14
        return isNarrow ? [usual.median] : [usual.low, usual.high]
    }

    private var dates: [Date] {
        guard let first = points.first?.date, let last = points.last?.date, first < last else { return [] }
        return [first, points[points.count / 2].date, last]
    }

    var body: some View {
        let marked = picked ?? points.last
        Chart {
            if let usual, let first = points.first, let last = points.last {
                RectangleMark(xStart: .value("From", first.date), xEnd: .value("To", last.date),
                              yStart: .value("Low", usual.low), yEnd: .value("High", usual.high))
                    .foregroundStyle(DS.usualRange.opacity(0.45))
                    .cornerRadius(6)
            }
            ForEach(points) { point in
                LineMark(x: .value("Night", point.date), y: .value(metric.name, point.value))
                    .foregroundStyle(DS.quietLine)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            }
            ForEach(points) { point in
                PointMark(x: .value("Night", point.date), y: .value(metric.name, point.value))
                    .foregroundStyle(point.tone == .usual ? DS.textSecondary : point.tone.color)
                    .symbolSize(points.count > 60 ? 12 : 28)
            }
            if let marked {
                PointMark(x: .value("Night", marked.date), y: .value(metric.name, marked.value))
                    .foregroundStyle(DS.textPrimary)
                    .symbolSize(110)
            }
        }
        .chartYScale(domain: domain)
        // Room for the last dot, or it covers the scale.
        .chartXScale(range: .plotDimension(endPadding: 10))
        .chartXSelection(value: $selected)
        .chartXAxis {
            AxisMarks(values: dates) { mark in
                AxisValueLabel(anchor: mark.index == 0 ? .topLeading : mark.index == 1 ? .top : .topTrailing) {
                    if let date = mark.as(Date.self) {
                        Text(Calendar.current.isDateInToday(date) ? "Today" : date.formatted(.dateTime.month(.abbreviated).day()))
                    }
                }
                .foregroundStyle(DS.textSecondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: labels) { mark in
                AxisValueLabel {
                    if let value = mark.as(Double.self) { Text(metric.text(value)) }
                }
                .foregroundStyle(DS.textSecondary)
            }
        }
        .accessibilityLabel("\(metric.name), \(points.count) points against your usual range")
    }
}
