import SwiftUI

/// One night against its forecast, and how good the forecasts have been.
struct ForecastPage<Question: View>: View {
    let forecast: HeartForecast
    let record: ForecastRecord
    /// Asks what happened, where that can be answered.
    @ViewBuilder let question: Question

    var body: some View {
        DetailPage(title: "Forecast") {
            if let text = forecast.surpriseText, let outcome = forecast.outcomeText {
                BigValue(value: text, line: outcome, color: forecast.surpriseTone.color)
            }
            if forecast.isSurprisinglyHigh { question }
            ForecastChart(forecasts: record.forecasts.suffix(30))
                .padding(16)
                .dsCard()
            ForecastReasonsCard(title: "What the forecast saw", forecast: forecast)
            FactCard {
                FactRow("Within \(ForecastRecord.close.formatted()) bpm", "\(record.closeText) nights")
                FactRow("Average miss", "\(record.averageMiss.formatted(.number.precision(.fractionLength(1)))) bpm")
                FactRow("Guessing your usual", "\(record.usualMiss.formatted(.number.precision(.fractionLength(1)))) bpm")
                MeasuredRow(text: ForecastRecord.explanation)
            }
        }
    }
}

extension ForecastPage where Question == EmptyView {
    init(forecast: HeartForecast, record: ForecastRecord) {
        self.init(forecast: forecast, record: record) { EmptyView() }
    }
}
