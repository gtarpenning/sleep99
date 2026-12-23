import SwiftUI

struct InsightRow: View {
    let entry: InsightReport.Entry

    private var subtitle: String {
        if entry.confidence != .learning, let metric = entry.headline?.metric { return metric.title }
        return entry.nightsMissing > 0 ? "\(entry.nightsWith.nightsText) so far" : "No change so far"
    }

    var body: some View {
        IconRow(icon: entry.behaviour.icon, name: entry.behaviour.name, subtitle: subtitle) {
            if entry.nightsMissing > 0 {
                InsightPill(text: entry.nightsMissing == 1 ? "1 more night" : "\(entry.nightsMissing) more nights")
            } else if let insight = entry.headline, insight.confidence != .learning {
                InsightPill(insight: insight)
            }
        }
    }
}
