import Foundation

/// Learns from a person's own nights what their sleeping heart rate will be.
struct HeartForecaster: Sendable {
    static let minimumNights = 60
    /// More than a year adds nothing.
    static let nights = 365
    private static let covered = 0.8
    /// Looking back, it learns again this often.
    private static let refitDays = 30.0

    private let curve: SmoothCurve
    private let margin: Double

    /// - Parameter examples: Nights before the one to forecast, oldest first.
    init?(_ examples: some Collection<ForecastNight>) {
        let known = examples.compactMap { night in night.rise.map { (night.inputs, $0) } }.suffix(Self.nights)
        guard known.count >= Self.minimumNights,
              let curve = SmoothCurve(inputs: known.map(\.0), outcomes: known.map(\.1)) else { return nil }
        self.curve = curve
        margin = MetricStats(values: curve.misses.map(abs)).percentile(Self.covered)
    }

    func forecast(_ night: ForecastNight) -> HeartForecast {
        HeartForecast(night: night.night, usual: night.usual, expected: night.usual + curve.value(night.inputs), margin: margin,
                      reasons: reasons(night), actual: night.heartRate)
    }

    /// Splits the forecast fairly: what a reason adds, averaged over every order in which they could be
    /// taken into account (its Shapley value).
    private func reasons(_ night: ForecastNight) -> [ForecastNight.Reason: Double] {
        let all = ForecastNight.Reason.allCases, averages = curve.averages
        let values = (0..<(1 << all.count)).map { known in
            curve.value(night.inputs.indices.map { index in
                let reason = all.firstIndex(of: ForecastNight.reasons[index]) ?? 0
                return known & (1 << reason) != 0 ? night.inputs[index] : averages[index]
            })
        }
        func factorial(_ number: Int) -> Double { (1...max(number, 1)).reduce(1) { $0 * Double($1) } }
        var found: [ForecastNight.Reason: Double] = [:]
        for (index, reason) in all.enumerated() {
            for known in values.indices where known & (1 << index) == 0 {
                let size = known.nonzeroBitCount
                found[reason, default: 0] += factorial(size) * factorial(all.count - size - 1) / factorial(all.count)
                    * (values[known | 1 << index] - values[known])
            }
        }
        // An average night isn't exactly a usual one.
        found[.other, default: 0] += values[0]
        return found
    }

    /// What would have been forecast for each night, knowing only the nights before it.
    static func lookBack(_ examples: [ForecastNight], since start: Date = .distantPast) -> [HeartForecast] {
        var forecaster: HeartForecaster?, learned = Date.distantPast
        return examples.indices.compactMap { index in
            let night = examples[index]
            guard night.night >= start else { return nil }
            if forecaster == nil || night.night.timeIntervalSince(learned) >= refitDays * 86_400 {
                forecaster = HeartForecaster(examples[..<index])
                learned = night.night
            }
            return forecaster?.forecast(night)
        }
    }
}
