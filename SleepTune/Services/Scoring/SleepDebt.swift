import Foundation

/// A single night's inputs to the sleep debt estimate. `date` is the wake date.
struct SleepDebtNight: Equatable, Sendable {
    let date: Date
    /// Hours asleep.
    let hours: Double
    /// Deep + REM minutes, if known.
    var deepRemMinutes: Double? = nil
    /// Exercise minutes logged the day before this night.
    var exerciseMinutesPrevDay: Double? = nil
    /// Sleep score for the night, used only to pick the best-rested stretch
    /// when estimating baseline need.
    var score: Double? = nil

    init(date: Date, hours: Double, deepRemMinutes: Double? = nil,
         exerciseMinutesPrevDay: Double? = nil, score: Double? = nil) {
        self.date = date
        self.hours = hours
        self.deepRemMinutes = deepRemMinutes
        self.exerciseMinutesPrevDay = exerciseMinutesPrevDay
        self.score = score
    }

    init(_ n: NightSummary) {
        let deepRem = (n.deepMinutes ?? 0) + (n.remMinutes ?? 0)
        self.init(
            date: n.night,
            hours: n.durationHours ?? 0,
            deepRemMinutes: deepRem > 0 ? deepRem : nil,
            exerciseMinutesPrevDay: n.exerciseMinutes,
            score: n.score > 0 ? n.score : nil
        )
    }
}

/// One row of the 14-night ledger shown in the debt card.
struct SleepDebtLedgerEntry: Equatable, Sendable, Identifiable {
    let date: Date
    /// Need for that night (baseline + strain bonus).
    let need: Double
    /// Quality-adjusted hours actually banked.
    let effectiveHours: Double
    /// Raw hours asleep.
    let hours: Double
    /// Running debt once this night is counted.
    let debtAfter: Double
    var id: Date { date }
    /// Positive = shortfall.
    var delta: Double { need - effectiveHours }
}

struct SleepDebtSummary: Equatable, Sendable {
    /// Hours of debt carried after the selected night, floor 0.
    let totalDebt: Double
    let nightsCounted: Int
    let avgHours: Double
    /// Baseline nightly need before strain adjustments.
    let need: Double
    let trend: Trend
    /// Most recent night last.
    let ledger: [SleepDebtLedgerEntry]
    /// Consecutive nights, ending on the selected night, that met need.
    let recoveryStreak: Int

    enum Trend: Equatable, Sendable { case improving, steady, worsening }

    enum Severity: Equatable, Sendable { case low, mild, moderate, high }

    /// Rise-style framing: anything under the target is fine, nothing is "zero".
    var severity: Severity {
        let t = SleepDebt.targetDebt
        if totalDebt < t * 0.6 { return .low }
        if totalDebt < t       { return .mild }
        if totalDebt < t * 1.6 { return .moderate }
        return .high
    }

    init(totalDebt: Double, nightsCounted: Int, avgHours: Double, need: Double, trend: Trend,
         ledger: [SleepDebtLedgerEntry] = [], recoveryStreak: Int = 0) {
        self.totalDebt = totalDebt
        self.nightsCounted = nightsCounted
        self.avgHours = avgHours
        self.need = need
        self.trend = trend
        self.ledger = ledger
        self.recoveryStreak = recoveryStreak
    }
}

/// Sleep debt as a running balance over the last 14 nights.
///
///   need_t   = baseline + strain bonus (prior-day exercise)
///   banked_t = hours, trimmed up to 10 % when deep + REM is well under baseline
///   debt_t   = max(0, debt_{t-1} · keep_t + (need_t − banked_t))
///
/// `keep_t` is `carry` (0.8) after a short night, so unpaid debt fades by a
/// fifth each night and a steady 1 h nightly shortfall settles at `targetDebt`.
/// A night at or above need halves what is left on top of that, and any surplus
/// repays hour for hour, so two or three good nights clear a bad week — and
/// because the balance is carried forward, a later short night only adds its
/// own shortfall instead of bringing the old debt back.
enum SleepDebt {

    static let windowNights   = 14
    /// Share of unpaid debt carried into the next night.
    static let carry          = 0.8
    /// Extra share of outstanding debt cleared by a night that meets need.
    static let onTargetPayoff = 0.5
    /// Nights short by less than this still clear part of the debt, pro rata.
    static let slackHours     = 0.5
    /// A night counts toward the recovery streak when it is within this of need.
    static let onTargetSlack  = 0.25
    /// Steady state of a 1 h nightly shortfall: 1 / (1 − carry).
    static let targetDebt     = 5.0
    static let defaultNeed    = 7.5
    /// Nights under this are almost certainly tracking failures, not sleep.
    static let minValidHours  = 3.0
    /// Deep + REM this far under baseline is normal night-to-night variation.
    static let deepRemDeadband = 0.15
    /// Quality never removes more than 10 % of a night.
    static let minQualityFactor = 0.9
    /// Trend compares the balance now with the balance this many nights ago.
    static let trendLookback  = 3

    // MARK: - Need

    /// Baseline need: the median night in the best-rested 14-night stretch
    /// (highest mean score) of the supplied history, clamped 6.5–9 h.
    /// With fewer than 14 scored nights, falls back to p60 of whatever exists;
    /// with fewer than 5, to `defaultNeed`. Unlike a rolling mean, this does
    /// not chase a bad fortnight downwards.
    static func baselineNeed(from history: [SleepDebtNight]) -> Double {
        let valid = history.filter { $0.hours >= minValidHours }.sorted { $0.date < $1.date }
        guard valid.count >= 5 else { return defaultNeed }
        let scored = valid.filter { $0.score != nil }
        let window = windowNights
        if scored.count >= window {
            var best: (mean: Double, hours: [Double])? = nil
            for start in 0...(scored.count - window) {
                let slice = scored[start..<(start + window)]
                let mean = slice.compactMap(\.score).reduce(0, +) / Double(window)
                if mean > (best?.mean ?? -.infinity) {
                    best = (mean, slice.map(\.hours))
                }
            }
            if let best {
                return clampNeed(percentile(best.hours, 0.5))
            }
        }
        return clampNeed(percentile(valid.map(\.hours), 0.6))
    }

    static func clampNeed(_ v: Double) -> Double { Swift.min(9.0, Swift.max(6.5, v)) }

    /// Extra need from a hard day: 15 min per hour of exercise beyond 45 min, up to 30 min.
    static func strainBonus(exerciseMinutes: Double?) -> Double {
        guard let m = exerciseMinutes, m > 45 else { return 0 }
        return Swift.min(0.5, 0.25 * (m - 45) / 60)
    }

    /// Quality-adjusted hours. Deep + REM more than 15 % under the personal
    /// baseline trims the night at half rate, by at most 10 %. Efficiency is
    /// deliberately not used: time awake is already missing from `hours`.
    static func effectiveHours(_ n: SleepDebtNight, baselineDeepRem: Double?) -> Double {
        guard let dr = n.deepRemMinutes, let base = baselineDeepRem, base > 0 else { return n.hours }
        let shortfall = Swift.max(0, (base - dr) / base - deepRemDeadband)
        return n.hours * Swift.max(minQualityFactor, 1 - 0.5 * shortfall)
    }

    // MARK: - Compute

    /// The balance after one more night. `delta` is need − banked hours
    /// (positive = short, negative = surplus).
    static func step(debt: Double, delta: Double) -> Double {
        let nearness = 1 - Swift.min(1, Swift.max(0, delta / slackHours))
        let keep = carry * (1 - onTargetPayoff * nearness)
        return Swift.max(0, debt * keep + delta)
    }

    /// - Parameters:
    ///   - nights: Up to 14 nights ending at the selected night. Order doesn't
    ///     matter; age is taken from each date relative to the newest.
    ///   - need: Baseline need, from `baselineNeed(from:)`.
    ///   - baselineDeepRem: Personal average deep+REM minutes, if known.
    static func compute(
        nights: [SleepDebtNight],
        need: Double = defaultNeed,
        baselineDeepRem: Double? = nil
    ) -> SleepDebtSummary {
        let valid = nights.filter { $0.hours >= minValidHours }
        guard let reference = valid.map(\.date).max() else {
            return SleepDebtSummary(totalDebt: 0, nightsCounted: 0, avgHours: 0, need: need, trend: .steady)
        }
        let cal = Calendar.current
        let refDay = cal.startOfDay(for: reference)

        var byAge: [Int: SleepDebtNight] = [:]
        for n in valid {
            let age = cal.dateComponents([.day], from: cal.startOfDay(for: n.date), to: refDay).day ?? 0
            guard age >= 0, age < windowNights, byAge[age] == nil else { continue }
            byAge[age] = n
        }

        var debt = 0.0
        var debtByAge: [Int: Double] = [:]
        var ledger: [SleepDebtLedgerEntry] = []
        var streak = 0
        for age in stride(from: byAge.keys.max() ?? 0, through: 0, by: -1) {
            if let n = byAge[age] {
                let nightNeed = need + strainBonus(exerciseMinutes: n.exerciseMinutesPrevDay)
                let banked = effectiveHours(n, baselineDeepRem: baselineDeepRem)
                debt = Swift.min(step(debt: debt, delta: nightNeed - banked), need * 2)
                ledger.append(SleepDebtLedgerEntry(
                    date: cal.startOfDay(for: n.date), need: nightNeed, effectiveHours: banked,
                    hours: n.hours, debtAfter: debt
                ))
                streak = nightNeed - banked <= onTargetSlack ? streak + 1 : 0
            } else {
                // No data for this night: nothing added, nothing repaid.
                debt *= carry
                streak = 0
            }
            debtByAge[age] = debt
        }

        let trend: SleepDebtSummary.Trend
        switch debt - (debtByAge[trendLookback] ?? 0) {
        case ..<(-0.5): trend = .improving
        case ...0.5:    trend = .steady
        default:        trend = .worsening
        }

        return SleepDebtSummary(
            totalDebt: debt,
            nightsCounted: ledger.count,
            avgHours: ledger.map(\.hours).reduce(0, +) / Double(Swift.max(ledger.count, 1)),
            need: need,
            trend: trend,
            ledger: ledger,
            recoveryStreak: streak
        )
    }

    // MARK: - Formatting

    static func hoursText(_ h: Double) -> String {
        let rounded = (h * 2).rounded() / 2
        return rounded.truncatingRemainder(dividingBy: 1) == 0
            ? "\(Int(rounded))h"
            : "\(rounded.formatted(.number.precision(.fractionLength(1))))h"
    }

    static func summaryText(for summary: SleepDebtSummary) -> String {
        hoursText(summary.totalDebt)
    }

    private static func percentile(_ values: [Double], _ p: Double) -> Double {
        let s = values.sorted()
        guard s.count >= 2 else { return s.first ?? defaultNeed }
        let idx = p * Double(s.count - 1)
        let lo = Int(idx), hi = Swift.min(lo + 1, s.count - 1)
        let frac = idx - Double(lo)
        return s[lo] * (1 - frac) + s[hi] * frac
    }
}
