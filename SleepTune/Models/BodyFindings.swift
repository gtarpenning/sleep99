import Foundation

/// What the stored nights and Health say about the person rather than about one night.
struct BodyFindings: Equatable, Sendable {
    static let empty = BodyFindings()

    var hasBirthday = false
    var bodyAge: BodyAgeHistory?
    var bedtime: BestBedtime?
    var regularity: Double?
    var workouts: [WorkoutReadiness] = []
    var forecast = ForecastRecord.empty

    init() {}

    /// - Parameters:
    ///   - nights: Ascending.
    ///   - drinks: `DayKey`s of nights the user tagged.
    init(nights stored: [NightSummary], drinks: Set<String>, profile: BodyProfile?, restingHR: [String: Double],
         workouts outputs: [WorkoutOutput], today: Date = Date()) {
        var nights = stored
        for index in nights.indices where drinks.contains(nights[index].key) { nights[index].alcoholFlag = true }
        hasBirthday = profile != nil
        bodyAge = profile.flatMap { BodyAgeHistory(profile: $0, nights: nights, restingHR: restingHR, today: today) }
        bedtime = BestBedtime(nights: nights)
        regularity = SleepRegularity.index(of: nights, endingOn: today)
        workouts = WorkoutOutput.Sport.allCases.compactMap { WorkoutReadiness(sport: $0, workouts: outputs, nights: nights) }
    }
}
