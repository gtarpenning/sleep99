import Foundation

/// What a metric's page draws and lists, worked out from stored nights.
struct MetricHistory: Equatable, Sendable {
    struct Point: Identifiable, Equatable, Sendable {
        let date: Date
        let value: Double
        let tone: MetricReading.Tone
        var id: Date { date }
    }

    let metric: HomeMetric
    let usual: UsualRange?
    /// Middle of the last 30 weekday and weekend nights, with enough of each.
    let weekday: Double?
    let weekend: Double?
    private let nights: [(date: Date, value: Double)]

    /// - Parameters:
    ///   - nights: Ascending, up to and including the night on screen.
    ///   - reading: That night's own reading, which may be newer than the stored one.
    init(metric: HomeMetric, nights: [NightSummary], date: Date, reading: MetricReading?, calendar: Calendar = .current) {
        let day = calendar.startOfDay(for: date)
        let past = nights.filter { $0.night < day && ($0.durationHours ?? 0) > 0 }
        self.metric = metric
        self.nights = past.compactMap { night in metric.value(in: night).map { (night.night, $0) } }
            + (reading.map { [(day, $0.value)] } ?? [])
        let recent = NightBaseline.past(of: day, in: past, calendar: calendar)
        usual = reading?.usual ?? UsualRange(recent.compactMap { metric.value(in: $0) }, step: metric.step)
        func middle(_ type: DayType) -> Double? {
            let values = recent.filter { $0.dayType == type }.compactMap { metric.value(in: $0) }
            return values.count >= MetricSplitStats.minNights ? MetricStats(values: values).percentile(0.5) : nil
        }
        weekday = middle(.weekday)
        weekend = middle(.weekend)
    }

    static func == (a: Self, b: Self) -> Bool {
        a.metric == b.metric && a.usual == b.usual && a.nights.elementsEqual(b.nights, by: ==)
    }

    /// A year is drawn as weekly averages; nights would be a blur.
    func points(_ range: MetricRange, calendar: Calendar = .current) -> [Point] {
        guard let last = nights.last?.date,
              let start = calendar.date(byAdding: .day, value: 1 - range.rawValue, to: last) else { return [] }
        let shown = nights.filter { $0.date >= start }
        guard range == .year else { return shown.map { point($0.date, $0.value) } }
        // Weeks count back from the last night, so the newest one is whole.
        let weeks = Dictionary(grouping: shown) { calendar.dateComponents([.day], from: $0.date, to: last).day.map { $0 / 7 } ?? 0 }
        return weeks.keys.sorted(by: >).compactMap { week in
            guard let nights = weeks[week], let newest = nights.last else { return nil }
            return point(newest.date, nights.map(\.value).reduce(0, +) / Double(nights.count))
        }
    }

    private func point(_ date: Date, _ value: Double) -> Point {
        Point(date: date, value: value, tone: MetricReading.tone(of: value, metric: metric, usual: usual))
    }
}
