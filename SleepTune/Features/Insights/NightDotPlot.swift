import SwiftUI

/// One dot per night in two rows, with and without the behaviour. The line is
/// the middle night of the row; the ring is last night.
struct NightDotPlot: View {
    let plot: NightPlot
    let insight: Insight<InsightBehaviour>
    let showsAxis: Bool

    @ScaledMetric(relativeTo: .footnote) private var labelWidth = 92.0

    private var rowHeight: CGFloat { showsAxis ? 76 : 48 }
    private var color: Color {
        insight.isGood.map { $0 ? DS.green : DS.orange } ?? DS.textPrimary
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(insight.behaviour.withLabel)
                        .foregroundStyle(DS.textPrimary)
                        .frame(height: rowHeight)
                    Text(insight.behaviour.withoutLabel)
                        .foregroundStyle(DS.textSecondary)
                        .frame(height: rowHeight)
                }
                .font(.footnote)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(width: labelWidth, alignment: .leading)

                VStack(spacing: 0) {
                    NightDotRow(values: plot.with, median: plot.medianWith, range: plot.range,
                                ring: plot.lastNight?.did == true ? plot.lastNight?.value : nil,
                                dotColor: color.opacity(0.75), lineColor: color)
                        .frame(height: rowHeight)
                    NightDotRow(values: plot.without, median: plot.medianWithout, range: plot.range,
                                ring: plot.lastNight?.did == false ? plot.lastNight?.value : nil,
                                dotColor: DS.textTertiary, lineColor: DS.textPrimary)
                        .frame(height: rowHeight)
                }
            }
            if showsAxis {
                NightAxis(range: plot.range, metric: insight.metric)
                    .padding(.leading, labelWidth + 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
    }

    private var summary: String {
        guard let with = plot.medianWith, let without = plot.medianWithout else { return "" }
        let behaviour = insight.behaviour, metric = insight.metric
        return "\(behaviour.withLabel): typically \(metric.valueText(with)). \(behaviour.withoutLabel): \(metric.valueText(without))."
    }
}
