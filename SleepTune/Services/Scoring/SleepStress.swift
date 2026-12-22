import Foundation

/// How long the heart beat clearly faster than usual during a night. Counted in
/// slices of five minutes, each by its middle reading, so turning over in bed
/// doesn't count as stress.
struct SleepStress: Equatable, Sendable {
    struct Slice: Equatable, Sendable {
        let start: Date
        /// Beats a minute above the person's usual; negative when below.
        let difference: Double

        var isRaised: Bool { difference >= SleepStress.raisedBy }
    }

    /// Beats above usual that count as raised. An ordinary night passes this for
    /// about half an hour, a rough one for hours.
    static let raisedBy = 5.0
    static let sliceLength: TimeInterval = 5 * 60

    let slices: [Slice]

    var minutes: Double { Double(slices.count(where: \.isRaised)) * Self.sliceLength / 60 }

    /// Nil without readings, or without enough nights to know what is usual.
    init?(heartRate: [SleepChartPoint], usual: Double?) {
        guard let usual, !heartRate.isEmpty else { return nil }
        let bins = Dictionary(grouping: heartRate) { Int($0.date.timeIntervalSinceReferenceDate / Self.sliceLength) }
        slices = bins.keys.sorted().compactMap { bin in
            TrendMath.median((bins[bin] ?? []).map(\.value)).map {
                Slice(start: Date(timeIntervalSinceReferenceDate: Double(bin) * Self.sliceLength), difference: $0 - usual)
            }
        }
    }

    /// The middle of the sleeping heart rates of `past`, from `NightBaseline.past`.
    static func usualHeartRate(_ past: [NightSummary]) -> Double? {
        UsualRange(past.compactMap(\.avgHR), step: 1)?.median
    }
}
