import Foundation

/// One night as the Sleep tab shows it: the scores, what is behind them, and
/// how both compare with the nights before.
struct HomeNight: Equatable, Sendable {
    /// Nights drawn next to the score, this one last.
    static let trailNights = 7

    let score: Double
    let sleep: ScoreBreakdown
    let recovery: ScoreBreakdown
    /// The day before. Its metrics have no points.
    let yesterday: [MetricReading]
    /// Middle score of the nights before this one, once there are enough of them.
    let usualScore: Double?
    let trail: [Double]
    /// Middle of the sleeping heart rates before this night, or this night's own.
    let usualHeartRate: Double?

    init(summary: SleepScoreSummary, indicators: [SleepIndicator], targets: [String: Double], past: [NightSummary],
         activity: DailyActivitySnapshot?, asleep: DateInterval?) {
        let values = Dictionary(indicators.map { ($0.name, $0.value) }, uniquingKeysWith: { first, _ in first })
        score = summary.score
        sleep = ScoreBreakdown(category: .sleepArchitecture, score: summary.sleepScore, values: values,
                               targets: targets, past: past, asleep: asleep)
        recovery = ScoreBreakdown(category: .recovery, score: summary.recoveryScore, values: values,
                                  targets: targets, past: past, asleep: asleep)
        yesterday = HomeMetric.activity.compactMap { metric in
            guard let value = activity.flatMap({ metric.value(in: $0) }) else { return nil }
            return MetricReading(metric: metric, value: value, text: metric.text(value),
                                 usual: UsualRange(past.compactMap { metric.value(in: $0) }, step: metric.step))
        }
        let scores = past.map(\.score).filter { $0 > 0 }
        usualScore = UsualRange(scores, step: 1)?.median
        trail = scores.suffix(Self.trailNights - 1) + (summary.score > 0 ? [summary.score] : [])
        let heartRates = past.compactMap(\.avgHR)
        usualHeartRate = heartRates.isEmpty ? values[HomeMetric.medianHR.rawValue] : MetricStats(values: heartRates).percentile(0.5)
    }

    var hasScore: Bool { score > 0 }

    func breakdown(_ category: SleepIndicatorCategory) -> ScoreBreakdown {
        category == .recovery ? recovery : sleep
    }

    func reading(_ metric: HomeMetric, in category: SleepIndicatorCategory) -> MetricReading? {
        category == .behavior ? yesterday.first { $0.metric == metric }
            : breakdown(category).readings.first { $0.metric == metric }
    }

    /// "5 under your usual"
    var scoreComparison: String {
        guard hasScore, let usualScore else { return "Your trends" }
        let difference = Int(score.rounded()) - Int(usualScore.rounded())
        if difference == 0 { return "Same as your usual" }
        return "\(abs(difference)) \(difference > 0 ? "over" : "under") your usual"
    }
}
