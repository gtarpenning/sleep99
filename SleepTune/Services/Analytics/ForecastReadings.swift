import Foundation

/// What the watch knows about tonight's sleeping heart rate at one moment before sleep.
struct ForecastReadings: Equatable, Sendable {
    /// When the readings of past nights are taken, since a moment that far from sleep says something else.
    enum Moment: String, CaseIterable, Sendable {
        /// Three hours before sleep, for the evening itself.
        case evening = "Forecast Evening"
        /// Falling asleep, for looking back in the morning.
        case bedtime = "Forecast Bedtime"

        var lead: TimeInterval { self == .evening ? 3 * 3600 : 0 }

        func key(_ name: String) -> String { "\(rawValue) \(name)" }
    }

    /// Hours from the end of the last night until sleep.
    var hoursAwake: Double?
    /// The calmest heart rate of the last three and six hours, and of the last hour.
    var low3: Double?
    var low6: Double?
    var lowLastHour: Double?
    /// The middle of the last hour.
    var lastHour: Double?
    /// Beats a minute above what steps and the hour explain, 4 to 7 and 7 to 12 hours back.
    var riseAfternoon: Double?
    var riseMidday: Double?

    private static let fields: [(name: String, path: WritableKeyPath<ForecastReadings, Double?> & Sendable)] = [
        ("Hours Awake", \.hoursAwake), ("Low 3h", \.low3), ("Low 6h", \.low6), ("Low 1h", \.lowLastHour),
        ("Middle 1h", \.lastHour), ("Rise 4-7h", \.riseAfternoon), ("Rise 7-12h", \.riseMidday),
    ]
    /// The names under which a night's record keeps them.
    static let metricNames = Moment.allCases.flatMap { moment in fields.map { moment.key($0.name) } }

    func metrics(at moment: Moment) -> [String: Double] {
        Self.fields.reduce(into: [:]) { $0[moment.key($1.name)] = self[keyPath: $1.path] }
    }

    init() {}

    init(metrics: [String: Double], at moment: Moment) {
        for field in Self.fields { self[keyPath: field.path] = metrics[moment.key(field.name)] }
    }
}
