import SwiftUI

/// The number in front of the evening's curve.
struct EveningCard: View {
    let evening: EveningHeart
    let isHot: Bool

    var body: some View {
        NavigationLink(value: HomeRoute.evening) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Evening heart rate")
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
                Text("\(EveningHeart.text(evening.difference)) bpm")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(isHot ? DS.orange : DS.textPrimary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                EveningCurve(evening: evening, isHot: isHot)
                    .padding(.vertical, 12)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0.28), .init(color: .black, location: 0.5)],
                                         startPoint: .leading, endPoint: .trailing))
            }
            .clipShape(.rect(cornerRadius: 18))
            .dsCard()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
