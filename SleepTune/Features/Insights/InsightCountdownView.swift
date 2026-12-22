import SwiftUI

/// A behaviour without enough nights to compare.
struct InsightCountdownView: View {
    let entry: InsightReport.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(entry.nightsMissing > 0 ? "\(entry.nightsMissing.nightsText) to go" : "Not enough sleep data yet")
                .font(.title.bold())
                .foregroundStyle(DS.textPrimary)
            Text("It takes \(InsightEngine.minimumNights) nights with \(entry.behaviour.plural) and \(InsightEngine.minimumNights) without to compare them. You have \(entry.nightsWith) with so far.")
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
        }
    }
}
