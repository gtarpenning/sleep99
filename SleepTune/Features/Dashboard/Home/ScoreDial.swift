import SwiftUI

struct ScoreDial: View {
    private static let height = 164.0

    let night: HomeNight
    let isLoading: Bool
    /// Grows with the text size, as far as the dial still fits a small phone.
    @ScaledMetric(relativeTo: .largeTitle) private var textScale = 1.0

    private var scale: Double { min(max(textScale, 1), 1.35) }
    private var color: Color { DS.scoreColor(for: night.score) }

    var body: some View {
        ZStack {
            ScoreBars(scores: night.trail, color: color, scale: scale)
            ScoreArc(position: night.hasScore ? night.usualScore?.position(of: night.score) : nil, color: color, scale: scale)
            VStack(spacing: 0) {
                if isLoading {
                    ProgressView().controlSize(.large)
                } else {
                    Text(night.hasScore ? "\(Int(night.score.rounded()))" : "–")
                        .font(.system(size: 80 * scale, weight: .bold, design: .rounded))
                        .foregroundStyle(night.hasScore ? color : DS.textTertiary)
                        .contentTransition(.numericText())
                        .animation(.spring(duration: 0.5), value: night.score)
                    if !night.hasScore {
                        Text("No sleep recorded")
                            .font(.footnote)
                            .foregroundStyle(DS.textSecondary)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: ScoreArc.radius * 1.75 * scale)
            // Down from the middle of the bars to the middle of the dial.
            .offset(y: (ScoreArc.centerY - Self.height / 2) * scale)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Self.height * scale)
        .animation(.spring(duration: 0.5), value: night.score)
    }
}
