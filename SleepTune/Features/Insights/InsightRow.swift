import SwiftUI

struct InsightRow: View {
    let entry: InsightReport.Entry

    private var subtitle: String {
        if entry.confidence != .learning, let metric = entry.headline?.metric { return metric.title }
        return entry.nightsMissing > 0 ? "\(entry.nightsWith.nightsText) so far" : "No change so far"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.behaviour.icon)
                .font(.body)
                .foregroundStyle(DS.textPrimary)
                .frame(width: 38, height: 38)
                .background(DS.surfaceHigh, in: .rect(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.behaviour.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(DS.textPrimary)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
            }
            Spacer(minLength: 8)
            if entry.nightsMissing > 0 {
                InsightPill(text: entry.nightsMissing == 1 ? "1 more night" : "\(entry.nightsMissing) more nights")
            } else if let insight = entry.headline, insight.confidence != .learning {
                InsightPill(insight: insight)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(DS.textTertiary)
                .accessibilityHidden(true)
        }
        .padding(14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
