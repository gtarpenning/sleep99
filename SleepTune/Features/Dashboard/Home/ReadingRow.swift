import SwiftUI

/// A reading against its usual range, in a `FactCard`.
struct ReadingRow: View {
    let name: String
    let reading: MetricReading

    var body: some View {
        MetricRowLayout(showsPoints: false) {
            Text(name)
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
            RangeTrack(reading)
            Text(reading.text)
                .font(.callout.weight(.semibold))
                .foregroundStyle(reading.tone.color)
            EmptyView()
        }
        .frame(minHeight: 46)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(reading.text)")
        .accessibilityValue(reading.standing)
    }
}
