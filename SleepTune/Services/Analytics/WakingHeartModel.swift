import Foundation

/// What a person's heart rate usually is while awake, from the time of day and
/// how much they are walking.
struct WakingHeartModel: Equatable, Sendable {
    /// One slice, as the numbers the fit works with.
    struct Row: Sendable {
        let start: Date
        let heartRate: Double
        /// A constant, the time of day as a point on a circle, and steps a minute.
        let inputs: SIMD4<Double>

        init(_ slice: WakingSlice, timeZone: TimeZone = .current) {
            let local = slice.start.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: slice.start))
            let angle = local.truncatingRemainder(dividingBy: 86_400) / 86_400 * 2 * .pi
            start = slice.start
            heartRate = slice.heartRate
            // Past a brisk walk more steps mean running, which is a workout and not fitted here.
            inputs = SIMD4(1, cos(angle), sin(angle), min(max(slice.stepsPerMinute, 0), 130))
        }
    }

    /// 28 days of wear give about 4,000.
    static let minimumRows = 1_500
    private static let rounds = 5
    /// Misses smaller than this count fully; larger ones less, so a scare or a sauna doesn't bend the line.
    private static let ordinaryMiss = 3.0

    private let weights: SIMD4<Double>

    init?(_ rows: ArraySlice<Row>) {
        guard rows.count >= Self.minimumRows, var fit = Self.solve(rows, weight: { _ in 1 }) else { return nil }
        for _ in 0..<Self.rounds {
            let last = fit
            guard let next = Self.solve(rows, weight: { 1 / max(abs($0.heartRate - ($0.inputs * last).sum()), Self.ordinaryMiss) })
            else { return nil }
            fit = next
        }
        weights = fit
    }

    func expected(_ row: Row) -> Double { (row.inputs * weights).sum() }

    /// Weighted least squares by the normal equations. Nil when the inputs don't
    /// vary enough to tell apart, as without any steps.
    private static func solve(_ rows: ArraySlice<Row>, weight: (Row) -> Double) -> SIMD4<Double>? {
        var left = [SIMD4<Double>](repeating: .zero, count: 4), right = SIMD4<Double>.zero
        for row in rows {
            let scaled = row.inputs * weight(row)
            for index in 0..<4 { left[index] += scaled * row.inputs[index] }
            right += scaled * row.heartRate
        }
        for pivot in 0..<4 {
            guard let best = (pivot..<4).max(by: { abs(left[$0][pivot]) < abs(left[$1][pivot]) }),
                  abs(left[best][pivot]) > 1e-6 else { return nil }
            left.swapAt(pivot, best)
            (right[pivot], right[best]) = (right[best], right[pivot])
            for row in 0..<4 where row != pivot {
                let factor = left[row][pivot] / left[pivot][pivot]
                left[row] -= left[pivot] * factor
                right[row] -= right[pivot] * factor
            }
        }
        return SIMD4(right[0] / left[0][0], right[1] / left[1][1], right[2] / left[2][2], right[3] / left[3][3])
    }
}
