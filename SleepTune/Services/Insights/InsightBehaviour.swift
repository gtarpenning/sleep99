import Foundation

/// Something that may have affected a night: tagged by the user, or read from Health.
enum InsightBehaviour: Hashable, Sendable, Identifiable {
    case auto(AutoTag)
    case tag(SleepTag)
    /// Friday and Saturday nights, against the others.
    case weekend

    var id: Self { self }

    /// Metrics worth testing. Left out: what the behaviour trivially implies,
    /// as active people being active the next day too.
    var metrics: [InsightMetric] {
        switch self {
        case .auto(.lateBedtime), .tag: InsightMetric.allCases
        case .auto, .weekend: InsightMetric.allCases.filter { $0 != .nextDaySteps }
        }
    }

    /// True for results that hold but tell nobody anything: going to bed late
    /// leaves less time to sleep.
    func isObvious(_ metric: InsightMetric) -> Bool {
        self == .auto(.lateBedtime) && (metric == .duration || metric == .deep)
    }
}
