import Foundation

/// Asks what happened before a night that looks different, with the readings
/// that made it stand out.
struct NightCallout: Equatable, Sendable {
    static let causes = [DashboardViewModel.drinksTagName, "Ill", "Late meal", "Stress", "Travel"]
    private static let metrics: [HomeMetric] = [.medianHR, .overnightHRV, .hrv, .deep, .breathing, .wristTemperature]

    let looksLikeDrinks: Bool
    let readings: [MetricReading]

    var title: String { looksLikeDrinks ? "Looks like drinks" : "Something's off" }

    /// Nil on an ordinary night.
    init?(verdict: AlcoholHeuristic.Verdict, offNight: OffNight?, readings all: [MetricReading]) {
        guard verdict == .likely || offNight != nil else { return nil }
        let off = Set(offNight?.signals.map(\.metric) ?? [])
        readings = Self.metrics.compactMap { metric in
            all.first { $0.metric == metric && ($0.tone == .bad || off.contains(metric)) }
        }
        guard !readings.isEmpty else { return nil }
        looksLikeDrinks = verdict == .likely
    }
}
