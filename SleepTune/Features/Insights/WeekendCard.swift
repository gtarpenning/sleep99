import SwiftUI

/// Weekday nights next to weekend nights. Opens the nights behind it.
struct WeekendCard: View {
    let comparison: WeekendComparison

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DSSectionHeader(title: "Weekdays and weekends")
            NavigationLink(value: InsightBehaviour.weekend) {
                VStack(spacing: 0) {
                    Grid(alignment: .trailing, horizontalSpacing: 12, verticalSpacing: 0) {
                        GridRow {
                            Color.clear.frame(height: 0)
                            Text("Weekdays")
                            Text("Weekends")
                        }
                        .font(.caption)
                        .foregroundStyle(DS.textSecondary)
                        .padding(.vertical, 10)
                        ForEach(comparison.rows) { row in
                            Divider().overlay(DS.border)
                            GridRow {
                                Text(row.name)
                                    .font(.subheadline)
                                    .foregroundStyle(DS.textSecondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(row.weekday)
                                    .foregroundStyle(DS.textPrimary)
                                Text(row.weekend)
                                    .foregroundStyle(row.isGood.map { $0 ? DS.green : DS.orange } ?? DS.textPrimary)
                            }
                            .font(.callout.weight(.semibold))
                            .frame(minHeight: 46)
                        }
                    }
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    Divider().overlay(DS.border)
                    FactRow(opening: "Every night")
                }
                .padding(.horizontal, 14)
                .dsCard()
            }
            .buttonStyle(.plain)
        }
    }
}
