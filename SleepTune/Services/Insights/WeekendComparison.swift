import Foundation

/// The middle weekday night next to the middle weekend night.
struct WeekendComparison: Sendable {
    struct Row: Identifiable, Sendable {
        let name: String
        let weekday: String
        let weekend: String
        /// Whether weekends are better. Nil when the difference could be luck, or is neither.
        let isGood: Bool?

        var id: String { name }
    }

    private static let metrics: [InsightMetric] = [.duration, .deep, .sleepingHR, .hrv]

    let rows: [Row]

    /// Nil without enough of both kinds of night.
    init?(_ report: InsightReport) {
        guard let entry = report.weekend, entry.nightsMissing == 0 else { return nil }
        func middles(_ value: (InsightNight) -> Double?) -> (weekday: Double, weekend: Double)? {
            guard let weekday = TrendMath.median(report.nights.filter { !$0.isWeekend }.compactMap(value)),
                  let weekend = TrendMath.median(report.nights.filter(\.isWeekend).compactMap(value)) else { return nil }
            return (weekday, weekend)
        }
        var rows: [Row] = []
        if let bedtime = middles(\.bedtime) {
            // Kept as hours from noon there.
            func text(_ hours: Double) -> String { HomeMetric.bedtime.text(hours + 12) }
            rows.append(Row(name: "Asleep by", weekday: text(bedtime.weekday), weekend: text(bedtime.weekend), isGood: nil))
        }
        for metric in Self.metrics {
            guard let middle = middles({ $0.values[metric] }) else { continue }
            rows.append(Row(name: metric.title.replacing(" that night", with: ""),
                            weekday: metric.valueText(middle.weekday), weekend: metric.valueText(middle.weekend),
                            isGood: entry.insights.first { $0.metric == metric }?.isGood))
        }
        self.rows = rows
    }
}
