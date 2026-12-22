import SwiftUI

/// The whole night in one picture. Opens `NightPage`.
struct NightCard: View {
    let timeline: NightTimeline
    let heartRate: SignalCurve
    let usualHeartRate: Double?

    var body: some View {
        NavigationLink(value: HomeRoute.night) {
            VStack(spacing: 8) {
                VStack(spacing: 8) {
                    StageLanes(timeline: timeline)
                    if let usualHeartRate, heartRate.points.count > 1 {
                        HeartRateStripe(curve: heartRate, usual: usualHeartRate)
                    }
                }
                HStack {
                    Text(HomeMetric.clockText(timeline.interval.start))
                    Spacer()
                    StageLegend(stages: timeline.lanes.filter(\.isAsleep))
                    Spacer()
                    Text(HomeMetric.clockText(timeline.interval.end))
                }
                .font(.footnote)
                .foregroundStyle(DS.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("""
            Sleep stages and heart rate, from \(HomeMetric.clockText(timeline.interval.start)) \
            to \(HomeMetric.clockText(timeline.interval.end))
            """)
        .accessibilityAddTraits(.isButton)
    }
}
