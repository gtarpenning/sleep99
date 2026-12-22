import Foundation

/// Formats a length of time, rounding to the nearest minute. Truncating
/// instead turns 7.2 hours (stored as 7.1999…) into "7h 11m".
enum DurationText {
    static func hoursMinutes(_ hours: Double) -> String {
        let total = minutes(hours)
        return "\(total / 60)h \(total % 60)m"
    }

    static func minutes(_ hours: Double) -> Int {
        Int((hours * 60).rounded())
    }
}
