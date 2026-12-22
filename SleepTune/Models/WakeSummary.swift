import Foundation

/// When the night ended, against the alarm if there seems to be one and
/// otherwise against the time the person usually wakes.
struct WakeSummary: Equatable, Sendable {
    /// Closer than this counts as the usual time.
    private static let closeMinutes = 15.0

    let headline: String
    let detail: String

    init?(minute: Double?, timing: WakeTiming.Result?, past: [NightSummary], dayType: DayType) {
        guard let minute else { return nil }
        let time = Self.clock(minute)
        if let timing {
            headline = WakeTiming.headline(for: timing)
            detail = "\(time), alarm \(Self.clock(timing.alarmMinute))"
            return
        }
        headline = time
        let mornings = past.filter { $0.dayType == dayType }.compactMap { WakeTiming.wakeMinute($0) }
        guard mornings.count >= MetricSplitStats.minNights else {
            detail = "This morning"
            return
        }
        let later = minute - MetricStats(values: mornings).percentile(0.5)
        detail = abs(later) < Self.closeMinutes ? "About your usual"
            : "\(WakeTiming.durationText(abs(later))) \(later > 0 ? "later" : "earlier") than usual"
    }

    static func clock(_ minute: Double) -> String {
        HomeMetric.clockText(Calendar.current.startOfDay(for: Date()).addingTimeInterval(minute.rounded() * 60))
    }
}
