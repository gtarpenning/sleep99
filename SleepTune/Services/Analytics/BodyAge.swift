import Foundation

/// The age at which someone's averages would be typical, by the method Apple
/// published for Health Age: each measure adds or takes off some years, up to a
/// limit. Apple's sixth measure is its own sleep score, which apps can't read,
/// so it is left out.
struct BodyAge: Equatable, Sendable {
    enum Factor: String, CaseIterable, Identifiable, Sendable {
        case fitness, steps, exercise, restingHR, hrv
        var id: Self { self }
        /// Without these there is no body age.
        var isRequired: Bool { self != .hrv }
    }

    struct Part: Identifiable, Equatable, Sendable {
        let factor: Factor
        let value: Double
        /// The value that neither adds nor takes off anything.
        let typical: Double
        let years: Double
        var id: Factor { factor }
    }

    let age: Double
    let parts: [Part]
    var years: Double { age + parts.map(\.years).reduce(0, +) }
    /// Negative when younger than the calendar says.
    var difference: Double { years - age }

    /// Nil when a required measure is missing, or for anyone under 20, where the
    /// typical values start.
    init?(age: Double, sex: BiologicalSex?, averages: [Factor: Double]) {
        guard age >= 20 else { return nil }
        var parts: [Part] = []
        for factor in Factor.allCases {
            guard let value = averages[factor] else {
                if factor.isRequired { return nil }
                continue
            }
            let typical = Self.typical(factor, age: age, sex: sex)
            let isAbsolute = factor == .steps || factor == .exercise
            parts.append(Part(factor: factor, value: value, typical: typical,
                              years: Self.interpolate(Self.curve(factor), at: isAbsolute ? value : value - typical)))
        }
        self.age = age
        self.parts = parts
    }

    // MARK: - Published values

    /// (measure, years added). For fitness, resting heart rate and HRV the measure
    /// is the distance from what is typical at that age.
    private static func curve(_ factor: Factor) -> [(Double, Double)] {
        switch factor {
        case .fitness: [(-13, 4), (0, 0), (13, -4)]
        case .steps: [(2_000, 4), (6_000, 0), (10_000, -1.1), (13_000, -1.5)]
        case .exercise: [(5, 2), (20, 0), (50, -1.3), (90, -2)]
        case .restingHR: [(-10, -1), (0, 0), (16, 3)]
        case .hrv: [(-9, 2), (0, 0), (20, -1)]
        }
    }

    /// Middle values at 20, 30, … 80 years.
    private static func medians(_ factor: Factor) -> (male: [Double], female: [Double])? {
        switch factor {
        case .fitness: ([40, 37, 34, 32, 30, 28, 26], [30, 29, 28, 27, 26, 25, 24])
        case .restingHR: ([64, 64, 65, 64, 62, 59, 58], [69, 68, 68, 67, 64, 63, 61])
        case .hrv: ([52, 44, 36, 31, 28, 27, 28], [44, 39, 34, 30, 27, 25, 24])
        case .steps, .exercise: nil
        }
    }

    private static func typical(_ factor: Factor, age: Double, sex: BiologicalSex?) -> Double {
        guard let medians = medians(factor) else { return factor == .steps ? 6_000 : 20 }
        func at(_ values: [Double]) -> Double {
            interpolate(values.enumerated().map { (20 + 10 * Double($0.offset), $0.element) }, at: age)
        }
        switch sex {
        case .male: return at(medians.male)
        case .female: return at(medians.female)
        case nil: return (at(medians.male) + at(medians.female)) / 2
        }
    }

    /// Straight lines between the points, flat outside them.
    static func interpolate(_ points: [(Double, Double)], at x: Double) -> Double {
        guard let first = points.first, let last = points.last else { return 0 }
        if x <= first.0 { return first.1 }
        for (a, b) in zip(points, points.dropFirst()) where x <= b.0 {
            return a.1 + (b.1 - a.1) * (x - a.0) / (b.0 - a.0)
        }
        return last.1
    }
}
