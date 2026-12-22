import SwiftUI

/// The best insight up front, then everything else by how sure it is.
struct InsightListView: View {
    let report: InsightReport

    private func rest(_ confidence: InsightConfidence) -> [InsightReport.Entry] {
        report.entries(confidence).filter { $0.id != report.top?.id }
    }

    var body: some View {
        if report.entries.isEmpty {
            InsightsEmptyView()
        } else {
            VStack(alignment: .leading, spacing: 28) {
                if let top = report.top, let insight = top.headline {
                    VStack(alignment: .leading, spacing: 10) {
                        DSSectionHeader(title: "What affects your sleep")
                        NavigationLink(value: top.behaviour) {
                            TopInsightCard(insight: insight, plot: report.plot(insight.behaviour, insight.metric))
                        }
                        .buttonStyle(.plain)
                        if !rest(.clear).isEmpty { InsightGroupView(entries: rest(.clear)) }
                    }
                } else if !rest(.clear).isEmpty {
                    InsightGroupView(title: "What affects your sleep", entries: rest(.clear))
                }
                if !rest(.early).isEmpty {
                    InsightGroupView(title: "Early signs, could be luck", entries: rest(.early))
                }
                if !rest(.learning).isEmpty {
                    InsightGroupView(title: "Still learning", entries: rest(.learning))
                }
            }
        }
    }
}
