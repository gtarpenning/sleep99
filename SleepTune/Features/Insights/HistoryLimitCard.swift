import SwiftUI

/// Shown while Health only shares recent history, which most of this tab can't work with.
/// There is no link to the page where that is changed, so it is spelled out.
struct HistoryLimitCard: View {
    let since: Date
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Health only goes back to \(since, format: .dateTime.month(.abbreviated).day())", systemImage: "calendar.badge.exclamationmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(DS.textPrimary)
            Text("Insights need months of nights. In Settings, open Privacy & Security, Health, SleepTune, and choose All Recorded Data.")
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(.borderedProminent)
            .tint(DS.purple)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .dsCard()
    }
}
