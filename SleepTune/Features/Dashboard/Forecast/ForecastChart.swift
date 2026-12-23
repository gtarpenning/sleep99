import Charts
import SwiftUI

/// Each night's heart rate as a dot over the range that was forecast.
struct ForecastChart: View {
    /// Oldest first.
    let forecasts: ArraySlice<HeartForecast>

    private var dates: [Date] { [forecasts.first?.night, forecasts.last?.night].compactMap(\.self) }

    private var domain: ClosedRange<Double> {
        let values = forecasts.flatMap { [$0.low, $0.high, $0.actual ?? $0.expected] }
        return (values.min() ?? 0) - 1...(values.max() ?? 1) + 1
    }

    var body: some View {
        VStack(spacing: 10) {
            Chart(forecasts, id: \.night) { night in
                AreaMark(x: .value("Night", night.night), yStart: .value("Low", night.low), yEnd: .value("High", night.high))
                    .foregroundStyle(DS.lavender.opacity(0.22))
                if let actual = night.actual {
                    PointMark(x: .value("Night", night.night), y: .value("Heart rate", actual))
                        .foregroundStyle(night.surpriseTone.color)
                        .symbolSize(night.surpriseTone == .usual ? 28 : 64)
                }
            }
            .chartYScale(domain: domain)
            .chartXScale(range: .plotDimension(startPadding: 6, endPadding: 6))
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { _ in
                    AxisValueLabel().foregroundStyle(DS.textSecondary)
                }
            }
            .frame(height: 140)
            .accessibilityLabel("Sleeping heart rate of the last \(forecasts.count) nights against the forecast")
            HStack {
                Text(dates.first ?? .now, format: .dateTime.month(.abbreviated).day())
                Spacer()
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(DS.lavender.opacity(0.35))
                        .frame(width: 14, height: 9)
                    Text("forecast")
                }
                Spacer()
                Text(dates.last ?? .now, format: .dateTime.month(.abbreviated).day())
            }
            .font(.caption)
            .foregroundStyle(DS.textSecondary)
        }
    }
}
