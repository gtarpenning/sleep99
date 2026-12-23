import XCTest
@testable import SleepTune

final class ForecastRecordTests: XCTestCase {
    private func nights(_ count: Int, last: Double? = nil) -> [NightSummary] {
        NightFixture.nights(count) { index in
            let evening = Double(index * 7 % 16) - 7.5
            var readings = ForecastReadings()
            readings.low3 = 60 + evening
            let rate = index == count - 1 ? last : nil
            return readings.metrics(at: .bedtime).merging(["Overnight Heart Rate": rate ?? 50 + evening / 2]) { $1 }
        }
    }

    func testLooksBackNinetyDaysAndBeatsGuessing() throws {
        let nights = nights(220), record = ForecastRecord(nights: nights, watchStarts: [])
        XCTAssertEqual(record.forecasts.count, 90)
        XCTAssertNil(record.progress)
        XCTAssertLessThan(record.averageMiss, record.usualMiss)
        XCTAssertEqual(record.closeNights, 90)
        XCTAssertNotNil(record.forecast(for: try XCTUnwrap(nights.last).night))
    }

    /// The number shown for a night mustn't depend on the day it is looked at from.
    func testANightsForecastStaysTheSame() throws {
        let nights = nights(240), night = nights[200].night
        let then = try XCTUnwrap(ForecastRecord(nights: Array(nights[...200]), watchStarts: []).forecast(for: night))
        let later = try XCTUnwrap(ForecastRecord(nights: nights, watchStarts: []).forecast(for: night))
        XCTAssertEqual(then, later)
    }

    func testCountsWhileLearning() throws {
        let start = try XCTUnwrap(ForecastRecord(nights: nights(28), watchStarts: []).progress)
        XCTAssertFalse(start.isWatch)
        XCTAssertEqual(start.nights, 23)   // The first five have no usual yet.
        let long = nights(200), watch = try XCTUnwrap(ForecastRecord(nights: long, watchStarts: [long[198].night]).progress)
        XCTAssertTrue(watch.isWatch)
        XCTAssertEqual(watch.nights, 2)
        XCTAssertNil(ForecastRecord.empty.forecasts.first)
    }

    func testANightFarOverTheForecastIsASurprise() throws {
        let nights = nights(200, last: 62), night = try XCTUnwrap(nights.last).night
        let forecast = try XCTUnwrap(ForecastRecord(nights: nights, watchStarts: []).forecast(for: night))
        XCTAssertTrue(forecast.isSurprisinglyHigh)
        XCTAssertEqual(forecast.surpriseTitle, "Over forecast")
        XCTAssertGreaterThan(try XCTUnwrap(forecast.trackPosition), 1)
    }

    func testShownNumbersAddUp() {
        let night = HeartForecast(night: Date(), usual: 45.4, expected: 49.6, margin: 3, reasons: [:], actual: 55.4)
        XCTAssertEqual(night.outcomeText, "Slept at 55, forecast 50")
        XCTAssertEqual(night.surpriseText, "+5 bpm")
        XCTAssertTrue(night.isHigh)
        let same = HeartForecast(night: Date(), usual: 50, expected: 50.4, margin: 3, reasons: [:], actual: 49.6)
        XCTAssertEqual(same.surpriseTitle, "As forecast")
        XCTAssertEqual(same.surpriseText, "50 bpm")
        XCTAssertEqual(HeartForecast(night: Date(), usual: 50, expected: 50, margin: 3, reasons: [:], actual: 48).surpriseText, "−2 bpm")
    }
}
