import SwiftUI

struct InsightDetailHeader: View {
    let insight: Insight<InsightBehaviour>

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Text(insight.headline)
                    .font(.title.bold())
                    .foregroundStyle(DS.textPrimary)
                Spacer(minLength: 0)
                if insight.confidence != .learning { InsightPill(insight: insight).padding(.top, 4) }
            }
            Text(insight.certainty)
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
        }
    }
}
