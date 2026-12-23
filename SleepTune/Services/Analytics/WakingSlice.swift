import Foundation

/// Five minutes with the watch on: the heart rate, and how much of it walking explains.
struct WakingSlice: Equatable, Sendable {
    static let length: TimeInterval = 5 * 60

    let start: Date
    let heartRate: Double
    let stepsPerMinute: Double
}
