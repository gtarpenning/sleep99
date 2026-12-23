import SwiftUI

/// The evening card at half the width.
struct EveningTile: View {
    let evening: EveningHeart
    let isHot: Bool

    var body: some View {
        NavigationLink(value: HomeRoute.evening) {
            HomeTile(title: "Evening HR", value: "\(EveningHeart.text(evening.difference)) bpm", color: isHot ? DS.orange : DS.textPrimary) {
                EmptyView()
            } footer: {
                EveningCurve(evening: evening, isHot: isHot, lineWidth: 1.5)
                    .frame(height: 22)
            }
        }
        .buttonStyle(.plain)
    }
}
