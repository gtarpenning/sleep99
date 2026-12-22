import SwiftUI

/// Round numbers under a `NightDotPlot`, on the same scale as its rows.
struct NightAxis: View {
    let range: ClosedRange<Double>
    let metric: InsightMetric

    private var marks: [Double] {
        let span = range.upperBound - range.lowerBound
        let step = metric.axisSteps.first { span / $0 <= 5 } ?? metric.axisSteps.last ?? span
        return Array(stride(from: (range.lowerBound / step).rounded(.up) * step, through: range.upperBound, by: step))
    }

    var body: some View {
        Canvas { context, size in
            let inset = 8.5
            for mark in marks {
                let share = (mark - range.lowerBound) / (range.upperBound - range.lowerBound)
                let label = context.resolve(Text(metric.axisText(mark)).font(.caption).foregroundStyle(DS.textSecondary))
                context.draw(label, at: CGPoint(x: inset + (size.width - 2 * inset) * share, y: size.height / 2))
            }
        }
        .frame(height: 18)
    }
}
