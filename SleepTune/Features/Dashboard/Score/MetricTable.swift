import SwiftUI

/// Every reading of a page, each against its usual range.
struct MetricTable: View {
    let readings: [MetricReading]
    let category: SleepIndicatorCategory
    let showsPoints: Bool

    var body: some View {
        VStack(spacing: 0) {
            MetricRowLayout(showsPoints: showsPoints) {
                Text("")
                Text(readings.contains { $0.usual != nil } ? "your usual" : "").frame(maxWidth: .infinity)
                Text("")
                Text("impact")
            }
            .font(.caption)
            .foregroundStyle(DS.textSecondary)
            .padding(.bottom, 8)
            .accessibilityHidden(true)
            ForEach(readings) { reading in
                Divider().overlay(DS.border)
                NavigationLink(value: HomeRoute.metric(reading.metric, category)) {
                    MetricRow(reading: reading, showsPoints: showsPoints)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .dsCard()
    }
}
