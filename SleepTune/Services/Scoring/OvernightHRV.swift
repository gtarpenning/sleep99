import Foundation

/// Heart rate variability of a whole night, from the five-minute RMSSD readings
/// newer watches take while you sleep. Medians, so the inflated readings an
/// irregular heartbeat gives don't move the night.
struct OvernightHRV: Equatable, Sendable {
    static let metricName = "Overnight HRV"
    static let earlyKey = "HRV First Hours"
    static let lateKey = "HRV Last Hours"
    /// An hour's worth. A few spot checks say little about a night.
    static let minimumReadings = 12
    /// Length of the start and the end that are compared.
    static let part: TimeInterval = 3 * 3600
    private static let minimumPartReadings = 8

    let typical: Double
    /// First and last three hours. Nil for nights too short to have both.
    let early: Double?
    let late: Double?

    init?(readings: [SleepChartPoint], asleep: DateInterval) {
        let inside = readings.filter { asleep.contains($0.date) && $0.value > 0 }
        guard inside.count >= Self.minimumReadings, let typical = TrendMath.median(inside.map(\.value)) else { return nil }
        func middle(from start: Date, to end: Date) -> Double? {
            let values = inside.filter { $0.date >= start && $0.date <= end }.map(\.value)
            return values.count >= Self.minimumPartReadings ? TrendMath.median(values) : nil
        }
        self.typical = typical
        let hasBoth = asleep.duration >= 2 * Self.part
        early = hasBoth ? middle(from: asleep.start, to: asleep.start + Self.part) : nil
        late = hasBoth ? middle(from: asleep.end - Self.part, to: asleep.end) : nil
    }

    /// As stored in `NightSummary.metrics`.
    var metrics: [String: Double] {
        var metrics = [Self.metricName: typical]
        metrics[Self.earlyKey] = early
        metrics[Self.lateKey] = late
        return metrics
    }
}
