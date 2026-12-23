import Foundation

/// The sleeping heart rate a night is heading for.
struct HeartForecast: Equatable, Sendable {
    let night: Date
    let usual: Double
    let expected: Double
    /// Four in five nights end up this close.
    let margin: Double
    /// Beats a minute each reason adds; together they lead from usual to expected.
    let reasons: [ForecastNight.Reason: Double]
    /// What it turned out to be.
    var actual: Double?

    var rise: Double { expected - usual }
    /// Beats a minute over the forecast.
    var surprise: Double? { actual.map { $0 - expected } }
}
