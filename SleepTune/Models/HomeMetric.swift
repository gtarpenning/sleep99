import Foundation

/// Every number the Sleep tab shows, last night's and the day before's. The raw
/// value is the metric's name in `MetricRegistry` and `NightSummary.metrics`.
enum HomeMetric: String, CaseIterable, Identifiable, Hashable, Sendable {
    case asleep = "Sleep Duration"
    case rem = "REM Sleep"
    case deep = "Deep Sleep"
    case core = "Core Sleep"
    case bedtime = "Bedtime Consistency"
    case latency = "Sleep Latency"
    case longWakes = "Long Awakenings"
    case efficiency = "Sleep Efficiency"
    case medianHR = "Overnight Heart Rate"
    case remCycles = "REM Cycle Count"

    case lowestHR = "Lowest Overnight HR"
    /// The few readings older watches take. Named the same as `overnightHRV` on
    /// screen, where only one of the two is ever shown; see `HRVMeasure`.
    case hrv = "HRV"
    case overnightHRV = "Overnight HRV"
    case hrvSteadiness = "HRV Steadiness"
    case lowestAt = "Time to Lowest HR"
    case stress = "Stress Minutes"
    case breathing = "Respiratory Rate"
    case oxygen = "Blood Oxygen"
    case peakHRV = "Peak HRV"
    case wristTemperature = "Wrist Temperature"

    case steps = "Steps"
    case exercise = "Exercise"
    case peakHR = "Peak HR"
    case flights = "Flights"
    case activeEnergy = "Active Energy"
    case vo2Max = "VO2 Max"

    /// Which way is better, and whether the other way is worth a warning.
    enum Direction: Sendable {
        case higher, lower
        /// More is good news; less is just a quiet day.
        case moreIsABonus
        case neither
    }

    var id: Self { self }

    static let activity: [HomeMetric] = [.steps, .exercise, .peakHR, .flights, .activeEnergy, .vo2Max]

    /// A score page's rows, in reading order.
    static func all(in category: SleepIndicatorCategory) -> [HomeMetric] {
        switch category {
        case .sleepArchitecture:
            [.asleep, .rem, .deep, .core, .bedtime, .latency, .longWakes, .efficiency, .medianHR, .remCycles]
        case .recovery:
            [.lowestHR, .overnightHRV, .hrv, .lowestAt, .stress, .breathing, .hrvSteadiness, .oxygen, .peakHRV, .wristTemperature]
        case .behavior:
            activity
        }
    }

    /// The home screen card shows the first four of these there are readings for.
    /// Stress isn't one: it has a card of its own there.
    static func cardOrder(in category: SleepIndicatorCategory) -> [HomeMetric] {
        let first: [HomeMetric] = category == .sleepArchitecture ? [.asleep, .medianHR, .rem, .bedtime] : []
        return first + all(in: category).filter { !first.contains($0) && $0 != .stress }
    }

    var direction: Direction {
        switch self {
        case .steps, .exercise, .flights, .activeEnergy, .vo2Max: .moreIsABonus
        case .peakHR: .neither
        // Scored on how late it is, which the registry has no word for.
        case .bedtime, .hrvSteadiness: .lower
        default: MetricRegistry.definition(for: rawValue)?.lowerIsBetter == true ? .lower : .higher
        }
    }

    /// The smallest difference that shows once the value is written out.
    var step: Double {
        switch self {
        case .asleep, .bedtime: 1.0 / 60
        case .lowestAt: 0.01
        case .breathing, .oxygen, .wristTemperature, .vo2Max: 0.1
        case .steps: 100
        case .stress: SleepStress.sliceLength / 60
        case .activeEnergy: 10
        default: 1
        }
    }

    func value(in night: NightSummary) -> Double? {
        switch self {
        case .steps: night.steps
        case .exercise: night.exerciseMinutes
        case .peakHR: night.peakHR
        case .flights: night.flights
        case .activeEnergy: night.activeCalories
        case .vo2Max: night.vo2Max
        default: night.metrics[rawValue]
        }
    }

    func value(in day: DailyActivitySnapshot) -> Double? {
        switch self {
        case .steps: day.steps
        case .exercise: day.exerciseMinutes
        case .peakHR: day.peakHR
        case .flights: day.floorsClimbed
        case .activeEnergy: day.activeCalories
        case .vo2Max: day.vo2Max
        default: nil
        }
    }

    /// The same thing on the Insights tab, where it is tracked.
    var insightMetric: InsightMetric? {
        switch self {
        case .medianHR: .sleepingHR
        case .hrv, .overnightHRV: .hrv
        case .asleep: .duration
        case .deep: .deep
        case .efficiency: .efficiency
        default: nil
        }
    }
}
