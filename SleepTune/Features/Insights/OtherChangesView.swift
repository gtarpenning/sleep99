import SwiftUI

struct OtherChangesView: View {
    let insights: [Insight<InsightBehaviour>]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DSSectionHeader(title: "Everything else")
            VStack(spacing: 0) {
                ForEach(insights, id: \.metric) { insight in
                    if insight.metric != insights.first?.metric {
                        Divider().overlay(DS.border).padding(.horizontal, 14)
                    }
                    HStack {
                        Text(insight.metric.title)
                            .font(.body)
                            .foregroundStyle(DS.textPrimary)
                        Spacer(minLength: 8)
                        InsightPill(insight: insight)
                    }
                    .padding(14)
                    .accessibilityElement(children: .combine)
                }
            }
            .dsCard()
        }
    }
}
