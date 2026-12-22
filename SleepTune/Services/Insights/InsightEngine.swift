import Foundation

/// How much to believe an insight. The words are the ones shown on the card.
enum InsightConfidence: String, Codable, Sendable {
    /// Holds up after allowing for every other comparison made.
    case clear
    /// Leans one way, but luck could still do this.
    case early
    /// Too few nights, or nothing to see yet.
    case learning

    var rank: Int {
        switch self {
        case .clear: 0
        case .early: 1
        case .learning: 2
        }
    }
}

struct Insight<Behaviour: Hashable & Sendable>: Sendable {
    let behaviour: Behaviour
    let metric: InsightMetric
    let effect: Effect
    var confidence: InsightConfidence
}

/// One way of asking "did this behaviour change my night?", used for tags the
/// user sets, tags read from Health, and anything added later.
enum InsightEngine {
    /// Nights needed with, and without, before anything is claimed.
    static let minimumNights = 8
    /// Share of "clear" insights allowed to be luck. Recalculating every day
    /// gives luck many tries, so `InsightReport` also waits until an insight
    /// has stayed clear for 14 nights: without that, a third of people see a false
    /// one sooner or later; with it, about one in twenty.
    static let falseDiscoveryRate = 0.03
    static let earlyStrength = 2.0

    static func insights<B: Hashable & Sendable>(
        for behaviours: [(B, [Bool?])], nights: [InsightNight], falseDiscoveryRate: Double = falseDiscoveryRate,
        metrics: (B) -> [InsightMetric] = { _ in InsightMetric.allCases }
    ) -> [Insight<B>] {
        var found: [Insight<B>] = []
        for (behaviour, did) in behaviours {
            for metric in metrics(behaviour) {
                let usable = nights.indices.filter { did[$0] != nil && nights[$0].values[metric] != nil }
                let answers = usable.map { did[$0] == true }
                let with = answers.count(where: { $0 })
                guard with >= minimumNights, answers.count - with >= minimumNights,
                      let effect = EffectEstimator.estimate(
                        values: usable.compactMap { nights[$0].values[metric] },
                        did: answers,
                        weekend: usable.map { nights[$0].isWeekend },
                        time: usable.map { nights[$0].date.timeIntervalSinceReferenceDate / 86_400 }
                      )
                else { continue }
                found.append(Insight(behaviour: behaviour, metric: metric, effect: effect,
                                     confidence: effect.strength >= earlyStrength ? .early : .learning))
            }
        }
        return promoteClear(found, rate: falseDiscoveryRate)
    }

    /// Benjamini–Hochberg over everything tested: the more questions asked, the
    /// stronger each answer has to be.
    private static func promoteClear<B>(_ insights: [Insight<B>], rate: Double) -> [Insight<B>] {
        // By chance, not strength: the same strength means less with fewer nights.
        var sorted = insights
            .map { ($0, chance(ofStrength: $0.effect.strength, nights: min($0.effect.nightsWith, $0.effect.nightsWithout))) }
            .sorted { $0.1 < $1.1 }
        let count = Double(sorted.count)
        let last = sorted.indices.last { sorted[$0].1 <= rate * Double($0 + 1) / count }
        if let last { for i in 0...last { sorted[i].0.confidence = .clear } }
        return sorted.map(\.0)
    }

    /// Two-sided probability of an effect this strong by luck. Few nights make
    /// the error itself uncertain, so strength is discounted for small counts.
    static func chance(ofStrength strength: Double, nights: Int) -> Double {
        let freedom = Double(max(nights - 1, 1))
        // Student's t turned into a normal score (Wallace's approximation).
        let z = ((8 * freedom + 1) / (8 * freedom + 3)) * (freedom * log(1 + strength * strength / freedom)).squareRoot()
        return erfc(z / 2.0.squareRoot())
    }
}
