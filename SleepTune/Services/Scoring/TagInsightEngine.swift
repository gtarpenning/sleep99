import Foundation

/// Compares tagged nights with the rest, at the timing each effect plays out:
/// sleep and recovery *that night*, activity and fitness *the next day*.
///
/// A tag belongs to a night, like everything else on that night's dashboard:
/// "Drinks" means drinks on the evening leading into it.
enum TagInsightEngine {
    /// A tag needs this many tagged nights (and as many untagged) before we
    /// show an insight; below that the averages are mostly noise.
    static let minTaggedNights = 10
    /// Smallest score difference worth calling an effect.
    static let minScoreDelta = 4.0
    /// Untagged nights needed per day type to act as a next-day reference.
    static let minReferenceDays = 3

    @MainActor
    static func compute(tagStore: SleepTagStore, nights: [NightSummary]) -> [TagCorrelation] {
        tagStore.availableTags
            .compactMap { tag in insight(for: tag, nights: nights) { tagStore.isActive(tag, for: $0.night) } }
            .sorted { abs($0.scoreDelta) > abs($1.scoreDelta) }
    }

    static func insight(
        for tag: SleepTag, nights: [NightSummary], isTagged: (NightSummary) -> Bool
    ) -> TagCorrelation? {
        let scored = nights.filter { $0.score > 0 }
        let tagged = scored.filter(isTagged)
        let baseline = scored.filter { !isTagged($0) }
        guard tagged.count >= minTaggedNights, baseline.count >= minTaggedNights else { return nil }

        let result = TagCorrelation(
            tag: tag,
            taggedNights: tagged.count,
            avgScoreTagged: mean(tagged.map(\.score)),
            avgScoreBaseline: mean(baseline.map(\.score)),
            metricImpacts: sameNightImpacts(tagged: tagged, baseline: baseline),
            nextDayImpacts: nextDayImpacts(tagged: tagged, baseline: baseline, byKey: NightSummary.byKey(nights))
        )
        // A tag can leave the night alone and still show up the day after.
        guard abs(result.scoreDelta) >= minScoreDelta || result.nextDayImpacts?.isEmpty == false else { return nil }
        return result
    }

    /// Splits nights at the median step count of the day before, and compares
    /// how they slept *that night*. Shown as an "Active days" pseudo-tag.
    static func activityInsight(nights: [NightSummary]) -> TagCorrelation? {
        let withSteps = nights.filter { $0.score > 0 && $0.steps != nil }
        guard withSteps.count >= 10, let median = TrendMath.median(withSteps.compactMap(\.steps)) else { return nil }
        let high = withSteps.filter { ($0.steps ?? 0) >= median }
        let low = withSteps.filter { ($0.steps ?? 0) < median }
        guard high.count >= 5, low.count >= 5 else { return nil }

        let result = TagCorrelation(
            tag: SleepTag(id: activeDaysID, name: "Active days"),
            taggedNights: high.count,
            avgScoreTagged: mean(high.map(\.score)),
            avgScoreBaseline: mean(low.map(\.score)),
            metricImpacts: sameNightImpacts(tagged: high, baseline: low)
        )
        return abs(result.scoreDelta) >= minScoreDelta ? result : nil
    }

    private static let activeDaysID = UUID(uuid: (0xAA, 0xAA, 0xBB, 0xBB, 0, 0, 0, 0, 0, 0, 0xAA, 0xAA, 0, 0, 0, 1))

    // MARK: - That night

    /// Sleep and recovery metrics that differ by at least 6 %, biggest first.
    /// Only registered sleep metrics count: `metrics` also carries activity for
    /// the day the night *ends* on, often cached while that day had barely begun.
    static func sameNightImpacts(tagged: [NightSummary], baseline: [NightSummary]) -> [MetricImpact] {
        let names = Set((tagged + baseline).flatMap(\.metrics.keys))
        return names.compactMap { name -> MetricImpact? in
            guard let definition = MetricRegistry.definition(for: name) else { return nil }
            let with = tagged.compactMap { $0.metrics[name] }
            let without = baseline.compactMap { $0.metrics[name] }
            guard with.count >= 5, without.count >= 5 else { return nil }
            let impact = MetricImpact(metricName: name, unit: unit(for: name), taggedAvg: mean(with),
                                      baselineAvg: mean(without), lowerIsBetter: definition.lowerIsBetter)
            return relativeSize(impact) >= 0.06 ? impact : nil
        }
        .sorted { relativeSize($0) > relativeSize($1) }
    }

    // MARK: - The next day

    private static let nextDayMetrics: [(name: String, unit: String, value: @Sendable (NightSummary) -> Double?)] = [
        ("Steps", "steps", { $0.steps }),
        ("Exercise", "min", { $0.exerciseMinutes }),
        ("Active Calories", "kcal", { $0.activeCalories }),
        ("Flights Climbed", "flights", { $0.flights }),
        ("Peak HR", "bpm", { $0.peakHR }),
    ]

    /// Activity on the day after tagged nights versus the day after untagged
    /// ones. Weekend days are compared with weekend days and weekdays with
    /// weekdays, or a tag used mostly on Fridays would just measure Saturday.
    /// Daily activity swings a lot, so only differences of two standard errors
    /// or more are kept.
    static func nextDayImpacts(
        tagged: [NightSummary], baseline: [NightSummary], byKey: [String: NightSummary]
    ) -> [MetricImpact] {
        nextDayMetrics.compactMap { metric -> MetricImpact? in
            func following(_ nights: [NightSummary], _ type: DayType) -> [Double] {
                nights.filter { $0.dayType == type }.compactMap { byKey[$0.followingKey()].flatMap(metric.value) }
            }
            var with: [Double] = []
            var differences: [Double] = []
            var references: [(taggedCount: Int, variance: Double, count: Int)] = []
            for type in DayType.allCases {
                let values = following(tagged, type), reference = following(baseline, type)
                guard !values.isEmpty, reference.count >= minReferenceDays else { continue }
                let typical = mean(reference)
                with += values
                differences += values.map { $0 - typical }
                references.append((values.count, variance(reference), reference.count))
            }
            guard with.count >= minTaggedNights / 2 else { return nil }

            let n = Double(with.count)
            let delta = mean(differences)
            let referenceError = references.reduce(0.0) { sum, r in
                let weight = Double(r.taggedCount) / n
                return sum + weight * weight * r.variance / Double(r.count)
            }
            let standardError = (variance(differences) / n + referenceError).squareRoot()
            guard delta != 0, abs(delta) >= 2 * standardError else { return nil }
            return MetricImpact(metricName: metric.name, unit: metric.unit, taggedAvg: mean(with),
                                baselineAvg: mean(with) - delta, lowerIsBetter: false)
        }
        .sorted { relativeSize($0) > relativeSize($1) }
    }

    // MARK: - Helpers

    private static func mean(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    private static func variance(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let m = mean(values)
        return values.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(values.count - 1)
    }

    private static func relativeSize(_ impact: MetricImpact) -> Double {
        abs(impact.delta) / max(abs(impact.baselineAvg), 0.01)
    }

    /// Display unit for a sleep metric. Night records store only values.
    static func unit(for name: String) -> String {
        switch name {
        case "Sleep Duration":                              return "hr"
        case "Sleep Efficiency", "Blood Oxygen":            return "%"
        case "REM Sleep", "Deep Sleep", "Core Sleep",
             "Sleep Latency":                               return "min"
        case "Overnight Heart Rate", "Lowest Overnight HR": return "bpm"
        case "HRV", "Peak HRV":                             return "ms"
        case "Respiratory Rate":                            return "br/min"
        case "Wrist Temperature":                           return "°C"
        case "REM Cycle Count":                             return "cycles"
        case "Bedtime Consistency":                         return "bedtime"
        case "Time to Lowest HR":                           return "fraction"
        case "Long Awakenings":                             return "x"
        case "Sleep Stress":                                return "score"
        default:                                           return ""
        }
    }
}
