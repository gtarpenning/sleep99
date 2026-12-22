import Foundation

/// Did you wake before your alarm, to it, or sleep past it?
///
/// iOS has no API for reading the Clock app's alarms, so the alarm is inferred:
/// an alarm makes wake times pile up at one clock time, while natural waking
/// spreads out. When enough recent mornings of the same day type land inside a
/// few minutes of each other, that time is treated as the usual alarm and each
/// night is read against it.
enum WakeTiming {

    /// Indicator / `NightSummary.metrics` key: wake time in hours since local midnight.
    static let metricName = "Wake Time"
    /// Derived, in-memory metric: minutes woken before the inferred alarm
    /// (0 ≈ woke to it, negative = slept past it). Added by `annotate(_:)`.
    static let leadMetricName = "Wake vs Alarm"

    /// Calendar days of same-day-type history used to infer the alarm.
    static let lookbackDays = 28
    /// Fewer mornings than this is too little to call anything a habit.
    static let minHistoryNights = 6
    /// Wake times this close together (minutes) count as the same alarm.
    static let clusterWidth = 8.0
    static let minClusterNights = 4
    static let minClusterShare = 0.3
    /// Waking at least this many minutes ahead counts as beating the alarm.
    static let earlyMinutes = 10.0
    /// Up to this long after the alarm still reads as an alarm wake (snooze).
    static let snoozeMinutes = 20.0

    enum Kind: String, Sendable { case beforeAlarm, atAlarm, sleptIn }

    struct Result: Equatable, Sendable {
        let kind: Kind
        /// Minute of the day the night ended.
        let wakeMinute: Double
        /// Minute of the day of the inferred alarm.
        let alarmMinute: Double
        /// Alarm − wake, in minutes. Positive = woke before the alarm.
        var leadMinutes: Double { alarmMinute - wakeMinute }
    }

    // MARK: - Inputs

    /// Hours since local midnight, the stored form of a wake time.
    static func hours(of date: Date, calendar: Calendar = .current) -> Double {
        let c = calendar.dateComponents([.hour, .minute, .second], from: date)
        return Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60 + Double(c.second ?? 0) / 3600
    }

    /// Minute of the day a night ended: the stored wake-time metric, or for
    /// records that predate it, the end of the sleep window if one was saved.
    static func wakeMinute(_ n: NightSummary, calendar: Calendar = .current) -> Double? {
        if let stored = n.metrics[metricName] { return stored * 60 }
        return n.sleepEnd.map { hours(of: $0, calendar: calendar) * 60 }
    }

    // MARK: - Inference

    /// The usual alarm, as a minute of the day, or nil when wake times are too
    /// few or too spread out to suggest one.
    static func inferAlarm(wakeMinutes: [Double]) -> Double? {
        let sorted = wakeMinutes.sorted()
        guard sorted.count >= minHistoryNights else { return nil }
        var best: ArraySlice<Double> = []
        var lo = 0
        for hi in sorted.indices {
            while sorted[hi] - sorted[lo] > clusterWidth { lo += 1 }
            if hi - lo + 1 > best.count { best = sorted[lo...hi] }
        }
        let needed = Swift.max(Double(minClusterNights), (Double(sorted.count) * minClusterShare).rounded(.up))
        guard Double(best.count) >= needed else { return nil }
        let cluster = Array(best)
        let mid = cluster.count / 2
        return cluster.count.isMultiple(of: 2) ? (cluster[mid - 1] + cluster[mid]) / 2 : cluster[mid]
    }

    static func classify(wakeMinute: Double, alarmMinute: Double) -> Result {
        let lead = alarmMinute - wakeMinute
        let kind: Kind = lead >= earlyMinutes ? .beforeAlarm : lead < -snoozeMinutes ? .sleptIn : .atAlarm
        return Result(kind: kind, wakeMinute: wakeMinute, alarmMinute: alarmMinute)
    }

    /// Reads one night against the alarm inferred from the `lookbackDays`
    /// before it (itself included), using only nights of the same day type.
    static func evaluate(night: NightSummary, history: [NightSummary], calendar: Calendar = .current) -> Result? {
        guard let wake = wakeMinute(night, calendar: calendar),
              let start = calendar.date(byAdding: .day, value: -lookbackDays, to: night.night) else { return nil }
        var minutes: [Double] = [wake]
        for other in history where other.night > start && other.night < night.night && other.dayType == night.dayType {
            if let m = wakeMinute(other, calendar: calendar) { minutes.append(m) }
        }
        guard let alarm = inferAlarm(wakeMinutes: minutes) else { return nil }
        return classify(wakeMinute: wake, alarmMinute: alarm)
    }

    /// Adds `leadMetricName` to every night that can be read against an alarm,
    /// so trends and correlations can treat it like any stored metric.
    static func annotate(_ nights: [NightSummary], calendar: Calendar = .current) -> [NightSummary] {
        let sorted = nights.sorted { $0.night < $1.night }
        return sorted.enumerated().map { i, night in
            // History is ascending, so only the tail before `i` can be in range.
            let window = sorted[Swift.max(0, i - lookbackDays)..<i]
            guard let result = evaluate(night: night, history: Array(window), calendar: calendar) else { return night }
            var out = night
            out.metrics[leadMetricName] = Swift.min(180, Swift.max(-180, result.leadMinutes))
            return out
        }
    }

    // MARK: - Formatting

    /// "25 min early", "At alarm", "Slept in 1h 10m".
    static func headline(for result: Result) -> String {
        switch result.kind {
        case .beforeAlarm: return "\(durationText(result.leadMinutes)) early"
        case .atAlarm:     return "At alarm"
        case .sleptIn:     return "Slept in \(durationText(-result.leadMinutes))"
        }
    }

    /// "6:20 AM · alarm 6:45 AM"
    static func detail(for result: Result, calendar: Calendar = .current) -> String {
        "\(clockText(minuteOfDay: result.wakeMinute, calendar: calendar)) · alarm \(clockText(minuteOfDay: result.alarmMinute, calendar: calendar))"
    }

    static func durationText(_ minutes: Double) -> String {
        let total = Int(minutes.rounded())
        return total < 60 ? "\(total) min" : "\(total / 60)h \(total % 60)m"
    }

    /// "6:45 AM" for a minute of the day.
    static func clockText(minuteOfDay: Double, calendar: Calendar = .current) -> String {
        let total = Int(minuteOfDay.rounded())
        let date = calendar.date(bySettingHour: (total / 60) % 24, minute: total % 60, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}
