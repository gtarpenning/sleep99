import SwiftUI

/// Half of the home screen's width: one score with the readings that matter
/// most. Opens `ScorePage` with all of them.
struct ScoreCard: View {
    let breakdown: ScoreBreakdown

    var body: some View {
        NavigationLink(value: HomeRoute.score(breakdown.category)) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    Image(systemName: breakdown.category.iconName)
                        .foregroundStyle(breakdown.category.color)
                    Text(breakdown.category.displayName)
                        .foregroundStyle(DS.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Text("\(breakdown.score)")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .foregroundStyle(breakdown.category.color)
                }
                .font(.callout.weight(.semibold))

                ForEach(breakdown.cardReadings) { CardMetricRow(reading: $0) }
                Spacer(minLength: 0)
                Divider().overlay(DS.border)
                HStack(spacing: 6) {
                    Text(breakdown.hiddenCount > 0 ? "\(breakdown.hiddenCount) more" : "Details")
                        .foregroundStyle(DS.textSecondary)
                    if breakdown.hiddenBadCount > 0 {
                        Text("\(breakdown.hiddenBadCount) unusual")
                            .bold()
                            .foregroundStyle(DS.orange)
                    }
                    Spacer(minLength: 0)
                    DisclosureChevron()
                }
                .font(.footnote)
                .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .dsCard()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

extension SleepIndicatorCategory {
    var color: Color {
        switch self {
        case .sleepArchitecture: DS.sleepArc
        case .recovery: DS.recoveryArc
        case .behavior: DS.lavender
        }
    }
}
