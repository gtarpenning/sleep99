import SwiftUI

/// Shown in the evening, only when the heart beats faster than steps and the hour explain.
struct EveningPill: View {
    let rise: Double

    var body: some View {
        NavigationLink(value: HomeRoute.tonight) {
            Label("Running hot tonight \(EveningHeart.text(rise))", systemImage: "flame")
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(DS.orange)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(DS.orange.opacity(0.12), in: .capsule)
                .overlay(Capsule().strokeBorder(DS.orange.opacity(0.3), lineWidth: 0.5))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}
