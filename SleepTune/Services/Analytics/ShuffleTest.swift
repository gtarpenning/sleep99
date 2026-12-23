import Foundation

/// How often luck alone would set two groups as far apart as they are: deals the
/// values out again at random, many times, and counts. Holds up with a few dozen
/// values, where formulas are too sure of themselves.
enum ShuffleTest {
    private static let rounds = 4_000

    static func chance(values: [Double], isFirst: [Bool]) -> Double {
        let count = isFirst.count { $0 }
        guard values.count == isFirst.count, count > 0, count < values.count else { return 1 }
        let total = values.reduce(0, +)
        /// Difference of the averages, from one group's sum.
        func gap(_ sum: Double) -> Double { abs(sum / Double(count) - (total - sum) / Double(values.count - count)) }
        let real = gap(zip(values, isFirst).reduce(0) { $0 + ($1.1 ? $1.0 : 0) }) - 1e-9
        var values = values
        var random = Generator(state: 1)   // The same answer every time for the same values.
        var hits = 0
        for _ in 0..<rounds {
            values.shuffle(using: &random)
            if gap(values.prefix(count).reduce(0, +)) >= real { hits += 1 }
        }
        return Double(hits + 1) / Double(rounds + 1)
    }

    /// SplitMix64.
    private struct Generator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}
