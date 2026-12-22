import Foundation

/// One number of the night, read against the person's own usual range.
struct MetricReading: Identifiable, Equatable, Sendable {
    enum Tone: Equatable, Sendable { case usual, good, bad }

    let metric: HomeMetric
    let value: Double
    let text: String
    let usual: UsualRange?
    /// Points this metric took off its category's 100, and the most it could have.
    var pointsLost = 0
    var pointsPossible = 0

    var id: HomeMetric { metric }

    var tone: Tone { Self.tone(of: value, metric: metric, usual: usual) }

    /// Zero night after night, so not worth one of the four places on a card.
    var isAlwaysZero: Bool { value.rounded() == 0 && usual?.median.rounded() == 0 && metric.step == 1 }

    /// "Inside your usual range"
    var standing: String {
        guard let usual else { return "Your usual range shows after \(UsualRange.minimumNights) nights" }
        switch usual.side(of: value) {
        case .inside: return "Inside your usual range"
        case .below: return metric == .bedtime ? "Earlier than your usual" : "Below your usual range"
        case .above: return metric == .bedtime || metric == .lowestAt ? "Later than your usual" : "Above your usual range"
        }
    }

    static func tone(of value: Double, metric: HomeMetric, usual: UsualRange?) -> Tone {
        let side = usual?.side(of: value) ?? .inside
        switch (side, metric.direction) {
        case (.inside, _), (_, .neither), (.below, .moreIsABonus): return .usual
        case (.above, .higher), (.below, .lower), (.above, .moreIsABonus): return .good
        case (.below, .higher), (.above, .lower): return .bad
        }
    }
}
