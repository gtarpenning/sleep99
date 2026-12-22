import XCTest
@testable import SleepTune

final class NightTimelineTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }
    private func sample(_ stage: SleepStage, _ from: Double, _ to: Double) -> SleepStageSample {
        SleepStageSample(stage: stage, startDate: at(from), endDate: at(to))
    }

    func testRunsFromFallingAsleepToWakingUp() throws {
        let night = try XCTUnwrap(NightTimeline(stages: [
            sample(.inBed, -30, 100), sample(.awake, -10, 0), sample(.asleepCore, 0, 40), sample(.asleepDeep, 40, 90), sample(.awake, 90, 95),
        ]))
        XCTAssertEqual(night.interval, DateInterval(start: at(0), end: at(90)))
        XCTAssertEqual(night.spans.map(\.stage), [.asleepCore, .asleepDeep])
        XCTAssertEqual(night.fraction(at(45)), 0.5)
        XCTAssertEqual(night.fraction(at(200)), 1)
    }

    func testSourcesThatOverlapAreMerged() throws {
        let night = try XCTUnwrap(NightTimeline(stages: [
            sample(.asleep, 0, 100), sample(.asleepCore, 0, 50), sample(.asleepREM, 40, 70), sample(.asleepCore, 0, 50), sample(.awake, 60, 80),
        ]))
        XCTAssertEqual(night.spans.map(\.stage), [.asleepCore, .asleepREM, .asleep])
        XCTAssertEqual(night.minutes(.asleepCore), 40)
        XCTAssertEqual(night.spans.map(\.duration).reduce(0, +), 100 * 60)
    }

    func testNightWithoutStagesHasOneLane() {
        XCTAssertEqual(NightTimeline(stages: [sample(.asleep, 0, 400)])?.lanes, [.awake, .asleep])
        XCTAssertNil(NightTimeline(stages: [sample(.inBed, 0, 400)]))
    }

    func testCurveIgnoresASpikeAndDoesNotJoinAcrossGaps() {
        let interval = DateInterval(start: at(0), end: at(100))
        let steady = stride(from: 0.0, to: 100, by: 1).filter { !(40...60).contains($0) }
            .map { SleepChartPoint(date: at($0), value: $0 == 20 ? 150 : 50) }
        let curve = SignalCurve(series: SleepChartSeries(title: "", unit: "", points: steady), interval: interval)
        XCTAssertEqual(curve.range(), 50...50)
        XCTAssertFalse(curve.points.contains { (0.46...0.59).contains($0.fraction) })
        XCTAssertTrue(SignalCurve(series: nil, interval: interval).points.isEmpty)
        // The line is drawn through the reading that is named, spike or not.
        let through = curve.points(through: curve.highest)
        XCTAssertEqual(through.count, curve.points.count)
        XCTAssertEqual(through.map(\.value).max(), 150)
        XCTAssertEqual(curve.points(through: nil), curve.points)
    }
}
