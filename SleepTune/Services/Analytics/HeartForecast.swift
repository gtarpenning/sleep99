import Foundation

/// The sleeping heart rate a night is heading for.
struct HeartForecast: Equatable, Sendable {
    /// Beats a minute from which a difference is worth pointing out: the forecast is this far off on a few nights in a hundred.
    static let far = 4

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

    /// The same two as differences between the whole numbers on screen, so that 55 against 50 is never "+6".
    var shownRise: Int { Int(expected.rounded()) - Int(usual.rounded()) }
    var shownSurprise: Int? { actual.map { Int($0.rounded()) - Int(expected.rounded()) } }

    var isHigh: Bool { shownRise >= Self.far }
    /// Something raised the heart rate that wasn't there, or wasn't known, before sleep.
    var isSurprisinglyHigh: Bool { (shownSurprise ?? 0) >= Self.far }
    var isSurprisinglyLow: Bool { (shownSurprise ?? 0) <= -Self.far }
}
