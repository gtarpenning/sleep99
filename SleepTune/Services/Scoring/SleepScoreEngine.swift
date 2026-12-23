import Foundation

struct SleepScoreEngine: Sendable {
    func score(
        indicators: [SleepIndicator],
        weights: SleepScoreWeights,
        monthlyAverages: [String: Double] = [:],
        past: [NightSummary] = []
    ) -> SleepScoreSummary {
        let values = Dictionary(indicators.map { ($0.name, $0.value) }, uniquingKeysWith: { first, _ in first })
        let scores = scores(values: HRVMeasure.scored(values, past: past), weights: weights, targets: monthlyAverages)
        return SleepScoreSummary(
            date: Date(),
            score:         scores.overall,
            trend:         0,
            sleepScore:    scores.sleep,
            recoveryScore: scores.recovery,
            confidence:    confidence(for: indicators),
            primarySource: determinePrimarySource(from: indicators)
        )
    }

    /// The scores for a night's metrics, by name. `targets` holds the value of
    /// each metric that earns full points.
    func scores(
        values: [String: Double],
        weights: SleepScoreWeights = .default,
        targets: [String: Double]
    ) -> (overall: Double, sleep: Double, recovery: Double) {
        let sleepScore    = categoryScore(for: .sleepArchitecture, values: values, avgs: targets)
        let recoveryScore = categoryScore(for: .recovery,          values: values, avgs: targets)

        let overall = (sleepScore * weights.architectureWeight +
                       recoveryScore * weights.recoveryWeight) * 100
        // Hard cap: < 8 hours of sleep → overall score is capped proportionally.
        // At 8h the cap is 99 (no effect). Each 30 min short drops the ceiling by ~6 pts.
        // e.g. 7.5h → cap 92, 7h → cap 86, 6h → cap 74.
        let sleepHours = values["Sleep Duration"] ?? 8
        let sleepCap = sleepHours >= 8 ? 99.0 : (sleepHours / 8.0) * 99.0

        let capped = min(overall, sleepCap)

        return (
            overall:  min(max(capped.rounded(.up), 0), 99),
            sleep:    min(max(sleepScore * 100, 0), 99),
            recovery: min(max(recoveryScore * 100, 0), 99)
        )
    }

    // MARK: - Category scoring (driven entirely by MetricRegistry)

    private func categoryScore(
        for category: SleepIndicatorCategory,
        values: [String: Double],
        avgs: [String: Double]
    ) -> Double {
        // By name, whatever category the value was filed under: "Overnight Heart
        // Rate" counts in both.
        weightedAverage(MetricRegistry.scoredMetrics(in: category).map { def in
            (values[def.name].flatMap { scoreMetric(name: def.name, value: $0, monthlyAvg: avgs[def.name]) }, def.weight)
        })
    }

    // MARK: - Helpers

    private func weightedAverage(_ pairs: [(Double?, Double)]) -> Double {
        var totalWeight = 0.0
        var weightedSum = 0.0
        for (value, weight) in pairs {
            guard let value else { continue }
            weightedSum += value * weight
            totalWeight += weight
        }
        guard totalWeight > 0 else { return 0 }
        return weightedSum / totalWeight
    }

    private func confidence(for indicators: [SleepIndicator]) -> Double {
        let hasWatchData  = indicators.contains { $0.source == .appleWatch }
        let hasOura       = indicators.contains { $0.source == .oura }
        let categoryCount = Set(indicators.map(\.category)).count
        let base = (hasWatchData || hasOura) ? 0.8 : 0.6
        return min(base + Double(categoryCount) * 0.05, 1.0)
    }

    private func determinePrimarySource(from indicators: [SleepIndicator]) -> SleepIndicatorSource {
        let counts = Dictionary(grouping: indicators, by: \.source).mapValues(\.count)
        return counts.max(by: { $0.value < $1.value })?.key ?? .appleHealth
    }
}
