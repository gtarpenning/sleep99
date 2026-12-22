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
        return HomeNight(date: today, summary: summary, indicators: [], targets: [:], past: nights, activity: nil, asleep: nil)
    }

    func testComparesWithTheUsualScore() {
        let scores = [70, 80, 82, 84, 86, 86, 88, 90, 92, 94, 99].map(Double.init)
        XCTAssertEqual(night(score: 81, past: scores).scoreComparison, "5 under your usual")
        XCTAssertEqual(night(score: 90, past: scores).scoreComparison, "4 over your usual")
        XCTAssertEqual(night(score: 86, past: scores).scoreComparison, "Same as your usual")
        let usual = night(score: 86, past: scores).usualScore
        XCTAssertGreaterThan(usual?.position(of: 97) ?? 0, 1)
        XCTAssertLessThan(usual?.position(of: 60) ?? 1, 0)
    }

    func testTooFewNightsToCompare() {
        XCTAssertNil(night(score: 81, past: [80, 90]).scoreComparison)
        XCTAssertNil(night(score: 81, past: [80, 90]).usualScore)
    }

    /// Every day keeps its place, so a missed night is a hole and not a shorter month.
    func testTrailHasAPlaceForEveryDay() {
        XCTAssertEqual(night(score: 81, past: [80, 0, 90]).trail, Array(repeating: nil, count: 26) + [80, nil, 90, 81])
        XCTAssertEqual(night(score: 0, past: [80, 90]).trail.suffix(3), [80, 90, nil])
        XCTAssertEqual(night(score: 81, past: Array(repeating: 70, count: 30)).trail, Array(repeating: 70, count: 29) + [81])
    }
}
