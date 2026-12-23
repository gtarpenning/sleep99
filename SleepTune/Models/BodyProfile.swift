import Foundation

/// What Health knows about the person that doesn't change from day to day.
struct BodyProfile: Equatable, Sendable {
    let birthday: Date
    let sex: BiologicalSex?

    /// In years, with the part of the running year.
    func age(on date: Date) -> Double { date.timeIntervalSince(birthday) / (365.2425 * 86_400) }
}
