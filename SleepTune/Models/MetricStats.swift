import Foundation

/// Aggregated statistics for a single metric over a historical window (typically 30 days).
/// Computed from cached SleepIndicator values — all metrics including calculated ones
/// (Time to Lowest HR, Lowest Overnight HR, etc.) are covered as long as they've been cached.
struct MetricStats: Sendable {
    let avg: Double
    let min: Double
    let max: Double
    /// Number of nights contributing to these stats.
    let count: Int
    /// Raw values sorted ascending — used for percentile-based scoring thresholds.
    let sortedValues: [Double]

    init(avg: Double, min: Double, max: Double, count: Int, sortedValues: [Double] = []) {
        self.avg = avg
        self.min = min
        self.max = max
        self.count = count
        self.sortedValues = sortedValues
    }

    /// `values` in any order; not empty.
    init(values: [Double]) {
        let sorted = values.sorted()
        self.init(avg: values.reduce(0, +) / Double(Swift.max(values.count, 1)),
                  min: sorted.first ?? 0, max: sorted.last ?? 0, count: values.count, sortedValues: sorted)
    }

    /// Returns the value at the given percentile (0.0–1.0) using linear interpolation.
    /// Falls back to `avg` when fewer than 2 data points are available.
    func percentile(_ p: Double) -> Double {
        guard sortedValues.count >= 2 else { return avg }
        let clamped = Swift.max(0, Swift.min(1, p))
        let idx = clamped * Double(sortedValues.count - 1)
        let lo = Int(idx)
        let hi = Swift.min(lo + 1, sortedValues.count - 1)
        let frac = idx - Double(lo)
        return sortedValues[lo] * (1 - frac) + sortedValues[hi] * frac
    }

    /// 0–1 position of `value` within the observed min–max range.
    /// Used for placing a marker on a range bar.
    func normalizedPosition(of value: Double) -> Double {
        guard max > min else { return 0.5 }
        return Swift.min(Swift.max((value - min) / (max - min), 0), 1)
    }

    var normalizedAvg: Double { normalizedPosition(of: avg) }
}

/// The same metric's stats split by day type. `all` is always present when
/// the split exists; `weekday`/`weekend` are nil when too few nights.
struct MetricSplitStats: Sendable {
    let all: MetricStats
    let weekday: MetricStats?
    let weekend: MetricStats?

    /// Minimum nights before a split is shown or used for scoring.
    static let minNights = 5

    func stats(for dayType: DayType) -> MetricStats? {
        dayType == .weekend ? weekend : weekday
    }

    /// True when weekday and weekend averages differ by more than `fraction`
    /// of the weekday average — the threshold for surfacing the split chip.
    func differsMeaningfully(fraction: Double = 0.08) -> Bool {
        guard let wd = weekday, let we = weekend, wd.avg != 0 else { return false }
        return abs(we.avg - wd.avg) / abs(wd.avg) > fraction
    }
}

enum ScoringBaselineSetting {
    /// When set, scoring baselines use weekday nights only (if ≥ minNights).
    static let weekdayOnlyKey = "scoring.weekdayBaseline"
    static var weekdayOnly: Bool {
        get { UserDefaults.standard.bool(forKey: weekdayOnlyKey) }
        set { UserDefaults.standard.set(newValue, forKey: weekdayOnlyKey) }
    }
}
