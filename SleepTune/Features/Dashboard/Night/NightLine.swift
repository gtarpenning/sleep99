import Foundation

/// One signal of a night, ready to be drawn.
struct NightLine: Identifiable, Equatable, Sendable {
    let signal: NightSignal
    let curve: SignalCurve
    let average: Double

    var id: NightSignal { signal }

    /// Nil when there is too little to draw. The night's own median stands in for a missing `average`.
    init?(_ signal: NightSignal, series: SleepChartSeries?, in interval: DateInterval, average: Double?) {
        let curve = SignalCurve(series: series, interval: interval)
        guard curve.points.count > 1, let average = average ?? curve.median else { return nil }
        self.signal = signal
        self.curve = curve
        self.average = average
    }

    /// The point worth naming: the lowest heart rate, the highest HRV.
    var highlight: SignalCurve.Point? {
        switch signal {
        case .heartRate: curve.lowest
        case .hrv: curve.highest
        case .breathing: nil
        }
    }

    /// Everything that is drawn fits in this.
    var range: ClosedRange<Double> {
        curve.range(including: [average] + (highlight.map { [$0.value] } ?? [])) ?? average...average
    }

    func value(at fraction: Double) -> Double? { curve.value(at: fraction, through: highlight) }
}
