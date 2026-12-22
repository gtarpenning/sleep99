import SwiftUI

/// A Sleep or Recovery score taken apart: what cost the points, then every reading.
struct ScorePage: View {
    let breakdown: ScoreBreakdown
    @ScaledMetric(relativeTo: .largeTitle) private var size = 54

    var body: some View {
        DetailPage(title: breakdown.category.displayName) {
            HStack(spacing: 10) {
                Image(systemName: breakdown.category.iconName)
                    .font(.title2)
                    .accessibilityHidden(true)
                Text("\(breakdown.score)")
                    .font(.system(size: min(size, 84), weight: .bold, design: .rounded))
            }
            .foregroundStyle(breakdown.category.color)

            VStack(spacing: 10) {
                PointsBar(breakdown: breakdown)
                LossText(cause: breakdown.cause)
            }
            MetricTable(readings: breakdown.readings, category: breakdown.category, showsPoints: true)
        }
    }
}
