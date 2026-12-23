import Foundation

/// How far back Health lets the app read.
struct HistoryLimit: Equatable, Sendable {
    /// Insights compare weeks and months, so less than this is worth a word.
    static let enoughDays = 90

    /// The first day shared; nil when all of it is.
    let date: Date?

    /// The first day shared, while that leaves too little to work with. The day stays
    /// the same as nights are added, so this goes away by itself.
    func tooRecent(now: Date = Date(), calendar: Calendar = .current) -> Date? {
        guard let date, let needed = calendar.date(byAdding: .day, value: -Self.enoughDays, to: now), date > needed else { return nil }
        return date
    }
}
