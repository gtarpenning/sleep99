import XCTest
@testable import SleepTune

final class WakeTimingTests: XCTestCase {

    private let cal = Calendar.current
    private let alarm = 6.0 * 60 + 45   // 6:45

    /// A night `daysAgo` days back waking at `minute` of the day, stored as the metric.
    private func night(_ daysAgo: Int, wake minute: Double?, dayType: DayType = .weekday) -> NightSummary {
        let day = cal.date(byAdding: .day, value: -daysAgo, to: cal.startOfDay(for: Date()))!
        var metrics: [String: Double] = [:]
        if let minute { metrics[WakeTiming.metricName] = minute / 60 }
        return NightSummary(night: day, score: 70, sleepScore: 70, recoveryScore: 70, metrics: metrics, maxHR: nil,
                            steps: nil, activeCalories: nil, exerciseMinutes: nil, peakHR: nil, vo2Max: nil,
                            sleepStart: nil, sleepEnd: nil, dayType: dayType, alcoholFlag: nil)
    }

    // MARK: Alarm inference

    func testClusteredWakeTimesRevealTheAlarm() {
        let wakes = [405.0, 406, 404, 407, 405, 380, 372, 430]
        XCTAssertEqual(WakeTiming.inferAlarm(wakeMinutes: wakes) ?? 0, 405, accuracy: 1.5)
    }

    func testSpreadOutWakeTimesHaveNoAlarm() {
        let wakes = stride(from: 400.0, through: 580, by: 20).map { $0 }   // 10 mornings, 20 min apart
        XCTAssertNil(WakeTiming.inferAlarm(wakeMinutes: wakes))
    }

    func testTooFewMorningsHaveNoAlarm() {
        XCTAssertNil(WakeTiming.inferAlarm(wakeMinutes: [405, 405, 405, 405, 405]))
    }

    func testClusterMustBeAMeaningfulShareOfMornings() {
        // 4 of 20 at the same minute is only 20 %.
        let wakes = Array(repeating: 405.0, count: 4) + (0..<16).map { 290 + Double($0) * 25 }
        XCTAssertNil(WakeTiming.inferAlarm(wakeMinutes: wakes))
    }

    // MARK: Classification

    func testClassifyAgainstAlarm() {
        XCTAssertEqual(WakeTiming.classify(wakeMinute: alarm - 25, alarmMinute: alarm).kind, .beforeAlarm)
        XCTAssertEqual(WakeTiming.classify(wakeMinute: alarm - 25, alarmMinute: alarm).leadMinutes, 25)
        XCTAssertEqual(WakeTiming.classify(wakeMinute: alarm - 4, alarmMinute: alarm).kind, .atAlarm)
        XCTAssertEqual(WakeTiming.classify(wakeMinute: alarm + 2, alarmMinute: alarm).kind, .atAlarm)
        XCTAssertEqual(WakeTiming.classify(wakeMinute: alarm + 15, alarmMinute: alarm).kind, .atAlarm, "snooze")
        XCTAssertEqual(WakeTiming.classify(wakeMinute: alarm + 45, alarmMinute: alarm).kind, .sleptIn)
    }

    // MARK: Evaluate

    func testEvaluateReadsNightAgainstRecentSameDayTypeMornings() {
        let history = (1...10).map { night($0, wake: alarm + Double($0 % 3)) }
        let early = WakeTiming.evaluate(night: night(0, wake: alarm - 30), history: history)
        XCTAssertEqual(early?.kind, .beforeAlarm)
        // The ten mornings sit at 6:45–6:47, so the alarm reads as 6:46.
        XCTAssertEqual(early?.leadMinutes ?? 0, 31, accuracy: 1e-6)
        XCTAssertEqual(WakeTiming.evaluate(night: night(0, wake: alarm + 1), history: history)?.kind, .atAlarm)
    }

    func testEvaluateIgnoresOtherDayTypeAndOldNights() {
        // Weekday alarm mornings say nothing about a weekend wake-up.
        let weekdays = (1...10).map { night($0, wake: alarm) }
        XCTAssertNil(WakeTiming.evaluate(night: night(0, wake: alarm, dayType: .weekend), history: weekdays))
        // Mornings older than the lookback are not evidence either.
        let old = (40...50).map { night($0, wake: alarm) }
        XCTAssertNil(WakeTiming.evaluate(night: night(0, wake: alarm), history: old))
    }

    func testEvaluateNeedsAWakeTime() {
        let history = (1...10).map { night($0, wake: alarm) }
        XCTAssertNil(WakeTiming.evaluate(night: night(0, wake: nil), history: history))
    }

    func testWakeMinutePrefersStoredMetricThenSleepEnd() {
        var n = night(0, wake: nil)
        XCTAssertNil(WakeTiming.wakeMinute(n))
        n.sleepEnd = cal.date(bySettingHour: 7, minute: 30, second: 0, of: n.night)
        XCTAssertEqual(WakeTiming.wakeMinute(n) ?? 0, 450, accuracy: 1e-6)
        n.metrics[WakeTiming.metricName] = 6.5
        XCTAssertEqual(WakeTiming.wakeMinute(n) ?? 0, 390, accuracy: 1e-6)
    }

    // MARK: Annotate

    func testAnnotateAddsLeadOnlyWhereAnAlarmShowsUp() {
        // 20 weekday mornings on the alarm, then one 30 min early (newest).
        let nights = (1...20).map { night($0, wake: alarm) } + [night(0, wake: alarm - 30)]
        let annotated = WakeTiming.annotate(nights)
        XCTAssertEqual(annotated.count, nights.count)
        XCTAssertEqual(annotated.last?.metrics[WakeTiming.leadMetricName] ?? 0, 30, accuracy: 1e-6)
        // The oldest nights have too little history behind them to be read.
        XCTAssertNil(annotated.first?.metrics[WakeTiming.leadMetricName])
        // Once enough mornings exist, an on-alarm night reads as zero lead.
        XCTAssertEqual(annotated[10].metrics[WakeTiming.leadMetricName] ?? -1, 0, accuracy: 1e-6)
    }

    func testMockHistoryShowsItsWeekdayAlarm() {
        let annotated = WakeTiming.annotate(MockSleepData.nightSummaries(count: 90))
        let weekday = annotated.filter { $0.dayType == .weekday }.compactMap { $0.metrics[WakeTiming.leadMetricName] }
        XCTAssertGreaterThan(weekday.count, 40)
        XCTAssertTrue(weekday.contains { $0 >= WakeTiming.earlyMinutes })
        XCTAssertTrue(weekday.contains { abs($0) < 5 })
    }

    // MARK: Formatting

    func testHeadlines() {
        XCTAssertEqual(WakeTiming.headline(for: WakeTiming.classify(wakeMinute: alarm - 25, alarmMinute: alarm)), "25 min early")
        XCTAssertEqual(WakeTiming.headline(for: WakeTiming.classify(wakeMinute: alarm, alarmMinute: alarm)), "At alarm")
        XCTAssertEqual(WakeTiming.headline(for: WakeTiming.classify(wakeMinute: alarm + 70, alarmMinute: alarm)), "Slept in 1h 10m")
    }
}
