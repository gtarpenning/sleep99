import Foundation

/// What a run or an outdoor ride produced.
struct WorkoutOutput: Equatable, Sendable {
    enum Sport: String, CaseIterable, Identifiable, Sendable {
        case run = "Runs", ride = "Rides"
        var id: Self { self }
    }

    let sport: Sport
    let start: Date
    let minutes: Double
    let kilometers: Double
    let averageHR: Double?
    /// Watts.
    let power: Double?

    /// Long enough to have settled into a pace.
    var isComparable: Bool { minutes >= 10 && kilometers >= 1 }

    var speed: Double { minutes > 0 ? kilometers / minutes * 60 : 0 }
}
