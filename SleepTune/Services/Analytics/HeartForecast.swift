import Foundation

/// The sleeping heart rate a night is heading for.
struct HeartForecast: Equatable, Sendable {
    /// Beats a minute from which a difference is worth pointing out.
    static let far = 4.0

    let night: Date
    let usual: Double
    let expected: Double
    /// Four in five nights end up this close.
    let margin: Double
    /// Beats a minute each reason adds; together they lead from usual to expected.
    var reasons: [ForecastNight.Reason: Double]
    /// What it turned out to be.
    var actual: Double?

    var low: Double { expected - margin }
    var high: Double { expected + margin }
    var rise: Double { expected - usual }
    /// Beats a minute over the forecast.
    var surprise: Double? { actual.map { $0 - expected } }

    /// The same between the whole numbers on screen, so that 55 against 50 is never "+6".
    var shownSurprise: Int? { actual.map { Int($0.rounded()) - Int(expected.rounded()) } }

    var isHigh: Bool { rise >= Self.far }
    /// Something raised the heart rate that wasn't there, or wasn't known, before sleep.
    var isSurprisinglyHigh: Bool { (surprise ?? 0) >= max(Self.far, margin) }
    var isSurprisinglyLow: Bool { (surprise ?? 0) <= -max(Self.far, margin) }
}
