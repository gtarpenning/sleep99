import XCTest
@testable import SleepTune

final class MetricHistoryTests: XCTestCase {
    private let today = Date().startOfDay
    private lazy var nights: [NightSummary] = (0..<200).reversed().map { offset in
        let date = Calendar.current.date(byAdding: .day, value: -offset, to: today)!
        return NightSummary(night: date, score: 80, sleepScore: 80, recoveryScore: 80,
                            metrics: ["Sleep Duration": 7, "HRV": offset == 0 ? 90 : 50 + Double(offset % 5)],
                            dayType: DayType.classify(wakeDate: date))
    }

    func testRanges() {
        let reading = MetricReading(metric: .hrv, value: 60, text: "60 ms", usual: nil)
        let history = MetricHistory(metric: .hrv, nights: nights, date: today, reading: reading)
        XCTAssertEqual(history.points(.month).count, 30)
        XCTAssertEqual(history.points(.quarter).count, 90)
        // The night on screen is shown as it reads on screen, not as last stored.
        XCTAssertEqual(history.points(.month).last?.value, 60)
        XCTAssertEqual(history.points(.month).last?.tone, .good)
        // 200 nights in weeks, counted back from the last one.
        XCTAssertEqual(history.points(.year).count, 29)
        XCTAssertEqual(history.points(.year).last?.date, today)
        XCTAssertNotNil(history.weekend)
        XCTAssertEqual(history.weekday ?? 0, 52, accuracy: 1)
    }

    func testNoNights() {
        let history = MetricHistory(metric: .hrv, nights: [], date: today, reading: nil)
        XCTAssertTrue(history.points(.year).isEmpty)
        XCTAssertNil(history.usual)
    }
}
