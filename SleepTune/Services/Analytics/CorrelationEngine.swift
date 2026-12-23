import Foundation

/// One curated relationship between two metrics, evaluated over recent nights.
struct CorrelationFinding: Identifiable, Sendable, Hashable {
    enum Strength: String, Sendable { case weak, moderate, strong }

    /// Which way in time the effect runs. Fixed per pair, never searched for.
    enum Timing: String, Sendable {
        /// A day's activity, or the night itself → that night's sleep.
        case sameNight
        /// A night's sleep → activity on the day that follows it.
        case nextDay
    }

    let x: TrendMetric
    let y: TrendMetric
    let timing: Timing
    let r: Double
    let n: Int
    let pairs: [(Double, Double)]

    var id: String { "\(x.rawValue)-\(y.rawValue)-\(timing.rawValue)" }
    var strength: Strength {
        let a = abs(r)
        return a >= 0.5 ? .strong : a >= 0.35 ? .moderate : .weak
    }

    /// "Higher Steps → higher HRV that night", "Higher HRV → higher Steps next day"
    var headline: String {
        let dir = r > 0 ? "higher" : "lower"
        if x == .wakeLead { return "Waking further ahead of your alarm → \(dir) \(y.title)" }
        let when = timing == .nextDay ? " next day" : x.isDailyActivity ? " that night" : ""
        return "Higher \(x.title) → \(dir) \(y.title)\(when)"
    }
    /// Whether more of the driver goes with a better outcome.
    var isFavorable: Bool { (r > 0) != y.lowerIsBetter }
    var detail: String {
        "r = \(r.formatted(.number.precision(.fractionLength(2)))) over \(n) nights"
    }

    static func == (a: Self, b: Self) -> Bool { a.id == b.id && a.r == b.r && a.n == b.n }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/// Curated pairwise correlations. Spearman on nights where both values exist.
/// Only a fixed list of pairs is tested, each at the one timing that makes
/// sense for it, to keep multiple-comparison noise down.
enum CorrelationEngine {
    static let minNights = 20
    static let minAbsR = 0.25

    /// (driver, outcome) → how that night's sleep turned out. Activity drivers
    /// are from the day leading into the night; sleep drivers the night itself.
    static let sameNightPairs: [(TrendMetric, TrendMetric)] = [
        // Day → that night
        (.steps, .score), (.steps, .hrv), (.steps, .deep), (.steps, .sleepingHR),
        (.flights, .score), (.flights, .hrv), (.flights, .deep), (.flights, .sleepingHR),
        (.exercise, .score), (.exercise, .deep), (.exercise, .hrv), (.exercise, .sleepingHR),
        (.peakHR, .score), (.peakHR, .sleepingHR), (.peakHR, .hrv), (.peakHR, .deep),
        (.vo2Max, .sleepingHR), (.vo2Max, .hrv),
        (.exercise, .sleepStress), (.peakHR, .sleepStress),
        // Within the night
        (.duration, .score), (.hrv, .score), (.sleepingHR, .score), (.respiratoryRate, .sleepingHR),
        (.hrv, .sleepingHR), (.deep, .hrv),
        (.wakeLead, .score),
    ]

    /// (sleep driver, activity outcome on the following day).
    static let nextDayPairs: [(TrendMetric, TrendMetric)] = [
        (.score, .steps), (.score, .exercise), (.score, .peakHR),
        (.hrv, .steps), (.hrv, .exercise), (.hrv, .peakHR),
        (.duration, .steps), (.duration, .exercise),
        (.sleepingHR, .peakHR),
    ]

    static func compute(nights: [NightSummary]) -> [CorrelationFinding] {
        let sorted = nights.sorted { $0.night < $1.night }
        // The better HRV once there is enough of it, never both.
        let isOvernight = HRVMeasure.key(across: nights, minimum: 2 * minNights) == HRVMeasure.overnight
        func used(_ metric: TrendMetric) -> TrendMetric { metric == .hrv && isOvernight ? .overnightHRV : metric }
        let found = sameNightPairs.compactMap { finding(x: used($0.0), y: used($0.1), timing: .sameNight, nights: sorted) }
            + nextDayPairs.compactMap { finding(x: used($0.0), y: used($0.1), timing: .nextDay, nights: sorted) }
        return found.filter { abs($0.r) >= minAbsR }.sorted { abs($0.r) > abs($1.r) }
    }

    static func finding(
        x: TrendMetric, y: TrendMetric, timing: CorrelationFinding.Timing, nights: [NightSummary]
    ) -> CorrelationFinding? {
        let byKey = NightSummary.byKey(nights)
        var pairs: [(Double, Double)] = []
        for night in nights {
            // A record holds the activity of the day *before* its night, so the
            // day after a night lives on the following record.
            guard let outcome = timing == .sameNight ? night : byKey[night.followingKey()],
                  let xv = x.value(from: night), let yv = y.value(from: outcome) else { continue }
            pairs.append((xv, yv))
        }
        guard pairs.count >= minNights,
              let r = TrendMath.spearman(pairs.map(\.0), pairs.map(\.1), minPairs: minNights) else { return nil }
        return CorrelationFinding(x: x, y: y, timing: timing, r: r, n: pairs.count, pairs: pairs)
    }

    /// Long-horizon fitness sentence: VO₂ max vs sleeping HR slopes over up to 90 nights.
    static func fitnessSentence(nights: [NightSummary]) -> String? {
        let recent = nights.sorted { $0.night < $1.night }.suffix(90)
        let vo2 = recent.compactMap { n in n.vo2Max.map { TrendPoint(date: n.night, value: $0) } }
        let hr = recent.compactMap { n in n.avgHR.map { TrendPoint(date: n.night, value: $0) } }
        guard vo2.count >= 20, hr.count >= 20,
              let v = TrendMath.linearTrend(vo2), let h = TrendMath.linearTrend(hr),
              abs(v.change) >= 0.8, abs(h.change) >= 1.5 else { return nil }
        let vDir = v.change > 0 ? "up" : "down", hDir = h.change > 0 ? "up" : "down"
        return "VO₂ max \(vDir) \(v.change.magnitude.formatted(.number.precision(.fractionLength(1)))) and sleeping HR \(hDir) \(Int(h.change.magnitude.rounded())) bpm over the last \(hr.count) nights."
    }
}
