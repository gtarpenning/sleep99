import SwiftUI

/// Says so when two behaviours share too many nights to be told apart.
struct InsightOverlapCard: View {
    let behaviour: InsightBehaviour
    let overlap: InsightReport.Overlap

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: behaviour.icon)
                Image(systemName: "link").foregroundStyle(DS.textTertiary)
                Image(systemName: overlap.other.icon)
            }
            .foregroundStyle(DS.textPrimary)
            .accessibilityHidden(true)
            Text("Often the same nights as \(overlap.other.plural)")
                .font(.headline)
                .foregroundStyle(DS.textPrimary)
            Text("\(overlap.shared) of these \(overlap.total) nights had both, so we can't tell which one did it.")
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .dsCard()
        .accessibilityElement(children: .combine)
    }
}
