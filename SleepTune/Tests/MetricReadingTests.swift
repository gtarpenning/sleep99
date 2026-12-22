import XCTest
@testable import SleepTune

final class MetricReadingTests: XCTestCase {
    private func tone(_ metric: HomeMetric, _ value: Double) -> MetricReading.Tone {
        MetricReading.tone(of: value, metric: metric, usual: UsualRange((1...21).map(Double.init), step: 1))
    }

    func testToneFollowsWhatIsBetter() {
        XCTAssertEqual(tone(.hrv, 30), .good)
        XCTAssertEqual(tone(.hrv, 1), .bad)
        XCTAssertEqual(tone(.lowestHR, 30), .bad)
        XCTAssertEqual(tone(.lowestHR, 1), .good)
        XCTAssertEqual(tone(.bedtime, 30), .bad)
        XCTAssertEqual(tone(.hrv, 11), .usual)
    }

    func testAQuietDayIsNotAWarning() {
        XCTAssertEqual(tone(.steps, 1), .usual)
        XCTAssertEqual(tone(.exercise, 30), .good)
        XCTAssertEqual(tone(.peakHR, 30), .usual)
    }

    func testWithoutAUsualRangeNothingIsUnusual() {
        XCTAssertEqual(MetricReading.tone(of: 500, metric: .lowestHR, usual: nil), .usual)
    }

    func testText() {
        XCTAssertEqual(HomeMetric.asleep.text(6.52), "6h 31m")
        XCTAssertEqual(HomeMetric.deep.text(43), "43 min")
        XCTAssertEqual(HomeMetric.rem.text(115), "1h 55m")
        XCTAssertEqual(HomeMetric.deep.text(59.7), "1h 0m")
        XCTAssertEqual(HomeMetric.breathing.text(15.28), "15.3 /min")
        XCTAssertEqual(HomeMetric.efficiency.text(96.9), "97%")
        XCTAssertEqual(HomeMetric.steps.shortText(8_420), "8.4k")
        XCTAssertEqual(HomeMetric.steps.shortText(640), "640")
        XCTAssertEqual(HomeMetric.peakHR.shortText(158), "158")
    }

    func testClockTimes() {
        XCTAssertTrue(HomeMetric.bedtime.text(11.3).contains("11:18"))
        XCTAssertTrue(HomeMetric.bedtime.text(13.5).contains("1:30"))
        let asleep = DateInterval(start: Calendar.current.startOfDay(for: Date()), duration: 8 * 3600)
        XCTAssertTrue(HomeMetric.lowestAt.text(0.25, asleep: asleep).contains("2:00"))
        XCTAssertEqual(HomeMetric.lowestAt.text(0.25), "25% in")
    }

    /// Every scored metric has a row, or points would go missing without a word.
    func testEveryScoredMetricIsListed() {
        for category in [SleepIndicatorCategory.sleepArchitecture, .recovery] {
            let listed = Set(HomeMetric.all(in: category).map(\.rawValue))
            XCTAssertEqual(Set(MetricRegistry.all.filter { $0.category == category }.map(\.name)).subtracting(listed), [])
        }
    }
}
