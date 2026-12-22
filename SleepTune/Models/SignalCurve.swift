import Foundation

/// Readings of one night evened out for drawing: the median of every five
/// minutes, so one odd reading doesn't make a spike.
struct SignalCurve: Equatable, Sendable {
    struct Point: Equatable, Sendable {
        /// How far into the night, from 0 to 1.
        let fraction: Double
        let value: Double
    }

    private static let binLength: TimeInterval = 5 * 60

    let points: [Point]
    /// Single readings, not evened out, so they match the night's own numbers.
    let lowest: Point?
    let highest: Point?

    init(series: SleepChartSeries?, interval: DateInterval) {
        let inside = (series?.points ?? []).filter { interval.contains($0.date) }
        let readings = inside.map {
            Point(fraction: $0.date.timeIntervalSince(interval.start) / interval.duration, value: $0.value)
        }
        lowest = readings.min { $0.value < $1.value }
        highest = readings.max { $0.value < $1.value }
        let bins = Dictionary(grouping: inside) { Int($0.date.timeIntervalSince(interval.start) / Self.binLength) }
        let medians = bins.keys.sorted().map { bin in
            (bin: bin, value: MetricStats(values: (bins[bin] ?? []).map(\.value)).percentile(0.5))
        }
        points = medians.indices.map { index in
            // Only true neighbours are averaged; across a gap they are unrelated.
            let near = medians[max(0, index - 1)...min(medians.count - 1, index + 1)]
                .filter { abs($0.bin - medians[index].bin) <= 1 }
            let middle = (Double(medians[index].bin) + 0.5) * Self.binLength / interval.duration
            return Point(fraction: min(middle, 1), value: near.map(\.value).reduce(0, +) / Double(near.count))
        }
    }

    /// The points to draw, with `marked` in place of the one closest to it, so the
    /// line runs through the reading that is named.
    func points(through marked: Point?) -> [Point] {
        guard let marked, let nearest = points.indices.min(by: {
            abs(points[$0].fraction - marked.fraction) < abs(points[$1].fraction - marked.fraction)
        }) else { return points }
        var points = points
        points[nearest] = marked
        return points
    }

    /// From the lowest to the highest value drawn, `marked` included.
    func range(including marked: Point? = nil) -> ClosedRange<Double>? {
        let values = points.map(\.value) + (marked.map { [$0.value] } ?? [])
        guard let low = values.min(), let high = values.max() else { return nil }
        return low...high
    }
}
