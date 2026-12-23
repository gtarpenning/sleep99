import XCTest
@testable import SleepTune

final class ScoreHistoryTests: XCTestCase {
    /// An imported night has to end up with the score it gets when opened.
    func testRescoringMatchesOpeningTheNight() async throws {
        let nights = Array(MockSleepData.nightSummaries(count: 60).reversed()).sorted { $0.night < $1.night }
        let engine = SleepScoreEngine()
        let store = NightRecordStore(modelContainer: NightRecordStore.makeContainer(inMemory: true))
        try await store.upsert(nights)
        await ScoreHistory.refresh(store, engine: engine)
        let stored = try await store.records(from: .distantPast, to: Date())
        XCTAssertEqual(stored.count, nights.count)
        for index in [0, 5, 31, 59] {
            let past = NightBaseline.past(of: nights[index].night, in: nights)
            XCTAssertLessThanOrEqual(past.count, 30)
            let expected = engine.scores(
                values: HRVMeasure.scored(nights[index].metrics, past: past),
                targets: NightBaseline.targets(NightBaseline.stats(of: past), weekdayOnly: ScoringBaselineSetting.weekdayOnly))
            XCTAssertEqual(stored[index].score, expected.overall)
            XCTAssertEqual(stored[index].recoveryScore, expected.recovery, accuracy: 0.02)
            XCTAssertEqual(stored[index].steps, nights[index].steps)
        }
    }

    func testNightsWithoutSleepStayUnscored() {
        let empty = NightSummary(night: Date().startOfDay, score: 0, sleepScore: 0, recoveryScore: 0, metrics: [:],
                                 dayType: .weekday, alcoholFlag: true)
        XCTAssertEqual(ScoreHistory.rescored([empty], engine: SleepScoreEngine(), weekdayOnly: false), [empty])
    }
}
