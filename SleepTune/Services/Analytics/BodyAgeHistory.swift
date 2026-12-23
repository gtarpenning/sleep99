import Foundation

/// Body age worked out from stored days, for today and for each week before.
struct BodyAgeHistory: Equatable, Sendable {
    static let averagedDays = 60, fitnessDays = 30
    private static let minimumDays = 7
    private static let weeks = 52

    let profile: BodyProfile
    let current: BodyAge
    /// One a week, oldest first, the current one last.
    let points: [TrendPoint]

    /// - Parameters:
    ///   - nights: Stored nights, which carry the activity of the day before each.
    ///   - restingHR: Beats a minute by `DayKey`.
    init?(profile: BodyProfile, nights: [NightSummary], restingHR: [String: Double], today: Date = Date(), calendar: Calendar = .current) {
        func bodyAge(on date: Date) -> BodyAge? {
            BodyAge(age: profile.age(on: date), sex: profile.sex,
                    averages: Self.averages(on: date, nights: nights, restingHR: restingHR, calendar: calendar))
        }
        guard let current = bodyAge(on: today) else { return nil }
        self.profile = profile
        self.current = current
        points = (0..<Self.weeks).reversed().compactMap { week in
            guard let date = calendar.date(byAdding: .day, value: -7 * week, to: today) else { return nil }
            return bodyAge(on: date).map { TrendPoint(date: date, value: $0.years) }
        }
    }

    static func averages(on date: Date, nights: [NightSummary], restingHR: [String: Double], calendar: Calendar = .current)
        -> [BodyAge.Factor: Double] {
        let day = calendar.startOfDay(for: date)
        func since(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -days, to: day) ?? day }
        let recent = nights.filter { $0.night > since(averagedDays) && $0.night <= day }
        func mean(_ values: [Double], minimum: Int = minimumDays) -> Double? {
            values.count >= minimum ? values.reduce(0, +) / Double(values.count) : nil
        }
        var averages: [BodyAge.Factor: Double] = [:]
        averages[.steps] = mean(recent.compactMap(\.steps))
        averages[.exercise] = mean(recent.compactMap(\.exerciseMinutes))
        averages[.fitness] = mean(recent.filter { $0.night > since(fitnessDays) }.compactMap(\.vo2Max), minimum: 1)
        // The published values are for the spot checks, whatever kind the scores use.
        averages[.hrv] = mean(recent.compactMap { $0.metrics[HRVMeasure.spotChecks] })
        averages[.restingHR] = mean((0..<averagedDays).compactMap { restingHR[DayKey.string(for: since($0), calendar: calendar)] })
        return averages
    }
}
