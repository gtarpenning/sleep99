import SwiftUI

struct InsightGroupView: View {
    var title: String?
    let entries: [InsightReport.Entry]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title { DSSectionHeader(title: title) }
            VStack(spacing: 0) {
                ForEach(entries) { entry in
                    if entry.id != entries.first?.id {
                        Divider().overlay(DS.border).padding(.horizontal, 14)
                    }
                    NavigationLink(value: entry.behaviour) { InsightRow(entry: entry) }
                        .buttonStyle(.plain)
                }
            }
            .dsCard()
        }
    }
}
