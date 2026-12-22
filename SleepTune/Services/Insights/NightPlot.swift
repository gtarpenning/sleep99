import Foundation

/// The nights behind an insight, as the dot plot draws them.
struct NightPlot: Sendable, Equatable {
    struct LastNight: Sendable, Equatable {
        let value: Double
        let did: Bool
    }

    let with: [Double]
    let without: [Double]
    let lastNight: LastNight?

    var medianWith: Double? { TrendMath.median(with) }
    var medianWithout: Double? { TrendMath.median(without) }

    /// Span of the axis. A freak night doesn't squeeze all the others together;
    /// it sits at the edge.
    var range: ClosedRange<Double> {
        let sorted = (with + without).sorted()
        guard let first = sorted.first, let last = sorted.last, first < last else {
            let middle = sorted.first ?? 0
            return (middle - 1)...(middle + 1)
        }
        let trim = sorted.count / 50
        let low = sorted[trim], high = sorted[sorted.count - 1 - trim]
        let padding = max((high - low) * 0.05, 0.5)
        return (low - padding)...(high + padding)
    }

    /// How last night compares with the nights like it.
    enum Standing: Equatable { case like, above, below }

    var standing: Standing? {
        guard let lastNight else { return nil }
        let peers = (lastNight.did ? with : without).sorted()
        guard peers.count >= 4 else { return nil }
        if lastNight.value < peers[peers.count / 8] { return .below }
        if lastNight.value > peers[peers.count - 1 - peers.count / 8] { return .above }
        return .like
    }
}
