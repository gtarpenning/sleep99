import SwiftUI

/// One insight with the nights behind it.
struct TopInsightCard: View {
    let insight: Insight<InsightBehaviour>
    let plot: NightPlot

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(insight.headline)
                        .font(.title3.bold())
                        .foregroundStyle(DS.textPrimary)
                    if let lastNight = plot.lastNightText(insight.behaviour, insight.metric) {
                        Text(lastNight)
                            .font(.footnote)
                            .foregroundStyle(DS.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                InsightPill(insight: insight)
            }
            NightDotPlot(plot: plot, insight: insight, showsAxis: false)
        }
        .padding(16)
        .dsCard()
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
