import Foundation

/// A personal experiment: some nights with the change, some as usual.
struct SleepExperiment: Codable, Sendable, Identifiable, Equatable {
    let id: UUID
    let title: String
    let metric: InsightMetric
    /// Start of the first night's wake day.
    let start: Date
    /// One entry per night: true = make the change, false = as usual.
    let plan: [Bool]

    /// Two mirrored weeks: whatever Monday does in week one, it does the
    /// opposite in week two, so weekends can't tip the result.
    static func mirroredPlan(using generator: inout some RandomNumberGenerator) -> [Bool] {
        let changed = Set(Array(0..<7).shuffled(using: &generator).prefix(Bool.random(using: &generator) ? 4 : 3))
        let week = (0..<7).map(changed.contains)
        return week + week.map { !$0 }
    }
}

struct ExperimentResult: Sendable, Equatable {
    /// `madeADifference` says nothing about direction; read `delta` for that.
    enum Verdict: String, Sendable { case madeADifference, noClearDifference, notEnoughNights }

    let verdict: Verdict
    /// Change nights minus usual nights.
    let delta: Double
    /// Share of the person's own past fortnights that differ this much with no
    /// experiment running.
    let chanceOfLuck: Double
    /// Measured nights the plan was followed, out of those measured.
    let nightsFollowed: Int
    let nightsMeasured: Int
}

/// Scores an experiment against the person's own past: the same plan is laid
/// over every earlier fortnight, and the result has to beat what those show.
///
/// Nights count by what was *planned*. Counting by what was done would let the
/// hard evenings pick their own side, which is the bias the plan is there to stop.
enum ExperimentEvaluator {
    static let minimumPerSide = 4
    /// Past stretches overlap, so ask for about six separate fortnights' worth.
    static let minimumPastRuns = 70
    static let luckLimit = 0.10

    /// - Parameters:
    ///   - values: metric per night of the experiment, nil when not worn.
    ///   - plan: true on nights meant to have the change.
    ///   - did: what actually happened, nil when unknown; only reported back.
    ///   - history: metric per night before the experiment, oldest first.
    static func evaluate(values: [Double?], plan: [Bool], did: [Bool?], history: [Double?]) -> ExperimentResult? {
        guard let delta = difference(values, plan) else { return nil }
        let measured = values.indices.filter { values[$0] != nil }
        let followed = measured.count { did[$0] == plan[$0] }
        let past = history.count >= values.count
            ? (0...(history.count - values.count)).compactMap { difference(history[$0..<($0 + values.count)], plan) }
            : []
        guard past.count >= minimumPastRuns else {
            return ExperimentResult(verdict: .notEnoughNights, delta: delta, chanceOfLuck: 1,
                                    nightsFollowed: followed, nightsMeasured: measured.count)
        }
        let luck = Double(past.count { abs($0) >= abs(delta) } + 1) / Double(past.count + 1)
        return ExperimentResult(verdict: luck <= luckLimit ? .madeADifference : .noClearDifference, delta: delta,
                                chanceOfLuck: luck, nightsFollowed: followed, nightsMeasured: measured.count)
    }

    private static func difference(_ values: some Collection<Double?>, _ plan: [Bool]) -> Double? {
        var sums = (with: 0.0, without: 0.0), counts = (with: 0, without: 0)
        for (value, answer) in zip(values, plan) {
            guard let value else { continue }
            if answer { sums.with += value; counts.with += 1 } else { sums.without += value; counts.without += 1 }
        }
        guard counts.with >= minimumPerSide, counts.without >= minimumPerSide else { return nil }
        return sums.with / Double(counts.with) - sums.without / Double(counts.without)
    }
}
