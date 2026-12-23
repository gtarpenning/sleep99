import Foundation

/// A night on which the body did several unusual things at once: a fast heart,
/// low HRV, fast breathing, a warm wrist. Any one of them happens by chance; two
/// together mostly have a reason, which only the user can give.
struct OffNight: Equatable, Sendable {
    struct Signal: Equatable, Sendable {
        let metric: HomeMetric
        /// Distance from usual in the bad direction, in ordinary night-to-night steps.
        let distance: Double
    }

    /// Worst first.
    let signals: [Signal]

    /// Steps from usual at which a signal counts, and how far the worst must be.
    /// On a year of real nights this picks about one night in twelve.
    static let counts = 1.5
    static let worst = 2.5
    static let minimumNights = 14

    /// - Parameter past: From `NightBaseline.past`.
    init?(values: [String: Double], past: [NightSummary]) {
        let hrv: HomeMetric = HRVMeasure.key(for: values, past: past) == HRVMeasure.overnight ? .overnightHRV : .hrv
        // The smallest step per metric keeps a very regular month from making every night unusual.
        let checks: [(metric: HomeMetric, sign: Double, smallest: Double, isRelative: Bool)] = [
            (.medianHR, 1, 1.5, false), (hrv, -1, 0.05, true), (.breathing, 1, 0.3, false), (.wristTemperature, 1, 0.15, false),
        ]
        let found = checks.compactMap { check -> Signal? in
            func scale(_ value: Double) -> Double { check.isRelative ? log(max(value, 1)) : value }
            let before = past.compactMap { $0.metrics[check.metric.rawValue] }.map(scale)
            guard let value = values[check.metric.rawValue].map(scale), before.count >= Self.minimumNights,
                  let usual = TrendMath.median(before),
                  let spread = TrendMath.median(before.map { abs($0 - usual) }) else { return nil }
            // 1.48 turns the middle distance into a standard deviation.
            let distance = check.sign * (value - usual) / max(1.48 * spread, check.smallest)
            return distance > Self.counts ? Signal(metric: check.metric, distance: distance) : nil
        }.sorted { $0.distance > $1.distance }
        guard found.count >= 2, let first = found.first, first.distance > Self.worst else { return nil }
        signals = found
    }
}
