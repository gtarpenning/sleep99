import Foundation

/// How alike the days are: the chance of being in the same state, asleep or
/// awake, at the same time on two days in a row. 100 is the same every day, 0 is
/// random. Counts the main sleep only.
enum SleepRegularity {
    static let days = 30
    private static let minimumPairs = 10

    /// - Parameter nights: Any order.
    static func index(of nights: [NightSummary], endingOn date: Date, calendar: Calendar = .current) -> Double? {
        let byKey = NightSummary.byKey(NightBaseline.past(of: calendar.date(byAdding: .day, value: 1, to: date) ?? date, in: nights))
        var same: [Double] = []
        for night in byKey.values {
            guard let next = byKey[night.followingKey(calendar: calendar)], let a = hours(night), let b = hours(next) else { continue }
            let both = max(0, min(a.upperBound, b.upperBound) - max(a.lowerBound, b.lowerBound))
            let different = (a.upperBound - a.lowerBound) + (b.upperBound - b.lowerBound) - 2 * both
            same.append(1 - different / 24)
        }
        guard same.count >= minimumPairs else { return nil }
        return max(0, 200 * same.reduce(0, +) / Double(same.count) - 100)
    }

    /// Falling asleep and waking, in hours from the noon before.
    private static func hours(_ night: NightSummary) -> ClosedRange<Double>? {
        guard let bed = night.metrics[HomeMetric.bedtime.rawValue], let wake = WakeTiming.wakeMinute(night).map({ $0 / 60 + 12 }), wake > bed
        else { return nil }
        return bed...wake
    }
}
