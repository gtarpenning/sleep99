import Foundation

/// Behaviours read from Health instead of typed in. Every limit is relative to
/// the person's own recent days, so a nurse and a desk worker both get a
/// "big step day" now and then.
enum AutoTag: String, Codable, Sendable, CaseIterable {
    case bigStepDay, lotsOfStairs, lotsOfExercise, lateWorkout, lateBedtime

    /// Days of history the personal limits look at.
    static let window = 60
    private static let minimumHistory = 14
    static let lateWorkoutHours = 4.0
    static let lateBedtimeHours = 0.75

    /// For each night: did it, didn't, or nil when Health doesn't say.
    static func detect(_ tag: AutoTag, in nights: [InsightNight]) -> [Bool?] {
        switch tag {
        case .bigStepDay:   return aboveOwnTopQuarter(nights.map(\.steps), floor: 6_000)
        case .lotsOfStairs: return aboveOwnTopQuarter(nights.map(\.flights), floor: 10)
        case .lotsOfExercise: return aboveOwnTopQuarter(nights.map(\.exerciseMinutes), floor: 30)
        case .lateWorkout:
            // Compared with workout days that ended earlier, not with rest days.
            return nights.map { night in night.workoutEndToBed.map { $0 < lateWorkoutHours } }
        case .lateBedtime:
            let bedtimes = nights.map(\.bedtime)
            return bedtimes.indices.map { i in
                guard let bedtime = bedtimes[i], let usual = quantile(0.5, of: recent(bedtimes, before: i)) else { return nil }
                return bedtime - usual >= lateBedtimeHours
            }
        }
    }

    private static func aboveOwnTopQuarter(_ values: [Double?], floor: Double) -> [Bool?] {
        values.indices.map { i in
            guard let value = values[i], let limit = quantile(0.75, of: recent(values, before: i)) else { return nil }
            return value >= max(limit, floor)
        }
    }

    private static func recent(_ values: [Double?], before index: Int) -> [Double] {
        values[max(0, index - window)..<index].compactMap { $0 }
    }

    private static func quantile(_ q: Double, of values: [Double]) -> Double? {
        guard values.count >= minimumHistory else { return nil }
        let sorted = values.sorted()
        let position = q * Double(sorted.count - 1), low = Int(position)
        let high = min(low + 1, sorted.count - 1)
        return sorted[low] + (position - Double(low)) * (sorted[high] - sorted[low])
    }
}
