import SwiftUI

/// The whole night in one picture: heart rate over the sleep stages, its lowest
/// point and its average named. Opens `NightPage`.
struct NightCard: View {
    let timeline: NightTimeline
    let heartRate: NightLine?

    var body: some View {
        NavigationLink(value: HomeRoute.night) {
            VStack(spacing: 8) {
                if let heartRate {
                    StagesWithSignals(timeline: timeline, lines: [heartRate], laneHeight: 23, spacing: 5, namesAverage: true)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                } else {
                    StageLanes(timeline: timeline)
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
