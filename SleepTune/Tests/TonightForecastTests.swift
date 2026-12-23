import XCTest
@testable import SleepTune

final class TonightForecastTests: XCTestCase {
    private let calendar = Calendar.current

    /// Asleep at 11 pm every night, awake at 7 am, until `now`.
    private func heart(until now: Date, asleep extra: [DateInterval] = []) -> WakingHeart {
        let today = calendar.startOfDay(for: now)
        var slices: [WakingSlice] = [], asleep = extra
        for back in 0..<32 {
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            asleep.append(DateInterval(start: day - 3600, end: day + 7 * 3600))
            for hour in stride(from: 7.0, to: 23, by: 1.0 / 12) {
                slices.append(WakingSlice(start: day + hour * 3600, heartRate: 60 + (hour * 12).truncatingRemainder(dividingBy: 5), stepsPerMinute: 0))
            }
        }
        return WakingHeart(slices: slices.filter { $0.start < now }, asleep: asleep.filter { $0.end < now }, workouts: [])
    }

    /// Sleeping heart rate goes up by one for every hour awake beyond 16.
    private var nights: [NightSummary] {
        NightFixture.nights(200, endingDaysAgo: 0) { index in
            let late = Double(index * 7 % 9) / 2 - 2
            var readings = ForecastReadings()
            readings.low3 = 60
            readings.hoursAwake = 16 + late
            return readings.metrics(at: .evening).merging(["Overnight Heart Rate": 50 + late]) { $1 }
        }
    }

    private func at(_ hour: Double) -> Date { calendar.startOfDay(for: Date()) + hour * 3600 }

    private func tonight(_ now: Date, asleep: [DateInterval] = []) -> TonightForecast? {
        TonightForecast(night: TonightForecast.night(after: now), heart: heart(until: now, asleep: asleep), nights: nights, watchStarts: [], now: now)
    }

    func testBeginsAtTheUsualBedtimeAndRisesWithLaterOnes() throws {
        let tonight = try XCTUnwrap(tonight(at(20)))
        XCTAssertEqual(tonight.start.bedtime, at(23))
        XCTAssertEqual(tonight.steps.first?.bedtime, at(21))
        let first = try XCTUnwrap(tonight.steps.first).forecast, last = try XCTUnwrap(tonight.steps.last).forecast
        XCTAssertGreaterThan(last.expected, first.expected + 2)
        XCTAssertTrue(tonight.steps.contains(tonight.start))
    }

    func testOnlyHoursAwakeMovesWithTheBedtime() throws {
        let tonight = try XCTUnwrap(tonight(at(20)))
        for step in tonight.steps {
            XCTAssertEqual(step.forecast.reasons.values.reduce(0, +), step.forecast.rise, accuracy: 1e-9)
            for reason in ForecastNight.Reason.allCases where reason != .awake {
                XCTAssertEqual(step.forecast.reasons[reason], tonight.start.forecast.reasons[reason])
            }
        }
    }

    func testShowsOnlyFromFourHoursBeforeBedUntilAsleep() {
        XCTAssertNil(tonight(at(18.5)))
        XCTAssertNotNil(tonight(at(19.25)))
        // After midnight and still up; a nap in the evening doesn't count as the night.
        XCTAssertNotNil(tonight(at(25)))
        XCTAssertNotNil(tonight(at(25), asleep: [DateInterval(start: at(19), end: at(20))]))
        XCTAssertNil(tonight(at(25.75), asleep: [DateInterval(start: at(22), end: at(25.5))]))
        XCTAssertNil(tonight(at(29)))
    }

    func testBedtimesThatHavePassedAreGone() throws {
        let tonight = try XCTUnwrap(tonight(at(23.6)))
        XCTAssertEqual(tonight.steps.first?.bedtime, at(23.75))
        XCTAssertEqual(tonight.start.bedtime, at(23.75))
        XCTAssertGreaterThanOrEqual(tonight.steps.count, 9)
    }

    func testAChoiceLastsOneNight() throws {
        let tonight = try XCTUnwrap(tonight(at(20)))
        XCTAssertEqual(tonight.step(at: at(22.5)).bedtime, at(22.5))
        XCTAssertEqual(tonight.step(at: at(4 + 24)).bedtime, tonight.steps.last?.bedtime)
        XCTAssertEqual(tonight.step(at: at(22.5 - 24)), tonight.start)
        XCTAssertEqual(tonight.step(at: nil), tonight.start)
    }
}
