import SwiftUI

struct CardMetricRow: View {
    let reading: MetricReading

    var body: some View {
        VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(reading.metric.name)
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
                Spacer(minLength: 0)
                Text(reading.text)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(reading.tone.color)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            RangeTrack(reading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(reading.standing)
    }
}
