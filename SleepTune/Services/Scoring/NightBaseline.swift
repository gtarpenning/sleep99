import Foundation

/// What a night is scored against: the 30 nights before it.
enum NightBaseline {
    static let nights = UsualRange.nights

    /// Each metric's stats, over all of `past` and split by day type.
    static func stats(of past: [NightSummary]) -> [String: MetricSplitStats] {
        var all: [String: [Double]] = [:]
        var weekday: [String: [Double]] = [:]
        var weekend: [String: [Double]] = [:]
        for night in past {
            for (name, value) in night.metrics {
                all[name, default: []].append(value)
                if night.dayType == .weekend { weekend[name, default: []].append(value) }
                else { weekday[name, default: []].append(value) }
            }
        }
        func stats(_ values: [Double]?) -> MetricStats? {
            guard let values, values.count >= MetricSplitStats.minNights else { return nil }
            return MetricStats(values: values)
        }
        return Dictionary(uniqueKeysWithValues: all.map { name, values in
            (name, MetricSplitStats(all: MetricStats(values: values),
                                    weekday: stats(weekday[name]), weekend: stats(weekend[name])))
        })
    }

    /// The value of each metric that earns full points. Weekday nights only when
    /// the user chose that, for metrics with enough of them.
    static func targets(_ stats: [String: MetricSplitStats], weekdayOnly: Bool) -> [String: Double] {
        stats.reduce(into: [:]) { targets, pair in
            let used = weekdayOnly ? pair.value.weekday ?? pair.value.all : pair.value.all
            targets[pair.key] = effectiveBaseline(name: pair.key, stats: used)
        }
    }

    /// The nights that count for scoring `night`, out of `nights`.
    static func past(of night: Date, in nights: some Sequence<NightSummary>, calendar: Calendar = .current) -> [NightSummary] {
        let day = calendar.startOfDay(for: night)
        guard let start = calendar.date(byAdding: .day, value: -Self.nights, to: day) else { return [] }
        // Older builds also saved nights without any sleep data, as zeros.
        return nights.filter { $0.night >= start && $0.night < day && ($0.durationHours ?? 0) > 0 }
    }
}
