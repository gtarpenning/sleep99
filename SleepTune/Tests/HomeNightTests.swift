import XCTest
@testable import SleepTune

final class HomeNightTests: XCTestCase {
    private func night(score: Double, past: [Double]) -> HomeNight {
        let today = Date().startOfDay
        let nights = past.enumerated().map { index, score in
            NightSummary(night: Calendar.current.date(byAdding: .day, value: index - past.count, to: today)!, score: score,
                         sleepScore: 0, recoveryScore: 0, metrics: ["Sleep Duration": 7], dayType: .weekday)
        }
        let summary = SleepScoreSummary(date: today, score: score, trend: 0, sleepScore: 80, recoveryScore: 80,
                                        confidence: 1, primarySource: .appleWatch)
        return HomeNight(summary: summary, indicators: [], targets: [:], past: nights, activity: nil, asleep: nil)
    }

    func testComparesWithTheUsualScore() {
        let scores = [70, 80, 82, 84, 86, 86, 88, 90, 92, 94, 99].map(Double.init)
        XCTAssertEqual(night(score: 81, past: scores).scoreComparison, "5 under your usual")
        XCTAssertEqual(night(score: 90, past: scores).scoreComparison, "4 over your usual")
        XCTAssertEqual(night(score: 86, past: scores).scoreComparison, "Same as your usual")
        XCTAssertEqual(night(score: 81, past: scores).trail, [86, 88, 90, 92, 94, 99, 81])
    }

    func testTooFewNightsToCompare() {
        XCTAssertEqual(night(score: 81, past: [80, 90]).scoreComparison, "Your trends")
        XCTAssertEqual(night(score: 0, past: [80, 90]).trail, [80, 90])
    }

    func testWakeWithoutAnAlarm() {
        let today = Date().startOfDay
        let past = (1...8).map { offset in
            NightSummary(night: Calendar.current.date(byAdding: .day, value: -offset, to: today)!, score: 80, sleepScore: 80,
                         recoveryScore: 80, metrics: [WakeTiming.metricName: 8 + Double(offset % 3) * 0.5], dayType: .weekday)
        }
        func detail(_ minute: Double) -> String? { WakeSummary(minute: minute, timing: nil, past: past, dayType: .weekday)?.detail }
        XCTAssertEqual(detail(8.5 * 60), "About your usual")
        XCTAssertEqual(detail(9.5 * 60), "1h 0m later than usual")
        XCTAssertEqual(detail(8 * 60), "30 min earlier than usual")
        XCTAssertNil(WakeSummary(minute: nil, timing: nil, past: past, dayType: .weekday))
        XCTAssertEqual(WakeSummary(minute: 480, timing: nil, past: [], dayType: .weekday)?.detail, "This morning")
    }
}
