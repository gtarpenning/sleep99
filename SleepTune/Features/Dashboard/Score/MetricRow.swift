import SwiftUI

struct MetricRow: View {
    let reading: MetricReading
    let showsPoints: Bool

    var body: some View {
        MetricRowLayout(showsPoints: showsPoints) {
            Text(reading.metric.name)
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
            RangeTrack(reading)
            Text(reading.text)
                .font(.callout.weight(.semibold))
                .foregroundStyle(reading.tone.color)
            Text(reading.pointsLost > 0 ? "−\(reading.pointsLost)" : "·")
                .font(.subheadline.weight(reading.pointsLost >= 5 ? .semibold : .regular))
                .foregroundStyle(reading.pointsLost > 0 ? DS.textPrimary : DS.textTertiary)
        }
        .frame(minHeight: 48)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(reading.metric.name), \(reading.text)")
        .accessibilityValue(reading.standing + (reading.pointsLost > 0 ? ", \(reading.pointsLost) points lost" : ""))
        .accessibilityAddTraits(.isButton)
    }
}
