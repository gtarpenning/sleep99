import XCTest
@testable import SleepTune

final class NightSummaryTests: XCTestCase {
    private let today = Calendar.current.startOfDay(for: Date())

    private func night(steps: Double? = nil, metrics: [String: Double] = [:], flag: Bool? = nil) -> NightSummary {
        NightSummary(night: today, score: 70, sleepScore: 70, recoveryScore: 70, metrics: metrics,
                     steps: steps, dayType: .weekday, alcoholFlag: flag)
    }

    private func activity(steps: Double?, floors: Double?) -> DailyActivitySnapshot {
        DailyActivitySnapshot(date: today, steps: steps, activeCalories: nil, exerciseMinutes: nil, standMinutes: nil,
                              floorsClimbed: floors, peakHR: nil, vo2Max: nil, workouts: [])
    }

    func testMedianTopUpReplacesHRAndStressButNotScore() {
        var record = night(metrics: ["Overnight Heart Rate": 64, "HRV": 50, "Sleep Stress": 99])
        record.applyTopUp(medianHR: 55, activity: activity(steps: 9000, floors: 100))
        XCTAssertEqual(record.avgHR, 55)
        XCTAssertEqual(record.metrics["Sleep Stress"], SleepStress.compute(hr: 55, hrv: 50))
        XCTAssertEqual(record.flights, 100)
        XCTAssertEqual(record.steps, 9000)
        XCTAssertEqual(record.score, 70)
    }

    func testTopUpWithoutHeartRateKeepsWhatWasStored() {
        var record = night(steps: 4000, metrics: ["Overnight Heart Rate": 64])
        record.applyTopUp(medianHR: nil, activity: activity(steps: 9000, floors: nil))
        XCTAssertEqual(record.avgHR, 64)
        XCTAssertEqual(record.steps, 4000)
    }

    func testFillMissingKeepsNewValuesAndRestoresOldOnes() {
        var fresh = night(metrics: ["HRV": 40])
        fresh.fillMissing(from: night(steps: 5000, metrics: ["HRV": 90, NightSummary.flightsKey: 7], flag: true))
        XCTAssertEqual(fresh.hrv, 40)
        XCTAssertEqual(fresh.flights, 7)
        XCTAssertEqual(fresh.steps, 5000)
        XCTAssertEqual(fresh.alcoholFlag, true)
    }

    func testOvernightSpikesDoNotMoveTheMedian() {
        XCTAssertEqual(TrendMath.median(Array(repeating: 52, count: 50) + [140, 150, 160]), 52)
        XCTAssertEqual(TrendMath.median([1, 2, 3, 10]), 2.5)
        XCTAssertNil(TrendMath.median([]))
    }

    @MainActor
    func testAsleepHoursCountsOverlappingSourcesOnce() {
        func stage(_ stage: SleepStage, _ from: Double, _ to: Double) -> SleepStageSample {
            SleepStageSample(stage: stage, startDate: today.addingTimeInterval(from * 3600),
                             endDate: today.addingTimeInterval(to * 3600))
        }
        let stages = [stage(.inBed, 0, 9), stage(.asleepCore, 1, 4), stage(.asleep, 1, 5),
                      stage(.awake, 5, 6), stage(.asleepREM, 6, 8)]
        XCTAssertEqual(DashboardViewModel.asleepHours(in: stages), 6, accuracy: 0.001)
    }
}
