import Foundation

/// The heart rate of one evening against what the time of day and walking explain.
/// What is left has many possible causes (drinks, a late meal, heat, coffee,
/// illness, a hard day), so it is never called stress.
struct EveningHeart: Equatable, Sendable {
    struct Point: Equatable, Sendable {
        let start: Date
        let heartRate: Double
        let expected: Double
    }

    /// 40 minutes with the watch on.
    static let minimumPoints = 8
    static let startHour = 18
    /// The last hour is left out: lying down slows the heart whatever the evening was like.
    static let windDown: TimeInterval = 3600

    let points: [Point]
    /// Beats a minute above what was expected, by the middle slice.
    let difference: Double

    init?(points: [Point]) {
        guard points.count >= Self.minimumPoints, let middle = TrendMath.median(points.map { $0.heartRate - $0.expected }) else { return nil }
        self.points = points
        difference = middle
    }
}
