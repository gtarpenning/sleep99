import Foundation

/// A smooth curve through noisy examples, for a few hundred of them: a Gaussian process.
/// Nights like tonight count most; far from anything seen it falls back to the average.
struct SmoothCurve: Sendable {
    /// How alike two nights must be to inform each other, in standard deviations.
    private static let reach = 4.0
    /// How much of a straight line is mixed in, so that extremes aren't flattened.
    private static let slope = 0.05
    /// The part of the spread that no input explains.
    private static let noise = 0.7
    private static let trimmed = 0.005

    private struct Column: Sendable { let middle, low, high, mean, deviation: Double }

    private let columns: [Column]
    private let examples: [[Double]]
    private let weights: [Double]
    private let mean: Double
    private let deviation: Double
    /// How far off each example would have been, had it been left out.
    let misses: [Double]

    /// - Parameters:
    ///   - inputs: One row an example, all equally long; nil where unknown.
    ///   - outcomes: As many as there are rows.
    init?(inputs: [[Double?]], outcomes: [Double]) {
        guard inputs.count == outcomes.count, inputs.count > 1, let width = inputs.first?.count else { return nil }
        let columns = (0..<width).map { index in Self.column(inputs.map { $0[index] }) }
        let examples = inputs.map { Self.scaled($0, columns) }
        let mean = outcomes.reduce(0, +) / Double(outcomes.count)
        let deviation = Self.deviation(outcomes, mean: mean)
        guard deviation > 0,
              let inverse = Self.inverse(examples.enumerated().map { row, example in
                  examples[...row].map { Self.likeness(example, $0) }
              }) else { return nil }
        let targets = outcomes.map { ($0 - mean) / deviation }
        let weights = inverse.map { zip($0, targets).reduce(0) { $0 + $1.0 * $1.1 } }
        self.columns = columns
        self.examples = examples
        self.weights = weights
        self.mean = mean
        self.deviation = deviation
        misses = weights.indices.map { weights[$0] / inverse[$0][$0] * deviation }
    }

    /// - Parameter inputs: Unknown ones count as the middle of the examples.
    func value(_ inputs: [Double?]) -> Double {
        let point = Self.scaled(inputs, columns)
        return mean + deviation * zip(examples, weights).reduce(0) { $0 + Self.likeness(point, $1.0) * $1.1 }
    }

    /// The average of each input, for asking what one of them adds.
    var averages: [Double] { columns.map(\.mean) }

    private static func column(_ values: [Double?]) -> Column {
        let known = values.compactMap { $0 }
        let middle = TrendMath.median(known) ?? 0
        let filled = values.map { $0 ?? middle }
        let stats = MetricStats(values: filled)
        let low = stats.percentile(trimmed), high = stats.percentile(1 - trimmed)
        let clipped = filled.map { min(max($0, low), high) }
        let mean = clipped.reduce(0, +) / Double(clipped.count)
        return Column(middle: middle, low: low, high: high, mean: mean, deviation: deviation(clipped, mean: mean) + 1e-9)
    }

    private static func scaled(_ inputs: [Double?], _ columns: [Column]) -> [Double] {
        zip(inputs, columns).map { (min(max($0 ?? $1.middle, $1.low), $1.high) - $1.mean) / $1.deviation }
    }

    private static func deviation(_ values: [Double], mean: Double) -> Double {
        (values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)).squareRoot()
    }

    private static func likeness(_ one: [Double], _ other: [Double]) -> Double {
        var distance = 0.0, product = 0.0
        for index in one.indices {
            distance += (one[index] - other[index]) * (one[index] - other[index])
            product += one[index] * other[index]
        }
        return exp(-distance / (2 * reach * reach)) + slope * (1 + product)
    }

    /// The inverse of `lower` plus the noise, by Cholesky.
    /// - Parameter lower: The rows of a symmetric matrix up to and including the diagonal.
    private static func inverse(_ lower: [[Double]]) -> [[Double]]? {
        let count = lower.count
        var root = [Double](repeating: 0, count: count * count), flipped = root
        for row in 0..<count {
            for column in 0...row {
                var sum = lower[row][column] + (row == column ? noise : 0)
                for index in 0..<column { sum -= root[row * count + index] * root[column * count + index] }
                if row == column {
                    guard sum > 0 else { return nil }
                    root[row * count + row] = sum.squareRoot()
                } else {
                    root[row * count + column] = sum / root[column * count + column]
                }
            }
        }
        // The inverse of the root, one column after another; stored by column.
        for column in 0..<count {
            flipped[column * count + column] = 1 / root[column * count + column]
            for row in (column + 1)..<max(count, column + 1) {
                var sum = 0.0
                for index in column..<row { sum -= root[row * count + index] * flipped[column * count + index] }
                flipped[column * count + row] = sum / root[row * count + row]
            }
        }
        var result = [[Double]](repeating: [Double](repeating: 0, count: count), count: count)
        for row in 0..<count {
            for column in 0...row {
                var sum = 0.0
                for index in row..<count { sum += flipped[row * count + index] * flipped[column * count + index] }
                result[row][column] = sum
                result[column][row] = sum
            }
        }
        return result
    }
}
