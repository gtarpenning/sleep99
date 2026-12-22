import Foundation

/// Where someone's own nights normally fall: the middle 80% of the last 30.
/// Tighter ranges call an ordinary night unusual too often. Wider ones only
/// move when something is badly off.
struct UsualRange: Equatable, Sendable {
    static let nights = 30
    /// With fewer, a range says more about luck than about the person.
    static let minimumNights = 10
    private static let tail = 0.1

    enum Side: Equatable, Sendable { case below, inside, above }

    let low: Double
    let high: Double
    let median: Double
    /// Smallest difference that shows once the value is written out.
    let step: Double

    init?(_ values: [Double], step: Double) {
        guard values.count >= Self.minimumNights else { return nil }
        let stats = MetricStats(values: values)
        low = stats.percentile(Self.tail)
        high = stats.percentile(1 - Self.tail)
        median = stats.percentile(0.5)
        self.step = step
    }

    /// A value has to be out by enough to see: 57 isn't above a range that is
    /// written as "51 to 57".
    func side(of value: Double) -> Side {
        value < low - step / 2 ? .below : value > high + step / 2 ? .above : .inside
    }

    /// 0 at the low end and 1 at the high end, and clearly past them outside.
    func position(of value: Double) -> Double {
        let width = high - low
        // A range with no width (no long wakes in a month) has everything in its middle.
        let raw = width < step ? 0.5 + (value - median) / step : (value - low) / width
        switch side(of: value) {
        case .below: return min(raw, -0.2)
        case .inside: return min(max(raw, 0), 1)
        case .above: return max(raw, 1.2)
        }
    }
}
