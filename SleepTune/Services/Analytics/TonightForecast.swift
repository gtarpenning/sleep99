import Foundation

/// Where tonight's sleeping heart rate is heading, for every bedtime that is still possible.
struct TonightForecast: Equatable, Sendable {
    struct Step: Equatable, Identifiable, Sendable {
        let bedtime: Date
        let forecast: HeartForecast
        var id: Date { bedtime }
    }

    /// The forecast learned from readings three hours before sleep, and holds from about four.
    private static let lead: TimeInterval = 4 * 3600
    /// Still awake this long after the usual bedtime counts; later on it is morning without a night.
    private static let latest: TimeInterval = 3 * 3600
    private static let spacing: TimeInterval = 15 * 60
    private static let before: TimeInterval = 2 * 3600
    private static let after: TimeInterval = 2.5 * 3600

    let night: Date
    /// At least two hours of bedtimes, earliest first.
    let steps: [Step]
    /// The bedtime to begin with: the usual one, or now if that has passed.
    let start: Step
    let usual: Double

    /// The morning that a moment's coming night belongs to.
    static func night(after now: Date, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.component(.hour, from: now) < 12 ? today : calendar.date(byAdding: .day, value: 1, to: today) ?? today
    }

    /// Nil until the evening, while there is too little to learn from, without the watch, and once asleep.
    /// - Parameters:
    ///   - night: From `night(after:)`.
    ///   - nights: Stored nights, oldest first.
    init?(night: Date, heart: WakingHeart, nights: [NightSummary], watchStarts: [Date], now: Date = Date(), calendar: Calendar = .current) {
        guard let usualBedtime = heart.usualBedtime(before: night).map({ Self.step(near: $0, .toNearestOrAwayFromZero) }),
              now >= usualBedtime - Self.lead, now <= usualBedtime + Self.latest, !heart.hasSlept(before: night) else { return nil }
        let past = nights.filter { $0.night < night }
        let soonest = Self.step(near: now, .up), begin = max(usualBedtime, soonest)
        guard let readings = heart.readings(before: night, asleepAt: begin, now: now),
              let tonight = ForecastNight.tonight(night, readings: readings, after: past, watchStarts: watchStarts, calendar: calendar),
              let forecaster = HeartForecaster(ForecastNight.examples(past, at: .evening, watchStarts: watchStarts, calendar: calendar))
        else { return nil }
        let first = forecaster.forecast(tonight)
        steps = stride(from: max(soonest, usualBedtime - Self.before), through: begin + Self.after, by: Self.spacing).map { bedtime in
            var forecast = forecaster.forecast(tonight.delayed(byHours: bedtime.timeIntervalSince(begin) / 3600))
            // Going to bed later changes only how long one has been awake, so nothing else may seem to move.
            forecast.reasons = first.reasons
            forecast.reasons[.awake, default: 0] += forecast.expected - first.expected
            return Step(bedtime: bedtime, forecast: forecast)
        }
        start = Step(bedtime: begin, forecast: first)
        usual = first.usual
        self.night = night
    }

    /// The step nearest to the bedtime someone chose, as long as they chose it for tonight.
    func step(at chosen: Date?) -> Step {
        guard let chosen, abs(chosen.timeIntervalSince(start.bedtime)) < 12 * 3600 else { return start }
        return steps.min { abs($0.bedtime.timeIntervalSince(chosen)) < abs($1.bedtime.timeIntervalSince(chosen)) } ?? start
    }

    private static func step(near date: Date, _ rule: FloatingPointRoundingRule) -> Date {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / spacing).rounded(rule) * spacing)
    }
}
