import Foundation

/// What an insight can be about.
enum InsightMetric: String, Codable, Sendable, CaseIterable {
    case sleepingHR, hrv, duration, deep, efficiency, nextDaySteps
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
    /// Hours from midnight; negative before midnight.
    var bedtime: Double?
    var workoutEnd: Double?
    /// Median bedtime of the recent nights before this one.
    var usualBedtime: Double?
}

extension InsightNight {
    /// Reads stored nights, oldest first. Nights without any sleep are left out.
    static func history(from summaries: [NightSummary]) -> [InsightNight] {
        let byKey = NightSummary.byKey(summaries)
        let hrv = HRVMeasure.key(across: summaries)
        let nights = summaries
            .filter { ($0.durationHours ?? 0) > 0 }
            .sorted { $0.night < $1.night }
            .map { night in
                var values: [InsightMetric: Double] = [:]
                values[.sleepingHR] = night.avgHR.flatMap { $0 > 0 ? $0 : nil }
                values[.hrv] = night.metrics[hrv].flatMap { $0 > 0 ? $0 : nil }
                values[.duration] = night.durationHours.map { $0 * 60 }
                values[.deep] = night.deepMinutes
                values[.efficiency] = night.efficiencyPercent
                // The next record carries the activity of the day this night ended on.
                values[.nextDaySteps] = byKey[night.followingKey()]?.steps
                return InsightNight(
                    date: night.night, isWeekend: night.dayType == .weekend, values: values,
                    steps: night.steps, flights: night.flights, exerciseMinutes: night.exerciseMinutes,
                    // Stored as hours from noon.
                    bedtime: night.metrics["Bedtime Consistency"].map { $0 - 12 },
                    workoutEnd: night.workoutEnd
                )
            }
        return addingUsualBedtimes(to: nights)
    }

    static func addingUsualBedtimes(to nights: [InsightNight]) -> [InsightNight] {
        let bedtimes = nights.map(\.bedtime)
        return nights.enumerated().map { i, night in
            var night = night
            night.usualBedtime = AutoTag.quantile(0.5, ofRecent: bedtimes, before: i)
            return night
        }
    }
}
