import XCTest
@testable import SleepTune

final class ScoreBreakdownTests: XCTestCase {
    private let night: [String: Double] = [
        "Sleep Duration": 6.5, "REM Sleep": 115, "Deep Sleep": 85, "Core Sleep": 191, "Bedtime Consistency": 11,
        "Long Awakenings": 0, "Sleep Efficiency": 93, "Overnight Heart Rate": 54, "Lowest Overnight HR": 43,
        "HRV": 50, "Time to Lowest HR": 0.49, "Respiratory Rate": 14, "Blood Oxygen": 97, "Stress Minutes": 45,
    ]

    private func past(_ count: Int = 30, _ change: (Int, inout [String: Double]) -> Void = { _, _ in }) -> [NightSummary] {
        let today = Calendar.current.startOfDay(for: Date())
        return (1...count).reversed().map { offset in
            var metrics = night.mapValues { $0 * (1 + Double(offset % 7 - 3) * 0.02) }
            metrics["Sleep Duration"] = 8 + Double(offset % 5) * 0.1
            change(offset, &metrics)
            return NightSummary(night: Calendar.current.date(byAdding: .day, value: -offset, to: today)!, score: 80,
                                sleepScore: 80, recoveryScore: 80, metrics: metrics, dayType: .weekday)
        }
    }

    private func breakdown(_ category: SleepIndicatorCategory, _ values: [String: Double]? = nil,
                           past: [NightSummary]? = nil) -> ScoreBreakdown {
        let values = values ?? night, past = past ?? self.past()
        let targets = NightBaseline.targets(NightBaseline.stats(of: past), weekdayOnly: false)
        let scores = SleepScoreEngine().scores(values: values, targets: targets)
        return ScoreBreakdown(category: category, score: category == .recovery ? scores.recovery : scores.sleep,
                              values: values, targets: targets, past: past, asleep: nil)
    }

    /// The rows have to explain the score to the point, whatever the night.
    func testPointsLostAddUpToWhatIsMissing() {
        var rng = SeededRandom(seed: 3)
        for _ in 0..<200 {
            let values = night.mapValues { $0 * (1 + rng.gaussian() * 0.15) }
            for category in [SleepIndicatorCategory.sleepArchitecture, .recovery] {
                let result = breakdown(category, values)
                let lost = result.readings.map(\.pointsLost).reduce(0, +)
                // A flawless category is shown as 99, a point nobody lost.
                XCTAssertTrue(lost == 100 - result.score || (result.score == 99 && lost == 0), "\(lost) of \(100 - result.score)")
                XCTAssertTrue(result.readings.allSatisfy { $0.pointsLost <= $0.pointsPossible && $0.pointsLost >= 0 })
            }
        }
    }

    func testNamesWhatCostMost() {
        guard case .mostly(let reading, let total) = breakdown(.sleepArchitecture).cause else { return XCTFail() }
        XCTAssertEqual(reading.metric, .asleep)
        XCTAssertEqual(reading.tone, .bad)
        XCTAssertGreaterThan(total, reading.pointsLost - 1)
        XCTAssertEqual(reading.metric.lossName(isUnusual: true), "Short sleep")
    }

    func testCardShowsFourAndCountsTheRest() {
        let sleep = breakdown(.sleepArchitecture)
        XCTAssertEqual(sleep.cardReadings.map(\.metric), [.asleep, .medianHR, .rem, .bedtime])
        XCTAssertEqual(sleep.hiddenCount, sleep.readings.count - 4)
    }

    func testAReadingThatIsAlwaysZeroStaysOffTheCard() {
        let noStages = night.filter { !["REM Sleep", "Deep Sleep", "Core Sleep"].contains($0.key) }
        XCTAssertEqual(breakdown(.sleepArchitecture, noStages).cardReadings.map(\.metric), [.asleep, .medianHR, .bedtime, .efficiency])
    }

    /// Stress has its own card next to this one.
    func testStressCountsButStaysOffTheRecoveryCard() {
        var values = night
        values["Stress Minutes"] = 240
        let recovery = breakdown(.recovery, values)
        XCTAssertEqual(recovery.cardReadings.map(\.metric), [.lowestHR, .hrv, .lowestAt, .breathing])
        XCTAssertGreaterThan(recovery.readings.first { $0.metric == .stress }?.pointsLost ?? 0, 9)
        XCTAssertEqual(recovery.hiddenBadCount, 0)
        XCTAssertLessThan(recovery.score, breakdown(.recovery).score)
    }

    func testMissingMetricsLeaveNoHoles() {
        var values = night
        values["HRV"] = nil
        let recovery = breakdown(.recovery, values)
        XCTAssertFalse(recovery.readings.contains { $0.metric == .hrv })
        XCTAssertEqual(recovery.cardReadings.count, 4)
    }

    func testOnlyBadHiddenReadingsAreFlagged() {
        var values = night
        values["Deep Sleep"] = 20    // hidden and worse
        values["Core Sleep"] = 400   // hidden and better
        XCTAssertEqual(breakdown(.sleepArchitecture, values).hiddenBadCount, 1)
    }
}
