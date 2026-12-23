/// Which nights to look at. A Sunday night is a weekday: there is a Monday after it.
enum NightKind: String, CaseIterable, Identifiable, Sendable {
    case all = "All nights", weekdays = "Weekdays", weekends = "Weekends"

    var id: Self { self }

    func includes(_ night: InsightNight) -> Bool {
        switch self {
        case .all: true
        case .weekdays: !night.isWeekend
        case .weekends: night.isWeekend
        }
    }

    /// One of them, mid-sentence.
    var night: String {
        switch self {
        case .all: "night"
        case .weekdays: "weekday night"
        case .weekends: "weekend night"
        }
    }

    /// Which nights those are, where it isn't plain.
    var explanation: String? {
        switch self {
        case .all: nil
        case .weekdays: "Sunday to Thursday nights"
        case .weekends: "Friday and Saturday nights"
        }
    }
}
