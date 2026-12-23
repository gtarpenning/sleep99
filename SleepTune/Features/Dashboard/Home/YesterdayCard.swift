import SwiftUI

/// The day before the night, in three numbers. Opens `YesterdayPage`.
struct YesterdayCard: View {
    let title: String
    let readings: [MetricReading]

    var body: some View {
        NavigationLink(value: HomeRoute.yesterday) {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text(title)
                        .font(.footnote)
                        .foregroundStyle(DS.textSecondary)
                    Spacer()
                    DisclosureChevron()
                }
                HStack(spacing: 20) {
                    ForEach(readings.prefix(3)) { reading in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(reading.metric.name)
                                .font(.footnote)
                                .foregroundStyle(DS.textSecondary)
                            Text(reading.metric.shortText(reading.value))
                                .font(.body.weight(.semibold))
                                .foregroundStyle(reading.tone.color)
                            RangeTrack(reading)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(reading.standing)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 16)
            .dsCard()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
