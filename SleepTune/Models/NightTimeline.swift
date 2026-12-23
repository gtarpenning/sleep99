import Foundation

/// A night's stages as one clean line: sources that recorded the same minutes
/// twice are merged, and it runs from falling asleep to waking up.
struct NightTimeline: Equatable, Sendable {
    struct Span: Equatable, Sendable {
        let stage: SleepStage
        let start: Date
        let end: Date
        var duration: TimeInterval { end.timeIntervalSince(start) }
    }

    let interval: DateInterval
    let spans: [Span]

    init?(stages: [SleepStageSample]) {
        let asleep = stages.filter(\.stage.isAsleep)
        guard let start = asleep.map(\.startDate).min(), let end = asleep.map(\.endDate).max(), end > start else { return nil }
        let edges = Set(stages.flatMap { [$0.startDate, $0.endDate] } + [start, end])
            .filter { $0 >= start && $0 <= end }.sorted()
        var spans: [Span] = []
        for (from, to) in zip(edges, edges.dropFirst()) {
            let covering = stages.filter { $0.startDate <= from && $0.endDate >= to }
            // The most telling stage wins, and of two such the one that began last.
            guard let best = covering.max(by: { ($0.stage.detail, $0.startDate) < ($1.stage.detail, $1.startDate) }),
                  best.stage != .inBed else { continue }
            if let last = spans.last, last.stage == best.stage, last.end == from {
                spans[spans.count - 1] = Span(stage: last.stage, start: last.start, end: to)
            } else {
                spans.append(Span(stage: best.stage, start: from, end: to))
            }
        }
        interval = DateInterval(start: start, end: end)
        self.spans = spans
    }

    /// Top to bottom. Nights recorded without stages have a single "Asleep" lane.
    var lanes: [SleepStage] {
        spans.contains { $0.stage.detail == 3 } ? [.awake, .asleepREM, .asleepCore, .asleepDeep] : [.awake, .asleep]
    }

    func lane(of stage: SleepStage) -> Int {
        lanes.firstIndex(of: stage) ?? lanes.firstIndex(of: .asleepCore) ?? lanes.count - 1
    }

    func minutes(_ stage: SleepStage) -> Double {
        spans.filter { $0.stage == stage }.map(\.duration).reduce(0, +) / 60
    }

    func stage(at date: Date) -> SleepStage? {
        spans.first { $0.start <= date && date < $0.end }?.stage ?? spans.last.flatMap { $0.end == date ? $0.stage : nil }
    }

    func date(at fraction: Double) -> Date {
        interval.start.addingTimeInterval(interval.duration * fraction)
    }

    /// How far into the night, from 0 to 1.
    func fraction(_ date: Date) -> Double {
        min(max(date.timeIntervalSince(interval.start) / interval.duration, 0), 1)
    }
}

extension SleepStage {
    var isAsleep: Bool { self != .inBed && self != .awake }

    /// How much a stage tells: a real stage beats "asleep", which beats "in bed".
    fileprivate var detail: Int {
        switch self {
        case .asleepCore, .asleepDeep, .asleepREM: 3
        case .asleep: 2
        case .awake: 1
        case .inBed: 0
        }
    }
}
