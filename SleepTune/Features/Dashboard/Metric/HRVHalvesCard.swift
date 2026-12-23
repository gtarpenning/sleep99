import SwiftUI

/// How the night began and how it ended.
struct HRVHalvesCard: View {
    let halves: HRVHalves

    var body: some View {
        FactCard {
            if let summary = halves.summary {
                Text(summary)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(DS.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            }
            ReadingRow(name: "First 3 hours", reading: halves.early)
            ReadingRow(name: "Last 3 hours", reading: halves.late)
        }
    }
}
