import Foundation

/// The start and the end of a night, each against its own usual. The start shows
/// what the evening left behind, the end how far the body got over it.
struct HRVHalves: Equatable, Sendable {
    let early: MetricReading
    let late: MetricReading

    init?(values: [String: Double], past: [NightSummary]) {
        func reading(_ key: String) -> MetricReading? {
            values[key].map {
                MetricReading(metric: .overnightHRV, value: $0, text: HomeMetric.overnightHRV.text($0),
                              usual: UsualRange(past.compactMap { $0.metrics[key] }, step: HomeMetric.overnightHRV.step))
            }
        }
        guard let early = reading(OvernightHRV.earlyKey), let late = reading(OvernightHRV.lateKey) else { return nil }
        self.early = early
        self.late = late
    }

    /// Nil on an ordinary night.
    var summary: String? {
        switch (early.tone, late.tone) {
        case (.bad, .bad): "Low from start to end"
        case (.bad, _): "Slow start, recovered by morning"
        case (_, .bad): "Good start, faded by morning"
        case (.good, .good): "High from start to end"
        default: nil
        }
    }
}
