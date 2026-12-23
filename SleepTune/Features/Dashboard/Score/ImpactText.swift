import SwiftUI

/// Points a metric took off the score, green for none to red for many.
struct ImpactText: View {
    let reading: MetricReading

    var body: some View {
        if reading.pointsPossible > 0 {
            Text(reading.pointsLost > 0 ? "−\(reading.pointsLost)" : "0")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.impact(reading.pointsLost))
        } else {
            // Not part of the score.
            Text("·")
                .font(.subheadline)
                .foregroundStyle(DS.textTertiary)
        }
    }
}
