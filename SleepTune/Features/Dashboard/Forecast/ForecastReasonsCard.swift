import SwiftUI

/// What each reason adds to the usual heart rate or takes off it.
struct ForecastReasonsCard: View {
    let title: String
    let forecast: HeartForecast

    var body: some View {
        let isWeekend = DayType.classify(wakeDate: forecast.night) == .weekend
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(DS.textSecondary)
            ForEach(ForecastNight.Reason.allCases, id: \.self) { reason in
                ForecastReasonRow(name: reason.name(isAhead: forecast.actual == nil, isWeekend: isWeekend), beats: forecast.reasons[reason] ?? 0)
            }
        }
        .padding(16)
        .dsCard()
    }
}
