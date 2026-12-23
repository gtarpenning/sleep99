import Foundation

/// Everything the Insights tab shows, worked out in one go from stored nights.
struct InsightReport: Sendable {
    /// One behaviour with what it changes, most believable first.
    struct Entry: Identifiable, Sendable {
        let behaviour: InsightBehaviour
        let insights: [Insight<InsightBehaviour>]
        let nightsWith: Int
        /// Nights still to go before anything can be said.
        let nightsMissing: Int

        var id: InsightBehaviour { behaviour }
        var headline: Insight<InsightBehaviour>? { insights.first }
        var confidence: InsightConfidence { headline?.confidence ?? .learning }
    }

    /// Another behaviour that keeps turning up on the same nights and shows the
    /// same change, so the two can't be told apart.
    struct Overlap: Sendable, Equatable {
        let other: InsightBehaviour
        let shared: Int
        let total: Int
    }

    static let historyNights = 365
    /// An insight has to stay clear this many nights in a row before it's
    /// called clear; see `InsightEngine.falseDiscoveryRate`.
    static let holdNights = 14
    private static let overlapShare = 0.4

    let nights: [InsightNight]
    let entries: [Entry]
    /// Weekends against weekdays. Kept out of `entries`: it isn't something one does.
    let weekend: Entry?
    private let did: [InsightBehaviour: [Bool?]]

    static let empty = InsightReport(nights: [], tags: [], rules: AutoTagRules())

    /// `tags` pairs each user tag with the `DayKey`s it was set on. Only nights of
    /// `kind` are compared, but what counts as a big day is still judged by all of them.
    init(nights allNights: [InsightNight], tags: [(tag: SleepTag, days: Set<String>)], rules: AutoTagRules, kind: NightKind = .all) {
        var nights = Array(allNights.suffix(Self.historyNights))
        let keys = nights.map { DayKey.string(for: $0.date) }
        var behaviours: [(InsightBehaviour, [Bool?])] = rules.active.map { tag in
            // Limits look back past the nights that are compared.
            (.auto(tag), Array(rules.detect(tag, in: allNights).suffix(nights.count)))
        }
        for (tag, days) in tags {
            // Before a tag was first used, its absence says nothing.
            guard let first = keys.firstIndex(where: days.contains) else { continue }
            behaviours.append((.tag(tag), keys.indices.map { $0 < first ? nil : days.contains(keys[$0]) }))
        }

        let kept = nights.indices.filter { kind.includes(nights[$0]) }
        nights = kept.map { nights[$0] }
        behaviours = behaviours.map { behaviour, did in (behaviour, kept.map { did[$0] }) }

        let found = Self.heldInsights(for: behaviours, nights: nights)
        entries = behaviours
            .compactMap { Self.entry($0, did: $1, found: found) }
            .sorted { Self.rank($0) < Self.rank($1) }

        let isWeekend = nights.map { Optional($0.isWeekend) }
        if Set(isWeekend).count == 2 {
            // Asked on its own, so the answers above don't depend on it. The night's
            // own weekend flag would explain everything there is to find.
            let unmarked = nights.map { night in
                var night = night
                night.isWeekend = false
                return night
            }
            weekend = Self.entry(.weekend, did: isWeekend, found: Self.heldInsights(for: [(.weekend, isWeekend)], nights: unmarked))
            behaviours.append((.weekend, isWeekend))
        } else {
            weekend = nil
        }
        self.nights = nights
        did = Dictionary(uniqueKeysWithValues: behaviours)
    }

    private static func entry(_ behaviour: InsightBehaviour, did: [Bool?], found: [Insight<InsightBehaviour>]) -> Entry? {
        let with = did.count { $0 == true }, without = did.count { $0 == false }
        guard with > 0 else { return nil }
        let mine = found.filter { $0.behaviour == behaviour }
        return Entry(
            behaviour: behaviour,
            insights: mine.enumerated()
                .sorted { rank($0.element, $0.offset) < rank($1.element, $1.offset) }
                .map(\.element),
            nightsWith: with,
            nightsMissing: max(0, InsightEngine.minimumNights - min(with, without))
        )
    }

    /// The best thing to put in front of someone: clear, and news to them.
    var top: Entry? {
        entries.first { entry in
            guard let headline = entry.headline else { return false }
            return headline.confidence == .clear && !entry.behaviour.isObvious(headline.metric)
        }
    }

    func entries(_ confidence: InsightConfidence) -> [Entry] {
        entries.filter { $0.confidence == confidence }
    }

    func entry(for behaviour: InsightBehaviour) -> Entry? {
        behaviour == .weekend ? weekend : entries.first { $0.behaviour == behaviour }
    }

    func plot(_ behaviour: InsightBehaviour, _ metric: InsightMetric) -> NightPlot {
        let answers = did[behaviour] ?? []
        var with: [Double] = [], without: [Double] = []
        for (night, did) in zip(nights, answers) {
            guard let value = night.values[metric], let did else { continue }
            if did { with.append(value) } else { without.append(value) }
        }
        let last = nights.last.flatMap { night -> NightPlot.LastNight? in
            guard Calendar.current.isDateInToday(night.date), let value = night.values[metric],
                  let did = answers.last ?? nil else { return nil }
            return .init(value: value, did: did)
        }
        return NightPlot(with: with, without: without, lastNight: last)
    }

    func overlap(of insight: Insight<InsightBehaviour>) -> Overlap? {
        guard insight.confidence != .learning, let mine = did[insight.behaviour] else { return nil }
        let with = mine.indices.filter { mine[$0] == true }, without = mine.indices.filter { mine[$0] == false }
        guard !with.isEmpty, !without.isEmpty else { return nil }
        return entries.compactMap { entry -> (Overlap, Double)? in
            guard entry.behaviour != insight.behaviour, let theirs = did[entry.behaviour],
                  let same = entry.insights.first(where: { $0.metric == insight.metric }),
                  same.confidence != .learning, (same.effect.delta > 0) == (insight.effect.delta > 0) else { return nil }
            let shared = with.count { theirs[$0] == true }
            let share = Double(shared) / Double(with.count)
            let otherwise = Double(without.count { theirs[$0] == true }) / Double(without.count)
            guard share >= Self.overlapShare, share >= 1.5 * otherwise else { return nil }
            return (Overlap(other: entry.behaviour, shared: shared, total: with.count), share)
        }
        .max { $0.1 < $1.1 }?.0
    }

    // MARK: - Working it out

    /// Runs the engine as it would have run on each of the last nights, and
    /// calls an insight clear only if every one of those runs did.
    private static func heldInsights(
        for behaviours: [(InsightBehaviour, [Bool?])], nights: [InsightNight]
    ) -> [Insight<InsightBehaviour>] {
        func run(leavingOut newest: Int) -> [Insight<InsightBehaviour>] {
            let count = nights.count - newest
            guard count > 0 else { return [] }
            return InsightEngine.insights(for: behaviours.map { ($0.0, Array($0.1.prefix(count))) },
                                          nights: Array(nights.prefix(count))) { $0.metrics }
        }
        var insights = run(leavingOut: 0)
        for newest in 1..<holdNights {
            guard insights.contains(where: { $0.confidence == .clear }) else { break }
            let earlier = run(leavingOut: newest).filter { $0.confidence == .clear }
            for i in insights.indices where insights[i].confidence == .clear {
                let held = earlier.contains {
                    $0.behaviour == insights[i].behaviour && $0.metric == insights[i].metric
                        && ($0.effect.delta > 0) == (insights[i].effect.delta > 0)
                }
                if !held { insights[i].confidence = .early }
            }
        }
        return insights
    }

    /// Clear before early, news before the obvious, then as the engine ranked them.
    private static func rank(_ insight: Insight<InsightBehaviour>, _ position: Int) -> (Int, Int, Int) {
        (insight.confidence.rank, insight.behaviour.isObvious(insight.metric) ? 1 : 0, position)
    }

    private static func rank(_ entry: Entry) -> (Int, Int, Double) {
        (entry.confidence.rank, entry.nightsMissing, -(entry.headline?.effect.strength ?? 0))
    }
}
