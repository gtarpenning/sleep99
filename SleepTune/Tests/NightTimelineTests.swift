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

    func testReadsTheLineAtAMomentButNotAcrossAGap() throws {
        let interval = DateInterval(start: at(0), end: at(200))
        let rising = stride(from: 0.0, to: 200, by: 1).filter { !(80...120).contains($0) }.map { SleepChartPoint(date: at($0), value: 40 + $0 / 10) }
        let curve = SignalCurve(series: SleepChartSeries(title: "", unit: "", points: rising), interval: interval)
        XCTAssertEqual(try XCTUnwrap(curve.value(at: 0.25)), 45, accuracy: 0.3)
        XCTAssertNil(curve.value(at: 0.5))
        XCTAssertNotNil(curve.value(at: 0))
        XCTAssertNotNil(curve.value(at: 1))
        XCTAssertNil(SignalCurve(series: nil, interval: interval).value(at: 0.5))
        // Exactly the reading that is named, where it is named.
        let lowest = try XCTUnwrap(curve.lowest)
        XCTAssertEqual(curve.value(at: lowest.fraction, through: lowest), lowest.value)
    }

    func testAverageIsTheOneTheAppShowsAndIsAlwaysInRange() throws {
        let interval = DateInterval(start: at(0), end: at(100))
        let points = stride(from: 0.0, to: 100, by: 1).map { SleepChartPoint(date: at($0), value: $0 < 10 ? 90 : 50) }
        let series = SleepChartSeries(title: "", unit: "", points: points)
        XCTAssertEqual(NightLine(.breathing, series: series, in: interval, average: nil)?.average, 50)
        let line = try XCTUnwrap(NightLine(.breathing, series: series, in: interval, average: 44))
        XCTAssertEqual(line.range.lowerBound, 44)
        XCTAssertNil(NightLine(.hrv, series: SleepChartSeries(title: "", unit: "", points: [points[0]]), in: interval, average: 50))
    }

    func testStageAtAMoment() throws {
        let night = try XCTUnwrap(NightTimeline(stages: [sample(.asleepCore, 0, 40), sample(.asleepDeep, 40, 90)]))
        XCTAssertEqual(night.stage(at: at(39)), .asleepCore)
        XCTAssertEqual(night.stage(at: at(40)), .asleepDeep)
        XCTAssertEqual(night.stage(at: night.date(at: 1)), .asleepDeep)
    }

    func testLabelKeepsClearOfTheCurveAndOtherLabels() {
        let size = CGSize(width: 300, height: 100), label = CGSize(width: 40, height: 14)
        func spot(_ curve: [CGPoint], _ taken: CGRect? = nil, y: Double = 50) -> CGRect {
            LabelSpot.quietest(for: label, at: y, in: size, avoiding: curve, and: taken)
        }
        XCTAssertGreaterThan(spot([]).minX, 200)
        XCTAssertGreaterThan(spot([CGPoint(x: 280, y: 40)]).minY, 50)
        XCTAssertLessThan(spot([CGPoint(x: 280, y: 40), CGPoint(x: 280, y: 60)]).minX, 100)
        XCTAssertLessThan(spot([], CGRect(x: 240, y: 20, width: 60, height: 60)).minX, 100)
        XCTAssertGreaterThan(spot([], y: 5).minY, 5)
    }

    func testImpactRunsFromNothingToFull() {
        XCTAssertEqual(ImpactScale.share(0), 0)
        XCTAssertEqual(ImpactScale.share(6), 0.5)
        XCTAssertEqual(ImpactScale.share(40), 1)
    }
}
