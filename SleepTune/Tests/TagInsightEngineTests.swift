import XCTest
@testable import SleepTune

final class TagInsightEngineTests: XCTestCase {
    private let tag = SleepTag(id: UUID(), name: "Drinks")
    private let calendar = Calendar.current

    /// 90 consecutive nights. `steps(day)` is what was walked on each calendar
    /// day; a night's record stores the day before it, as the app does.
    private func nights(
        score: (Int) -> Double = { _ in 75 }, metrics: (Int) -> [String: Double] = { _ in [:] },
        steps: @escaping (Int) -> Double
    ) -> [NightSummary] {
        let start = calendar.date(byAdding: .day, value: -89, to: calendar.startOfDay(for: Date()))!
        return (0..<90).map { i in
            let date = calendar.date(byAdding: .day, value: i, to: start)!
            return NightSummary(night: date, score: score(i), sleepScore: 75, recoveryScore: 75, metrics: metrics(i),
                                steps: steps(i - 1), dayType: DayType.classify(wakeDate: date))
        }
    }

    private func index(of night: NightSummary, in all: [NightSummary]) -> Int { all.firstIndex(of: night)! }
    private func wobble(_ i: Int) -> Double { Double((i * 7919) % 11) * 60 }
    private func isDrinkNight(_ i: Int) -> Bool { i % 5 == 0 }

    func testDrinksShowUpInTheNextDaysSteps() throws {
        // Night i ends on day i, so day i is the day after the drinks.
        let all = nights { day in (self.isDrinkNight(day) ? 4000 : 9000) + self.wobble(day) }
        let insight = try XCTUnwrap(TagInsightEngine.insight(for: tag, nights: all) { isDrinkNight(index(of: $0, in: all)) })
        let steps = try XCTUnwrap(insight.nextDayImpacts?.first { $0.metricName == "Steps" })
        XCTAssertEqual(steps.delta, -5000, accuracy: 400)
        XCTAssertTrue(steps.isHarmful)
    }

    func testActivityBeforeTheDrinksIsNotCreditedToThem() {
        // Low steps on the day leading into the drinks, normal the day after.
        let all = nights { day in (self.isDrinkNight(day + 1) ? 4000 : 9000) + self.wobble(day) }
        let insight = TagInsightEngine.insight(for: tag, nights: all) { isDrinkNight(index(of: $0, in: all)) }
        XCTAssertGreaterThanOrEqual(insight?.nextDayImpacts?.first?.delta ?? 0, 0)
    }

    func testWeekendTagDoesNotJustMeasureTheWeekend() {
        // Drinks on two weekend nights in three; weekends are always lazier.
        let all = nights { day in
            let date = self.calendar.date(byAdding: .day, value: day - 89, to: self.calendar.startOfDay(for: Date()))!
            return (DayType.classify(wakeDate: date) == .weekend ? 4000 : 9000) + self.wobble(day)
        }
        let insight = TagInsightEngine.insight(for: tag, nights: all) { night in
            night.dayType == .weekend && index(of: night, in: all) % 3 != 0
        }
        XCTAssertNil(insight)
    }

    func testThatNightImpactsSkipPartialDayActivity() throws {
        let all = nights(score: { self.isDrinkNight($0) ? 60 : 80 },
                         metrics: { ["Overnight Heart Rate": self.isDrinkNight($0) ? 66 : 55,
                                     "Steps": self.isDrinkNight($0) ? 10 : 5000] },
                         steps: { 8000 + self.wobble($0) })
        let insight = try XCTUnwrap(TagInsightEngine.insight(for: tag, nights: all) { isDrinkNight(index(of: $0, in: all)) })
        XCTAssertEqual(insight.metricImpacts.map(\.metricName), ["Overnight Heart Rate"])
        XCTAssertEqual(insight.metricImpacts.first?.deltaText, "+11.0 bpm")
        XCTAssertEqual(insight.nextDayImpacts?.count, 0)
    }

    func testActiveDaysAreReadAgainstThatNightOnly() throws {
        // Even days are active, and the night that follows (i + 1) scores higher.
        let all = nights(score: { $0.isMultiple(of: 2) ? 65 : 85 }, steps: { ($0.isMultiple(of: 2) ? 12_000 : 4000) + self.wobble($0) })
        let insight = try XCTUnwrap(TagInsightEngine.activityInsight(nights: all))
        XCTAssertGreaterThan(insight.scoreDelta, 15)
        XCTAssertNil(insight.nextDayImpacts)
    }

    func testDifferencesKeepTheirSign() {
        let impact = MetricImpact(metricName: "Sleep Duration", unit: "hr", taggedAvg: 6.5, baselineAvg: 7.25, lowerIsBetter: false)
        XCTAssertEqual(impact.deltaText, "-45m")
        XCTAssertEqual(impact.taggedText, "6h 30m")
    }
}
