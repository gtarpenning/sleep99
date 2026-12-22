import Foundation

/// Behaviours read from Health instead of typed in. Every limit is relative to
/// the person's own recent days, so a nurse and a desk worker both get a
/// "big step day" now and then.
enum AutoTag: String, Codable, Sendable, CaseIterable, Identifiable {
    case bigStepDay, lotsOfStairs, lotsOfExercise, lateWorkout, lateBedtime

    var id: Self { self }

    /// Nights of history the personal limits look at.
    static let window = 60
    private static let minimumHistory = 14
    static let defaultLateWorkoutHours = 4.0
    static let lateBedtimeHours = 0.75

    /// A night's value, and what it takes to earn the tag.
    struct Reading: Sendable, Equatable {
        let value: Double
        let limit: Double
        var isTagged: Bool { value >= limit }
    }

    /// For each night: did it, didn't, or nil when Health doesn't say.
    static func detect(
        _ tag: AutoTag, in nights: [InsightNight], lateWorkoutHours: Double = defaultLateWorkoutHours
    ) -> [Bool?] {
        readings(tag, in: nights, lateWorkoutHours: lateWorkoutHours).map { $0?.isTagged }
    }

    static func readings(
        _ tag: AutoTag, in nights: [InsightNight], lateWorkoutHours: Double = defaultLateWorkoutHours
    ) -> [Reading?] {
        switch tag {
        case .bigStepDay:     return aboveOwnTopQuarter(nights.map(\.steps), floor: 6_000)
        case .lotsOfStairs:   return aboveOwnTopQuarter(nights.map(\.flights), floor: 10)
        case .lotsOfExercise: return aboveOwnTopQuarter(nights.map(\.exerciseMinutes), floor: 30)
        case .lateWorkout:
            // Compared with workout days that ended earlier, not with rest days.
            return nights.map { reading($0.workoutEnd, limit: $0.usualBedtime.map { $0 - lateWorkoutHours }) }
        case .lateBedtime:
            return nights.map { reading($0.bedtime, limit: $0.usualBedtime.map { $0 + lateBedtimeHours }) }
        }
    }

    private static func aboveOwnTopQuarter(_ values: [Double?], floor: Double) -> [Reading?] {
        values.indices.map { i in
            reading(values[i], limit: quantile(0.75, ofRecent: values, before: i).map { max($0, floor) })
        }
    }

    private static func reading(_ value: Double?, limit: Double?) -> Reading? {
        guard let value, let limit else { return nil }
        return Reading(value: value, limit: limit)
    }

    /// Quantile of the values in the window before `index`; nil until there are enough.
    static func quantile(_ q: Double, ofRecent values: [Double?], before index: Int) -> Double? {
        let sorted = values[max(0, index - window)..<index].compactMap { $0 }.sorted()
        guard sorted.count >= minimumHistory else { return nil }
        let position = q * Double(sorted.count - 1), low = Int(position)
        let high = min(low + 1, sorted.count - 1)
        return sorted[low] + (position - Double(low)) * (sorted[high] - sorted[low])
    }
}
