import Foundation

/// Whether workouts go better on mornings with good recovery. Every workout is
/// compared with the ones around it, so getting fitter over a year doesn't count,
/// and then the better half of the mornings with the other half.
struct WorkoutReadiness: Equatable, Sendable {
    enum Measure: String, CaseIterable, Identifiable, Sendable {
        /// Speed for each heartbeat. Unlike the others it doesn't depend on how hard the user meant to go.
        case efficiency = "Speed per heartbeat"
        case speed = "Speed", power = "Power", heartRate = "Heart rate", distance = "Distance"
        var id: Self { self }
        /// The same work at a lower heart rate is the better workout.
        var lowerIsBetter: Bool { self == .heartRate }

        fileprivate func value(_ workout: WorkoutOutput) -> Double? {
            switch self {
            case .efficiency: workout.averageHR.flatMap { $0 > 0 ? workout.speed / $0 : nil }
            case .speed: workout.speed
            case .power: workout.power
            case .heartRate: workout.averageHR
            case .distance: workout.kilometers
            }
        }
    }

    struct Point: Equatable, Sendable {
        let recovery: Double
        /// Percent above or below the workouts around it.
        let difference: Double
    }

    struct Finding: Identifiable, Equatable, Sendable {
        let measure: Measure
        /// Percent, after good recovery compared with the rest.
        let change: Double
        let confidence: InsightConfidence
        let points: [Point]
        var id: Measure { measure }
        var isGood: Bool? { confidence == .learning ? nil : (change < 0) == measure.lowerIsBetter }
    }

    static let minimumWorkouts = 20
    /// Days either way that count as "around it".
    private static let around = 45.0
    private static let minimumAround = 4

    let sport: WorkoutOutput.Sport
    let workouts: Int
    /// Recovery from which a morning counts as good.
    let limit: Double
    let findings: [Finding]

    init?(sport: WorkoutOutput.Sport, workouts all: [WorkoutOutput], nights: [NightSummary], calendar: Calendar = .current) {
        let byKey = NightSummary.byKey(nights)
        let mine = all.filter { $0.sport == sport }.sorted { $0.start < $1.start }
        let matched = mine.compactMap { workout -> (WorkoutOutput, NightSummary)? in
            guard let night = byKey[DayKey.string(for: workout.start, calendar: calendar)], night.recoveryScore > 0 else { return nil }
            return (workout, night)
        }
        guard matched.count >= Self.minimumWorkouts, let limit = TrendMath.median(matched.map(\.1.recoveryScore)) else { return nil }
        self.sport = sport
        self.workouts = matched.count
        self.limit = limit

        let tested = Measure.allCases.compactMap { measure -> (measure: Measure, points: [Point])? in
            let points = matched.compactMap { workout, night -> Point? in
                guard let value = measure.value(workout), value > 0 else { return nil }
                let near = mine.filter {
                    $0.start != workout.start && abs($0.start.timeIntervalSince(workout.start)) <= Self.around * 86_400
                }.compactMap(measure.value).filter { $0 > 0 }
                guard near.count >= Self.minimumAround, let usual = TrendMath.median(near) else { return nil }
                return Point(recovery: night.recoveryScore, difference: (value / usual - 1) * 100)
            }
            return points.count >= Self.minimumWorkouts ? (measure, points) : nil
        }
        findings = tested.compactMap { measure, points in
            // As ratios, so twice as long and half as long are equally far from usual.
            let ratios = points.map { log(1 + $0.difference / 100) }, isGood = points.map { $0.recovery >= limit }
            func average(_ good: Bool) -> Double? {
                let values = zip(ratios, isGood).filter { $0.1 == good }.map(\.0)
                return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
            }
            guard let after = average(true), let otherwise = average(false) else { return nil }
            // Every measure tried gives luck another chance.
            let chance = ShuffleTest.chance(values: ratios, isFirst: isGood) * Double(tested.count)
            let confidence: InsightConfidence = chance < 0.05 ? .clear : chance < 0.2 ? .early : .learning
            return Finding(measure: measure, change: (exp(after - otherwise) - 1) * 100, confidence: confidence, points: points)
        }
        guard !findings.isEmpty else { return nil }
    }
}
