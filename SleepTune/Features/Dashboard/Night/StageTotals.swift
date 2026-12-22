import SwiftUI

/// Time in each stage, against the usual amount of it.
struct StageTotals: View {
    let timeline: NightTimeline
    let sleep: ScoreBreakdown
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        FactCard {
            ForEach(timeline.lanes.reversed(), id: \.self) { stage in
                let reading = sleep.readings.first { $0.metric == stage.metric }
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(DS.stageColor(for: stage))
                        .frame(width: 12, height: 12)
                    Text(stage.displayName)
                        .font(.subheadline)
                        .foregroundStyle(DS.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let reading, !textSize.isAccessibilitySize { RangeTrack(reading).frame(width: 130) }
                    Text(reading?.text ?? HomeMetric.rem.text(timeline.minutes(stage)))
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(reading?.tone.color ?? DS.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(minHeight: 46)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

extension SleepStage {
    fileprivate var metric: HomeMetric? {
        switch self {
        case .asleepREM: .rem
        case .asleepCore: .core
        case .asleepDeep: .deep
        case .asleep: .asleep
        case .awake, .inBed: nil
        }
    }
}
