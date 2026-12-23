import XCTest
@testable import SleepTune

final class HeartForecasterTests: XCTestCase {
    /// Sleeping heart rate of 50, plus a quarter of how far the evening was above 60.
    private func nights(_ count: Int, watch shift: (Int) -> Double = { _ in 0 }) -> [NightSummary] {
        NightFixture.nights(count) { index in
            let evening = Double(index * 7 % 16) - 7.5
            var readings = ForecastReadings()
            readings.low3 = 60 + evening + shift(index)
            readings.hoursAwake = 16
            return readings.metrics(at: .evening).merging(["Overnight Heart Rate": 50 + evening / 2 + shift(index)]) { $1 }
        }
    }

    private func examples(_ nights: [NightSummary], watchStarts: [Date] = []) -> [ForecastNight] {
        ForecastNight.examples(nights, at: .evening, watchStarts: watchStarts)
    }

    private func tonight(_ nights: [NightSummary], low3: Double) throws -> ForecastNight {
        var readings = ForecastReadings()
        readings.low3 = low3
        readings.hoursAwake = 16
        return try XCTUnwrap(ForecastNight.tonight(Date().startOfDay, readings: readings, after: nights, watchStarts: []))
    }

    func testLearnsThatFastEveningsLeadToFastNights() throws {
        let nights = nights(150), forecaster = try XCTUnwrap(HeartForecaster(examples(nights)))
        let hot = forecaster.forecast(try tonight(nights, low3: 67)), calm = forecaster.forecast(try tonight(nights, low3: 53))
        XCTAssertEqual(hot.expected, 53.5, accuracy: 1)
        XCTAssertEqual(calm.expected, 46.5, accuracy: 1)
        XCTAssertGreaterThan(try XCTUnwrap(hot.reasons[.evening]), 2)
        XCTAssertNil(hot.surprise)
    }

    func testReasonsLeadFromUsualToExpected() throws {
        let nights = nights(120), forecast = try XCTUnwrap(HeartForecaster(examples(nights))).forecast(try tonight(nights, low3: 66))
        XCTAssertEqual(forecast.reasons.values.reduce(0, +), forecast.rise, accuracy: 1e-9)
    }

    func testNeedsTwoMonths() {
        XCTAssertNil(HeartForecaster(examples(nights(60))))   // The first five have no usual yet.
        XCTAssertNotNil(HeartForecaster(examples(nights(65))))
    }

    /// Changing what happened later must not change what would have been forecast.
    func testLookingBackDoesNotPeek() throws {
        var nights = nights(140)
        let before = HeartForecaster.lookBack(examples(nights))
        for index in 120..<140 { nights[index].metrics["Overnight Heart Rate"] = 90 }
        let after = HeartForecaster.lookBack(examples(nights)), changed = nights[120].night
        XCTAssertFalse(before.isEmpty)
        for (one, other) in zip(before, after) where one.night <= changed {
            XCTAssertEqual(one.expected, other.expected, accuracy: 1e-9)
        }
        XCTAssertGreaterThan(try XCTUnwrap(after.first { $0.night == changed }?.surprise), 30)
    }

    /// A watch that reads six higher moves "usual" with it, not the night's rise.
    func testANewWatchStartsUsualAgain() throws {
        let nights = nights(100) { $0 >= 80 ? 6 : 0 }
        let found = examples(nights, watchStarts: [nights[80].night])
        XCTAssertFalse(found.contains { $0.night >= nights[80].night && $0.night < nights[85].night })
        XCTAssertEqual(try XCTUnwrap(found.last).usual, 56, accuracy: 1.5)
        XCTAssertTrue(found.allSatisfy { abs($0.rise ?? 0) < 6 })
    }

    func testDelayingMovesOnlyTheHoursAwake() throws {
        let night = try tonight(nights(30), low3: 60), later = night.delayed(byHours: 1.5)
        let changed = zip(night.inputs, later.inputs).enumerated().filter { $1.0 != $1.1 }.map(\.offset)
        XCTAssertEqual(changed.map { ForecastNight.reasons[$0] }, [.awake])
        XCTAssertEqual(night.inputs.count, ForecastNight.reasons.count)
    }
}
