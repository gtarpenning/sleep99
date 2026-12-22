import Foundation

/// A Sleep or Recovery score taken apart: every reading behind it, and what
/// each one cost.
struct ScoreBreakdown: Equatable, Sendable {
    /// What took the points, for one sentence.
    enum Cause: Equatable, Sendable {
        case almostNothingLost
        case spreadOut(total: Int)
        case mostly(MetricReading, total: Int)
    }

    static let cardRows = 4

    let category: SleepIndicatorCategory
    let score: Int
    let readings: [MetricReading]

    /// - Parameters:
    ///   - score: The category's score, as shown.
    ///   - values: Tonight's metrics by name.
    ///   - targets: What earns full points, from `NightBaseline.targets`.
    ///   - past: The nights before this one, for the usual ranges.
    init(category: SleepIndicatorCategory, score: Double, values: [String: Double], targets: [String: Double],
         past: [NightSummary], asleep: DateInterval?) {
        let score = Int(score.rounded())
        let points = Self.points(category: category, score: score, values: values, targets: targets)
        self.category = category
        self.score = score
        readings = HomeMetric.all(in: category).compactMap { metric in
            guard let value = values[metric.rawValue] else { return nil }
            let points = points[metric.rawValue]
            return MetricReading(
                metric: metric, value: value, text: metric.text(value, asleep: asleep),
                usual: UsualRange(past.compactMap { metric.value(in: $0) }, step: metric.step),
                pointsLost: points?.lost ?? 0, pointsPossible: points?.possible ?? 0
            )
        }
    }

    var cardReadings: [MetricReading] {
        let ordered = HomeMetric.cardOrder(in: category).compactMap { metric in readings.first { $0.metric == metric } }
        let useful = ordered.filter { !$0.isAlwaysZero && !($0.metric == .medianHR && category == .recovery) }
        return Array(useful.prefix(Self.cardRows))
    }

    var hiddenCount: Int { readings.count - cardReadings.count }

    /// Readings left off the card that are worse than usual, so that nothing bad
    /// hides behind "5 more". Median HR is on the Sleep card already.
    var hiddenBadCount: Int {
        let shown = Set(cardReadings.map(\.metric))
        return readings.count {
            $0.tone == .bad && !shown.contains($0.metric) && !($0.metric == .medianHR && category == .recovery)
        }
    }

    /// Costliest first; metrics that lost nothing are left out.
    var losses: [MetricReading] {
        readings.filter { $0.pointsLost > 0 }.sorted { $0.pointsLost > $1.pointsLost }
    }

    var cause: Cause {
        let total = 100 - score
        guard total > 2, let top = losses.first else { return .almostNothingLost }
        return Double(top.pointsLost) >= Double(total) * 0.35 ? .mostly(top, total: total) : .spreadOut(total: total)
    }

    // MARK: - Points

    /// Shares out the points missing from `score`, in whole numbers that add up
    /// to exactly what is missing.
    private static func points(
        category: SleepIndicatorCategory, score: Int, values: [String: Double], targets: [String: Double]
    ) -> [String: (lost: Int, possible: Int)] {
        let scored = MetricRegistry.scoredMetrics(in: category).compactMap { definition -> (String, Double, Double)? in
            guard let value = values[definition.name],
                  let earned = scoreMetric(name: definition.name, value: value, monthlyAvg: targets[definition.name])
            else { return nil }
            return (definition.name, definition.weight, earned)
        }
        let weight = scored.map(\.1).reduce(0, +)
        guard weight > 0 else { return [:] }
        let exact = scored.map { (name: $0.0, lost: (1 - $0.2) * $0.1 / weight * 100, possible: $0.1 / weight * 100) }
        var lost = exact.map { Int($0.lost) }
        let missing = 100 - score - lost.reduce(0, +)
        let byRemainder = exact.indices.filter { exact[$0].lost > 0.05 }
            .sorted { exact[$0].lost - Double(lost[$0]) > exact[$1].lost - Double(lost[$1]) }
        for index in byRemainder.prefix(max(0, missing)) { lost[index] += 1 }
        return Dictionary(uniqueKeysWithValues: exact.indices.map {
            (exact[$0].name, (lost[$0], max(lost[$0], Int(exact[$0].possible.rounded()))))
        })
    }
}
