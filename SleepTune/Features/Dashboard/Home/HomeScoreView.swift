import SwiftUI

/// The night's score, and how it compares with the person's usual one.
struct HomeScoreView: View {
    let night: HomeNight
    let isLoading: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var size = 80

    private var score: Int { Int(night.score.rounded()) }

    var body: some View {
        VStack(spacing: 0) {
            Text(night.hasScore ? "\(score)" : "–")
                .font(.system(size: min(size, 120), weight: .bold, design: .rounded))
                .foregroundStyle(night.hasScore ? DS.scoreColor(for: night.score) : DS.textTertiary)
                .contentTransition(.numericText())
                .animation(.spring(duration: 0.5), value: score)
                .opacity(isLoading ? 0 : 1)
                .overlay {
                    if isLoading { ProgressView().controlSize(.large) }
                }
                .accessibilityLabel(night.hasScore ? "Score \(score)" : "No score")
            if night.hasScore {
                NavigationLink(value: HomeRoute.trends) {
                    HStack(spacing: 8) {
                        if night.trail.count > 1 { ScoreSparkline(scores: night.trail) }
                        Text(night.scoreComparison)
                            .font(.subheadline)
                        DisclosureChevron()
                    }
                    .foregroundStyle(DS.textSecondary)
                    .frame(minHeight: 36)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens your trends")
            } else {
                Text(isLoading ? "Reading your night" : "No sleep recorded")
                    .font(.subheadline)
                    .foregroundStyle(DS.textSecondary)
                    .frame(minHeight: 36)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
