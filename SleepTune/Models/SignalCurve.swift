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
    /// Readings further apart than this share of a night aren't joined.
    static let gap = 0.07

    let points: [Point]
    /// Single readings, not evened out, so they match the night's own numbers.
    let lowest: Point?
    let highest: Point?
    let median: Double?

    init(series: SleepChartSeries?, interval: DateInterval) {
        let inside = (series?.points ?? []).filter { interval.contains($0.date) }
        let readings = inside.map {
            Point(fraction: $0.date.timeIntervalSince(interval.start) / interval.duration, value: $0.value)
        }
        lowest = readings.min { $0.value < $1.value }
        highest = readings.max { $0.value < $1.value }
        median = TrendMath.median(readings.map(\.value))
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

    /// Where the drawn line is at a moment of the night. Nil where nothing is drawn.
    func value(at fraction: Double, through marked: Point? = nil) -> Double? {
        let points = points(through: marked)
        guard let next = points.firstIndex(where: { $0.fraction >= fraction }) else {
            return points.last.flatMap { fraction - $0.fraction < Self.gap / 2 ? $0.value : nil }
        }
        let after = points[next]
        guard next > 0 else { return after.fraction - fraction < Self.gap / 2 ? after.value : nil }
        let before = points[next - 1]
        let width = after.fraction - before.fraction
        guard width > 0 else { return after.value }
        guard width < Self.gap else { return nil }
        return before.value + (after.value - before.value) * (fraction - before.fraction) / width
    }

    /// From the lowest to the highest value drawn, `others` included.
    func range(including others: [Double] = []) -> ClosedRange<Double>? {
        let values = points.map(\.value) + others
        guard let low = values.min(), let high = values.max() else { return nil }
        return low...high
    }
}
