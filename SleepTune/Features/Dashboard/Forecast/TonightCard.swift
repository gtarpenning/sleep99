import SwiftUI

/// In the evening, at the top of home: the sleeping heart rate to expect, in front of how it changes with the bedtime.
struct TonightCard: View {
    let tonight: TonightForecast
    let chosenBedtime: Date?

    var body: some View {
        let step = tonight.step(at: chosenBedtime)
        NavigationLink(value: HomeRoute.tonight) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Tonight, asleep by \(HomeMetric.clockText(step.bedtime))")
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
                Text("\(HeartForecast.whole(step.forecast.expected)) bpm")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(step.forecast.isHigh ? DS.orange : DS.textPrimary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                HStack(spacing: 0) {
                    Color.clear.containerRelativeFrame(.horizontal) { width, _ in width * 0.44 }
                    BedtimeCurve(tonight: tonight, step: step)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.07)],
                                             startPoint: .leading, endPoint: .trailing))
                }
                .padding(.vertical, 8)
            }
            .clipShape(.rect(cornerRadius: 18))
            .dsCard()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
