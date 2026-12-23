import Foundation

/// What counts as a hot evening for this person, and what followed their earlier ones.
struct EveningOutlook: Equatable, Sendable {
    /// Evenings looked back at.
    static let nights = 90
    static let minimumNights = 14
    /// The hottest fifth counts, but never less than this many beats a minute:
    /// after very even weeks a fifth of the evenings would be noise.
    private static let hottest = 0.8
    private static let smallest = 5.0
    private static let minimumHotNights = 5

    /// Beats a minute over expected from which an evening counts as hot.
    let threshold: Double
    /// How much faster than usual the heart beat in the sleep after hot evenings.
    let sleepRise: Double?
    /// The same after all other evenings.
    let otherRise: Double?
    let hotNights: Int

    /// - Parameter past: Nights before the one in question, oldest first.
    init?(past: [NightSummary]) {
        let recent = past.suffix(Self.nights)
        let evenings = recent.compactMap(\.eveningRise)
        guard evenings.count >= Self.minimumNights else { return nil }
        let threshold = max(MetricStats(values: evenings).percentile(Self.hottest), Self.smallest)
        var hot: [Double] = [], other: [Double] = []
        for index in recent.indices {
            guard let evening = recent[index].eveningRise, let heartRate = recent[index].avgHR,
                  let usual = SleepStress.usualHeartRate(Array(past[..<index].suffix(NightBaseline.nights))) else { continue }
            if evening >= threshold { hot.append(heartRate - usual) } else { other.append(heartRate - usual) }
        }
        self.threshold = threshold
        hotNights = hot.count
        sleepRise = hot.count >= Self.minimumHotNights ? TrendMath.median(hot) : nil
        otherRise = other.count >= Self.minimumHotNights ? TrendMath.median(other) : nil
    }

    func isHot(_ rise: Double) -> Bool { rise >= threshold }
}
