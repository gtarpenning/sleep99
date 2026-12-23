import SwiftUI

/// One behaviour opened up: its main change drawn large, then the other ones.
struct InsightDetailView: View {
    let report: InsightReport
    let behaviour: InsightBehaviour
    var kind = NightKind.all

    private var entry: InsightReport.Entry? { report.entry(for: behaviour) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let entry, let insight = entry.headline {
                    InsightDetailHeader(insight: insight)
                    VStack(alignment: .leading, spacing: 14) {
                        NightDotPlot(plot: report.plot(behaviour, insight.metric), insight: insight, showsAxis: true)
                        Text(report.plot(behaviour, insight.metric).lastNight == nil
                             ? "Each dot is a \(kind.night)." : "Each dot is a \(kind.night). The ring is last night.")
                            .font(.footnote)
                            .foregroundStyle(DS.textSecondary)
                    }
                    .padding(16)
                    .dsCard()

                    if let overlap = report.overlap(of: insight) {
                        InsightOverlapCard(behaviour: behaviour, overlap: overlap)
                    }
                    if entry.insights.count > 1 {
                        OtherChangesView(insights: Array(entry.insights.dropFirst()))
                    }
                } else if let entry {
                    InsightCountdownView(entry: entry)
                }
            }
            .padding(20)
        }
        .background(DS.bg)
        .navigationTitle(behaviour.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
