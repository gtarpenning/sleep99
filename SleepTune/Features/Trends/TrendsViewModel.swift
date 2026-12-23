import Foundation
import Observation

/// One metric's data on the trend chart.
struct TrendSeries: Identifiable, Sendable {
    let metric: TrendMetric
    /// One point per night.
    let points: [TrendPoint]
    /// Rolling mean, or monthly means on long ranges.
    let line: [TrendPoint]
    let average: Double?
    var id: String { metric.rawValue }
}

/// Drives the Trends screen: one to four metrics, each drawn against its own
/// axis, plus a range and a day-type filter. Starts with a single metric;
/// more are toggled on and off.
@MainActor
@Observable
final class TrendsViewModel {
    var range: TrendRange = .threeMonths { didSet { persist(); rebuild() } }
    var dayFilter: DayTypeFilter = .all { didSet { rebuild() } }
    /// Metrics on the chart, in the order they were added. Never empty.
    private(set) var selected: [TrendMetric] = [.score]
    static let maxMetrics = 4

    private(set) var nights: [NightSummary] = []
    private(set) var isLoading = false

    // Derived series
    /// One entry per selected metric, in selection order.
    private(set) var series: [TrendSeries] = []
    private(set) var weekdayScores: [Int: (avg: Double, n: Int)] = [:]
    private(set) var trendSentence: String?
    private(set) var correlations: [CorrelationFinding] = []
    private(set) var fitnessSentence: String?
    private(set) var correlationNights = 0

    private let store: NightRecordStore
    private let defaults: UserDefaults
    private static let prefsKey = "trends.prefs"

    init(store: NightRecordStore, defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults
        restore()
    }

    var canAddMetric: Bool { selected.count < Self.maxMetrics }

    /// Adds the metric to the chart, or removes it if it is already there.
    /// The last remaining metric stays, and no more than `maxMetrics` fit.
    func toggle(_ metric: TrendMetric) {
        if let index = selected.firstIndex(of: metric) {
            guard selected.count > 1 else { return }
            selected.remove(at: index)
        } else {
            guard canAddMetric else { return }
            selected.append(metric)
        }
        persist()
        rebuild()
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        // Wake-vs-alarm depends on neighbouring nights, so it is derived here
        // rather than stored.
        let all = WakeTiming.annotate((try? await store.latest(400)) ?? [])
        nights = all
        rebuild()
        let recent = Array(all.suffix(90))
        correlationNights = recent.count
        correlations = CorrelationEngine.compute(nights: recent)
        fitnessSentence = CorrelationEngine.fitnessSentence(nights: recent)
    }

    // MARK: - Series

    private func rebuild() {
        let cal = Calendar.current
        let end = cal.startOfDay(for: Date())
        let start = range.days.flatMap { cal.date(byAdding: .day, value: -$0, to: end) }
        let scoped = start.map { start in nights.filter { $0.night >= start } } ?? nights
        let dayFiltered = nights.filter(dayFilter.includes)

        series = selected.map { makeSeries(for: $0, nights: dayFiltered, from: start) }
        // Day-of-week uses the scoped range but ignores the day filter (it *is* the split).
        weekdayScores = TrendMath.weekdayAverages(
            scoped.compactMap { n in TrendMetric.score.value(from: n).map { TrendPoint(date: n.night, value: $0) } }
        )
        trendSentence = makeTrendSentence()
    }

    /// - Parameters:
    ///   - nights: Every night passing the day filter, not just the visible range,
    ///     so the rolling mean arrives at the range's left edge already warmed up
    ///     instead of starting from a single night.
    ///   - start: First visible night, or nil for all history.
    private func makeSeries(for metric: TrendMetric, nights: [NightSummary], from start: Date?) -> TrendSeries {
        let all = nights.compactMap { n in metric.value(from: n).map { TrendPoint(date: n.night, value: $0) } }
        func visible(_ points: [TrendPoint]) -> [TrendPoint] {
            start.map { start in points.filter { $0.date >= start } } ?? points
        }
        let points = visible(all)
        let line = range.usesMonthlyBuckets
            ? TrendMath.monthlyBuckets(points)
            : visible(TrendMath.rollingMean(all, window: range.rollingWindow))
        return TrendSeries(metric: metric, points: points, line: line, average: TrendMath.mean(points))
    }

    /// "Sleeping HR down 3 bpm over 90 nights while VO₂ max rose 2.4." Built
    /// from the first metric on the chart, plus the second if it moved too.
    private func makeTrendSentence() -> String? {
        guard let first = series.first, first.points.count >= 20,
              let t = TrendMath.linearTrend(first.points),
              abs(t.change) >= meaningfulChange(for: first.metric) else { return nil }
        let dir = t.change < 0 ? "down" : "up"
        var text = "\(first.metric.title) \(dir) \(first.metric.format(abs(t.change))) over \(first.points.count) nights"
        if series.count > 1, series[1].points.count >= 20, let c = TrendMath.linearTrend(series[1].points),
           abs(c.change) >= meaningfulChange(for: series[1].metric) {
            let cdir = c.change < 0 ? "fell" : "rose"
            text += " while \(series[1].metric.title) \(cdir) \(series[1].metric.format(abs(c.change)))"
        }
        return text + "."
    }

    private func meaningfulChange(for m: TrendMetric) -> Double {
        switch m {
        case .score: return 3
        case .sleepingHR, .peakHR: return 1.5
        case .hrv, .overnightHRV: return 3
        case .respiratoryRate: return 0.4
        case .duration: return 0.25
        case .deep, .rem, .exercise: return 8
        case .efficiency: return 2
        case .sleepStress: return 15
        case .wakeLead: return 8
        case .steps: return 800
        case .flights: return 2
        case .vo2Max: return 0.8
        }
    }

    // MARK: - Persistence of the last chart setup

    /// `primary` is what older builds saved; it seeds the single starting metric.
    private struct Prefs: Codable {
        var range: TrendRange
        var metrics: [TrendMetric]?
        var primary: TrendMetric?
    }

    private func persist() {
        let p = Prefs(range: range, metrics: selected, primary: selected.first)
        if let data = try? JSONEncoder().encode(p) { defaults.set(data, forKey: Self.prefsKey) }
    }

    private func restore() {
        guard let data = defaults.data(forKey: Self.prefsKey),
              let p = try? JSONDecoder().decode(Prefs.self, from: data) else { return }
        var seen = Set<TrendMetric>()
        let saved = (p.metrics ?? [p.primary].compactMap { $0 }).filter { seen.insert($0).inserted }
        if !saved.isEmpty { selected = Array(saved.prefix(Self.maxMetrics)) }
        // Last: setting the range re-saves, and must see the restored metrics.
        range = p.range
    }
}
