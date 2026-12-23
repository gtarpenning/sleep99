import SwiftUI

/// Tonight's expected sleeping heart rate for the bedtime one picks, and what moves it.
struct TonightPage: View {
    let tonight: TonightForecast
    let evening: EveningHeart?
    let isHot: Bool
    let record: ForecastRecord
    @Binding var chosenBedtime: Date?
    @State private var isDragging = false

    var body: some View {
        let step = tonight.step(at: chosenBedtime)
        DetailPage(title: "Tonight") {
            BigValue(value: "\(HeartForecast.whole(step.forecast.expected)) bpm", line: step.forecast.rangeText,
                     color: step.forecast.isHigh ? DS.orange : DS.textPrimary)
            VStack(spacing: 10) {
                HStack {
                    Text("Asleep by")
                        .font(.subheadline)
                        .foregroundStyle(DS.textPrimary)
                    Spacer()
                    Text(HomeMetric.clockText(step.bedtime))
                        .font(.system(.body, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(DS.lavender)
                }
                .accessibilityHidden(true)
                BedtimeCurve(tonight: tonight, step: step, chosen: $chosenBedtime)
                    .frame(height: 190)
            }
            .padding(16)
            .dsCard()
            .sensoryFeedback(.selection, trigger: step.bedtime)
            ForecastReasonsCard(title: "What moves it", forecast: step.forecast)
            if let evening {
                VStack(spacing: 10) {
                    HStack {
                        Text("This evening")
                            .foregroundStyle(DS.textSecondary)
                        Spacer()
                        Text("\(EveningHeart.text(evening.difference)) bpm")
                            .bold()
                            .foregroundStyle(isHot ? DS.orange : DS.textPrimary)
                    }
                    .font(.footnote)
                    EveningCurve(evening: evening, isHot: isHot)
                        .frame(height: 72)
                }
                .padding(16)
                .dsCard()
            }
            FactCard {
                if !record.forecasts.isEmpty { FactRow("Within \(ForecastRecord.close.formatted()) bpm", "\(record.closeText) nights") }
                MeasuredRow(text: ForecastRecord.explanation + " Later nights ran higher for you, but that is a pattern, not proof.")
            }
        }
        .onPreferenceChange(SidewaysDragKey.self) { isDragging = $0 }
        .scrollDisabled(isDragging)
    }
}
