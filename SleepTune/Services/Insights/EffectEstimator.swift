import Foundation

/// How a behaviour moved one metric, and how sure we can be.
struct Effect: Sendable, Equatable {
    /// Difference on nights with the behaviour, weekend and slow drift removed.
    let delta: Double
    let standardError: Double
    let nightsWith: Int
    let nightsWithout: Int

    /// Size of the effect in standard errors.
    var strength: Double { standardError > 0 ? abs(delta) / standardError : 0 }
}

/// Least squares of a nightly metric on "did it / didn't", with weekend and a
/// slow curve over time as company, so that a Friday habit isn't credited with
/// what Fridays do anyway. Errors allow for neighbouring nights being alike
/// (Newey–West, three nights).
enum EffectEstimator {
    /// How many nights apart two nights can be and still resemble each other.
    private static let lags = 3

    /// `time` is in days, in ascending order.
    static func estimate(values: [Double], did: [Bool], weekend: [Bool], time: [Double]) -> Effect? {
        let n = values.count
        let with = did.count(where: { $0 })
        guard n == did.count, n == weekend.count, n == time.count, n >= 12, with >= 3, n - with >= 3 else { return nil }

        let first = time.min() ?? 0, span = max((time.max() ?? 0) - first, 1)
        // The first two columns are always needed; the rest only if they vary.
        var rows = (0..<n).map { i -> [Double] in
            let t = 2 * (time[i] - first) / span - 1
            return [did[i] ? 1 : 0, 1, t, t * t]
        }
        if Set(weekend).count == 2 {
            for i in 0..<n { rows[i].append(weekend[i] ? 1 : 0) }
        }
        let k = rows[0].count

        var gram = [[Double]](repeating: [Double](repeating: 0, count: k), count: k)
        var moment = [Double](repeating: 0, count: k)
        for (row, y) in zip(rows, values) {
            for a in 0..<k {
                moment[a] += row[a] * y
                for b in 0..<k { gram[a][b] += row[a] * row[b] }
            }
        }
        guard let inverse = invert(gram) else { return nil }
        let beta = inverse.map { zip($0, moment).reduce(0) { $0 + $1.0 * $1.1 } }

        // Only the first coefficient matters, so project each night onto it.
        let influence = (0..<n).map { i -> Double in
            let fitted = zip(rows[i], beta).reduce(0) { $0 + $1.0 * $1.1 }
            return zip(inverse[0], rows[i]).reduce(0) { $0 + $1.0 * $1.1 } * (values[i] - fitted)
        }
        var variance = influence.reduce(0) { $0 + $1 * $1 }
        // Neighbours by date, not by position: nights go missing.
        for later in 1..<n {
            for earlier in stride(from: later - 1, through: max(later - lags, 0), by: -1) {
                let gap = (time[later] - time[earlier]).rounded()
                guard gap <= Double(lags) else { break }
                variance += 2 * (1 - gap / Double(lags + 1)) * influence[later] * influence[earlier]
            }
        }
        variance *= Double(n) / Double(n - k)
        guard variance > 0, beta[0].isFinite else { return nil }
        return Effect(delta: beta[0], standardError: variance.squareRoot(), nightsWith: with, nightsWithout: n - with)
    }

    /// Gauss–Jordan with partial pivoting; nil when a column is redundant.
    private static func invert(_ matrix: [[Double]]) -> [[Double]]? {
        let k = matrix.count
        var a = matrix.enumerated().map { i, row in row + (0..<k).map { $0 == i ? 1.0 : 0.0 } }
        for column in 0..<k {
            guard let pivot = (column..<k).max(by: { abs(a[$0][column]) < abs(a[$1][column]) }),
                  abs(a[pivot][column]) > 1e-9 else { return nil }
            a.swapAt(column, pivot)
            let scale = a[column][column]
            a[column] = a[column].map { $0 / scale }
            for row in 0..<k where row != column {
                let factor = a[row][column]
                guard factor != 0 else { continue }
                for j in 0..<(2 * k) { a[row][j] -= factor * a[column][j] }
            }
        }
        return a.map { Array($0.suffix(k)) }
    }
}
