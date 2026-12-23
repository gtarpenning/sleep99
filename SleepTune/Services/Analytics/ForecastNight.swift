import Foundation

/// One night as the forecast learns from it, or tonight with the outcome still open.
struct ForecastNight: Equatable, Sendable {
    /// What moved a forecast, in the words a person would use.
    enum Reason: CaseIterable, Sendable {
        case evening, awake, lastNight, other
    }

    private static let usualDays = 14
    private static let longDays = 90
    /// Nights on one watch before anything can be called usual.
    static let minimumNights = 5
    /// Which reason each of `inputs` belongs to.
    static let reasons: [Reason] = Array(repeating: .evening, count: 6) + [.awake, .lastNight, .lastNight, .other, .other]

    let night: Date
    /// The middle of the sleeping heart rates of the last two weeks on the same watch.
    let usual: Double
    let heartRate: Double?
    /// In the order of `reasons`.
    let inputs: [Double?]

    /// Beats a minute over usual.
    var rise: Double? { heartRate.map { $0 - usual } }

    /// Turns stored nights into examples, leaving out those the watch knows too little about.
    /// - Parameters:
    ///   - nights: Oldest first.
    ///   - watchStarts: When each new watch was first worn. They read a sleeping wrist differently, so
    ///     "usual" starts again with each.
    static func examples(_ nights: [NightSummary], at moment: ForecastReadings.Moment, watchStarts: [Date],
                         calendar: Calendar = .current) -> [ForecastNight] {
        let past = Past(nights, watchStarts: watchStarts, calendar: calendar)
        return nights.compactMap { night in
            let readings = ForecastReadings(metrics: night.metrics, at: moment)
            guard readings.low3 != nil, night.avgHR != nil else { return nil }
            return past.night(night.night, dayType: night.dayType, heartRate: night.avgHR, readings: readings)
        }
    }

    /// The coming night, from what is known now.
    static func tonight(_ night: Date, readings: ForecastReadings, after nights: [NightSummary], watchStarts: [Date],
                        calendar: Calendar = .current) -> ForecastNight? {
        guard readings.low3 != nil else { return nil }
        return Past(nights, watchStarts: watchStarts, calendar: calendar)
            .night(night, dayType: DayType.classify(wakeDate: night, calendar: calendar), heartRate: nil, readings: readings)
    }

    /// The same night with sleep starting later, or earlier when negative.
    func delayed(byHours hours: Double) -> ForecastNight {
        var moved = inputs
        for index in moved.indices where Self.reasons[index] == .awake { moved[index] = moved[index].map { $0 + hours } }
        return ForecastNight(night: night, usual: usual, heartRate: heartRate, inputs: moved)
    }

    private struct Past {
        let heartRates: [Date: Double]
        let hours: [Date: Double]
        let watchStarts: [Date]
        let calendar: Calendar

        init(_ nights: [NightSummary], watchStarts: [Date], calendar: Calendar) {
            heartRates = Dictionary(nights.compactMap { night in night.avgHR.map { (night.night, $0) } }) { $1 }
            hours = Dictionary(nights.compactMap { night in night.durationHours.map { (night.night, $0) } }) { $1 }
            self.watchStarts = watchStarts
            self.calendar = calendar
        }

        func night(_ night: Date, dayType: DayType, heartRate: Double?, readings: ForecastReadings) -> ForecastNight? {
            guard let usual = usual(before: night, days: usualDays) else { return nil }
            let before = calendar.date(byAdding: .day, value: -1, to: night)
            let lastRise = before.flatMap { day in
                heartRates[day].flatMap { rate in self.usual(before: day, days: usualDays).map { rate - $0 } }
            }
            let levels = [readings.low3, readings.low6, readings.lowLastHour, readings.lastHour].map { $0.map { $0 - usual } }
            let inputs = levels + [readings.riseAfternoon, readings.riseMidday, readings.hoursAwake, lastRise, before.flatMap { hours[$0] },
                                   dayType == .weekend ? 1 : 0, self.usual(before: night, days: longDays).map { usual - $0 }]
            return ForecastNight(night: night, usual: usual, heartRate: heartRate, inputs: inputs)
        }

        private func usual(before night: Date, days: Int) -> Double? {
            let watch = watch(on: night)
            let rates = (1...days).compactMap { back in
                calendar.date(byAdding: .day, value: -back, to: night).flatMap { self.watch(on: $0) == watch ? heartRates[$0] : nil }
            }
            return rates.count >= minimumNights ? TrendMath.median(rates) : nil
        }

        private func watch(on night: Date) -> Int { watchStarts.count { $0 <= night } }
    }
}
