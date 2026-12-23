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
            ImpactText(reading: reading)
        }
        .frame(minHeight: 48)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(reading.metric.name), \(reading.text)")
        .accessibilityValue(reading.standing + (reading.pointsPossible > 0 ? ", impact minus \(reading.pointsLost) points" : ""))
        .accessibilityAddTraits(.isButton)
    }
}
