import Foundation

/// What an insight can be about. Raw values double as storage keys.
enum InsightMetric: String, Codable, Sendable, CaseIterable {
    case sleepingHR, hrv, duration, deep, efficiency
}

/// One night as the insight engine sees it: how it went, and what the day
/// before it held. Plain values, so the engine can be tested on any data.
struct InsightNight: Sendable {
    /// Start of the wake day.
    let date: Date
    var isWeekend: Bool
    var values: [InsightMetric: Double] = [:]
    /// Activity of the day leading into the night.
    var steps: Double?
    var flights: Double?
    var exerciseMinutes: Double?
    /// Hours from midnight to falling asleep; negative before midnight.
    var bedtime: Double?
    /// Hours between the end of the day's last workout and the usual bedtime.
    var workoutEndToBed: Double?
}
