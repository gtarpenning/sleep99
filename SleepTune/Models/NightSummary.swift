import Foundation

/// Whether a night is a "school night" or not. Weekend nights are Friday and
/// Saturday nights — i.e. sleep that ends on a Saturday or Sunday morning.
enum DayType: String, Codable, Sendable, CaseIterable {
    case weekday, weekend

    static func classify(wakeDate: Date, calendar: Calendar = .current) -> DayType {
        let weekday = calendar.component(.weekday, from: wakeDate)   // 1 = Sunday … 7 = Saturday
        return (weekday == 1 || weekday == 7) ? .weekend : .weekday
    }
}

/// One night of sleep plus the previous day's activity, flattened into a
/// value type. This is what every long-range reader (trends, stats, debt,
/// correlations) consumes; `NightRecord` is only its persistence shape.
struct NightSummary: Codable, Sendable, Equatable, Identifiable {
    /// Start-of-day of the wake date — the same `date` the dashboard uses.
    let night: Date
    var score: Double
    var sleepScore: Double
    var recoveryScore: Double
    /// Indicator name → value, for every cached `SleepIndicator`.
    var metrics: [String: Double]
    var maxHR: Double?
    /// Previous day's activity.
    var steps: Double?
    var activeCalories: Double?
    var exerciseMinutes: Double?
    var peakHR: Double?
    var vo2Max: Double?
    var sleepStart: Date?
    var sleepEnd: Date?
    var dayType: DayType
    var alcoholFlag: Bool?

    var id: Date { night }

    static func key(for date: Date) -> String { DayKey.string(for: date) }

    var key: String { Self.key(for: night) }

    // Convenience accessors for the metrics we read most.
    var durationHours: Double? { metrics["Sleep Duration"] }
    var efficiencyPercent: Double? { metrics["Sleep Efficiency"] }
    var deepMinutes: Double? { metrics["Deep Sleep"] }
    var remMinutes: Double? { metrics["REM Sleep"] }
    /// Typical sleeping HR: the night's *median*, so brief spikes don't count.
    var avgHR: Double? { metrics["Overnight Heart Rate"] }
    var minHR: Double? { metrics["Lowest Overnight HR"] }
    var hrv: Double? { metrics["HRV"] }
    var respiratoryRate: Double? { metrics["Respiratory Rate"] }
    /// From `SleepStress`, once there are enough nights before this one.
    var stressMinutes: Double? {
        get { metrics[Self.stressKey] }
        set { metrics[Self.stressKey] = newValue }
    }
    /// "Sleep Stress" was a 0 to 100 score that older builds stored; not the same thing.
    static let stressKey = "Stress Minutes"
    /// How far the heart rate of the evening before was above what the time of day
    /// and walking explain. From `EveningHeart`.
    var eveningRise: Double? { metrics[Self.eveningRiseKey] }
    static let eveningRiseKey = "Evening Heart Rate Rise"

    /// Flights climbed the previous day, like `steps`.
    var flights: Double? { metrics[Self.flightsKey] }

    /// `metrics` key for the previous day's flights. Kept in the dictionary so
    /// the store needs no migration, and named apart from the "Flights Climbed"
    /// indicator, which covers the calendar day the night *ends* on.
    static let flightsKey = "Flights Day Before"

    /// When the previous day's last workout ended, in hours from the midnight
    /// that `night` starts with, so an evening workout is negative.
    var workoutEnd: Double? { metrics[Self.workoutEndKey] }
    static let workoutEndKey = "Workout End Day Before"

    func hoursFromMidnight(_ date: Date) -> Double { date.timeIntervalSince(night) / 3600 }

    /// Key of the next night's record, which carries the activity of the day
    /// right after this night.
    func followingKey(calendar: Calendar = .current) -> String {
        Self.key(for: calendar.date(byAdding: .day, value: 1, to: night) ?? night)
    }

    static func byKey(_ nights: [NightSummary]) -> [String: NightSummary] {
        Dictionary(nights.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Fills previous-day activity this record is missing; never overwrites.
    mutating func fillActivity(from activity: DailyActivitySnapshot) {
        steps = steps ?? activity.steps
        activeCalories = activeCalories ?? activity.activeCalories
        exerciseMinutes = exerciseMinutes ?? activity.exerciseMinutes
        peakHR = peakHR ?? activity.peakHR
        vo2Max = vo2Max ?? activity.vo2Max
        metrics[Self.flightsKey] = metrics[Self.flightsKey] ?? activity.floorsClimbed
        metrics[Self.workoutEndKey] = metrics[Self.workoutEndKey]
            ?? activity.workouts.map(\.endDate).max().map(hoursFromMidnight)
    }

    /// Worked out from other nights, or missing from what older builds cached.
    private static let keptMetrics = [stressKey, flightsKey, workoutEndKey, WakeTiming.metricName, OvernightHRV.metricName,
                                      OvernightHRV.earlyKey, OvernightHRV.lateKey, HRVSteadiness.metricName, eveningRiseKey] + ForecastReadings.metricNames

    /// Carries over what `existing` knows and a freshly built record may not:
    /// the user's own flag, the sleep window, and previous-day activity.
    mutating func fillMissing(from existing: NightSummary) {
        alcoholFlag = alcoholFlag ?? existing.alcoholFlag
        maxHR = maxHR ?? existing.maxHR
        if sleepStart == nil {
            sleepStart = existing.sleepStart
            sleepEnd = existing.sleepEnd
        }
        steps = steps ?? existing.steps
        activeCalories = activeCalories ?? existing.activeCalories
        exerciseMinutes = exerciseMinutes ?? existing.exerciseMinutes
        peakHR = peakHR ?? existing.peakHR
        vo2Max = vo2Max ?? existing.vo2Max
        for name in Self.keptMetrics {
            metrics[name] = metrics[name] ?? existing.metrics[name]
        }
    }

    /// Brings a night stored by an older build up to date. The score is left alone.
    mutating func applyTopUp(medianHR: Double?, activity: DailyActivitySnapshot) {
        fillActivity(from: activity)
        if let medianHR { metrics["Overnight Heart Rate"] = medianHR }
    }

    /// An empty, unscored night that keeps only the user's drink answer.
    var answerOnly: NightSummary {
        NightSummary(night: night, score: 0, sleepScore: 0, recoveryScore: 0, metrics: [:],
                     dayType: dayType, alcoholFlag: alcoholFlag)
    }

    /// Builds a summary from the dashboard's existing building blocks.
    static func make(
        night: Date,
        indicators: [SleepIndicator],
        summary: SleepScoreSummary?,
        activity: DailyActivitySnapshot?,
        signals: [SleepSignalSample] = [],
        sleepInterval: DateInterval? = nil,
        calendar: Calendar = .current
    ) -> NightSummary {
        let day = calendar.startOfDay(for: night)
        let hr = signals.filter { $0.name == SleepSignalType.heartRate.rawValue }.map(\.value)
        var record = NightSummary(
            night: day,
            score: summary?.score ?? 0,
            sleepScore: summary?.sleepScore ?? 0,
            recoveryScore: summary?.recoveryScore ?? 0,
            metrics: indicators.reduce(into: [:]) { $0[$1.name] = $1.value },
            maxHR: hr.max(),
            sleepStart: sleepInterval?.start,
            sleepEnd: sleepInterval?.end,
            dayType: DayType.classify(wakeDate: day, calendar: calendar),
            alcoholFlag: nil
        )
        if let activity { record.fillActivity(from: activity) }
        return record
    }
}
