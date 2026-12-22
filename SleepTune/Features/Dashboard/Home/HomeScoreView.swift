import SwiftUI

/// The night's score on a dial that shows the person's usual range, in front of
/// their last 30 scores. Opens the trends.
struct HomeScoreView: View {
    let night: HomeNight
    let isLoading: Bool

    var body: some View {
        if night.hasScore {
            NavigationLink(value: HomeRoute.trends) {
                ScoreDial(night: night, isLoading: false)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(["Score \(Int(night.score.rounded()))", night.scoreComparison].compactMap(\.self).joined(separator: ", "))
            .accessibilityHint("Opens your trends")
            .accessibilityAddTraits(.isButton)
        } else {
            ScoreDial(night: night, isLoading: isLoading)
        }
    }
}
