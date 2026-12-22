import Foundation

struct MetricImpact: Identifiable, Codable {
    var id: String { metricName }
    let metricName: String
    let unit: String
    let taggedAvg: Double
    let baselineAvg: Double
    let lowerIsBetter: Bool

    var delta: Double { taggedAvg - baselineAvg }
    var isHarmful: Bool { lowerIsBetter ? delta > 0 : delta < 0 }

    var taggedText: String { formatted(value: taggedAvg, unit: unit, metricName: metricName) }
    var baselineText: String { formatted(value: baselineAvg, unit: unit, metricName: metricName) }
    var deltaText: String { formatted(value: delta, unit: unit, signed: true, metricName: metricName) }
    var title: String { MetricRegistry.displayName(for: metricName) }
}

struct TagCorrelation: Identifiable {
    var id: String { tag.id.uuidString }
    let tag: SleepTag
    let taggedNights: Int
    let avgScoreTagged: Double
    let avgScoreBaseline: Double
    /// Effect on the tagged night's own sleep.
    let metricImpacts: [MetricImpact]
    /// Effect on activity the day after the tagged night; nil where that isn't
    /// compared, as for the "Active days" pseudo-tag.
    var nextDayImpacts: [MetricImpact]? = nil

    var scoreDelta: Double { avgScoreTagged - avgScoreBaseline }
}
