import SwiftUI

/// Rows in one card with a line between each.
struct FactCard<Rows: View>: View {
    @ViewBuilder let rows: Rows

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: rows) { subviews in
                ForEach(subviews) { row in
                    if row.id != subviews.first?.id { Divider().overlay(DS.border) }
                    row
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 2)
        .dsCard()
    }
}
