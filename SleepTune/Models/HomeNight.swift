import Foundation

/// One night as the Sleep tab shows it: the scores, what is behind them, and
/// how both compare with the nights before.
struct HomeNight: Equatable, Sendable {
    /// Days drawn behind the score, this one last.
    static let trailDays = 30

    let score: Double
    let sleep: ScoreBreakdown
    let recovery: ScoreBreakdown
    /// The day before. Its metrics have no points.
    let yesterday: [MetricReading]
    /// Where the scores of the nights before this one fall, once there are enough of them.
    let usualScore: UsualRange?
    /// One score for each of the last `trailDays` days, oldest first. Nil for days without one.
    let trail: [Double?]

    /// - Parameter past: From `NightBaseline.past`.
    init(date: Date, summary: SleepScoreSummary, indicators: [SleepIndicator], targets: [String: Double], past: [NightSummary],
         activity: DailyActivitySnapshot?, asleep: DateInterval?, calendar: Calendar = .current) {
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
        let scored = past.filter { $0.score > 0 }
        usualScore = UsualRange(scored.map(\.score), step: 1)
        var trail = [Double?](repeating: nil, count: Self.trailDays)
        for night in scored {
            let age = calendar.dateComponents([.day], from: calendar.startOfDay(for: night.night), to: calendar.startOfDay(for: date)).day
            if let age, (1..<Self.trailDays).contains(age) { trail[Self.trailDays - 1 - age] = night.score }
        }
        if summary.score > 0 { trail[Self.trailDays - 1] = summary.score }
        self.trail = trail
    }

    var hasScore: Bool { score > 0 }

    func breakdown(_ category: SleepIndicatorCategory) -> ScoreBreakdown {
        category == .recovery ? recovery : sleep
    }

    func reading(_ metric: HomeMetric, in category: SleepIndicatorCategory) -> MetricReading? {
        category == .behavior ? yesterday.first { $0.metric == metric }
            : breakdown(category).readings.first { $0.metric == metric }
    }

    /// "5 under your usual", for VoiceOver. On screen the dial says it.
    var scoreComparison: String? {
        guard hasScore, let usualScore else { return nil }
        let difference = Int(score.rounded()) - Int(usualScore.median.rounded())
        if difference == 0 { return "Same as your usual" }
        return "\(abs(difference)) \(difference > 0 ? "over" : "under") your usual"
    }
}
