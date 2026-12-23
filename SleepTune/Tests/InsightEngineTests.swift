import XCTest
@testable import SleepTune

final class InsightEngineTests: XCTestCase {
    private var rng = SeededRandom(seed: 3)

    /// Consecutive nights ending today, with heart rate and duration as given.
    private func nights(_ count: Int, _ fill: (Int, inout InsightNight) -> Void) -> [InsightNight] {
        let calendar = Calendar.current, today = calendar.startOfDay(for: Date())
        return (0..<count).map { i in
            let date = calendar.date(byAdding: .day, value: i - count + 1, to: today)!
            var night = InsightNight(date: date, isWeekend: DayType.classify(wakeDate: date) == .weekend)
            fill(i, &night)
            return night
        }
    }

    private func days(_ nights: [InsightNight], where did: (Int) -> Bool) -> Set<String> {
        Set(nights.indices.filter(did).map { DayKey.string(for: nights[$0].date) })
    }

    private let drinks = SleepTag(name: "Drinks")

    // MARK: - Estimator

    func testEstimatorRecoversEffectDespiteDriftAndWeekends() throws {
        let data = nights(200) { i, night in
            let did = i % 5 == 0 || (night.isWeekend && i % 2 == 0)
            night.steps = did ? 1 : 0
            night.values[.sleepingHR] = 60 - Double(i) * 0.05 + (night.isWeekend ? 3 : 0) + (did ? 4 : 0) + self.rng.gaussian() * 2
        }
        let effect = try XCTUnwrap(EffectEstimator.estimate(
            values: data.compactMap { $0.values[.sleepingHR] }, did: data.map { $0.steps == 1 },
            weekend: data.map(\.isWeekend), time: data.indices.map(Double.init)))
        XCTAssertEqual(effect.delta, 4, accuracy: 1)
        XCTAssertGreaterThan(effect.strength, 5)
    }

    func testWeekendHabitIsNotCreditedWithTheWeekend() {
        // The tag does nothing; it just falls on most weekends.
        let data = nights(200) { i, night in
            night.values[.sleepingHR] = 55 + (night.isWeekend ? 5 : 0) + self.rng.gaussian() * 2
        }
        let tagged = days(data) { data[$0].isWeekend && $0 % 7 != 0 || $0 % 11 == 0 }
        let report = InsightReport(nights: data, tags: [(drinks, tagged)], rules: AutoTagRules())
        XCTAssertNotEqual(report.entry(for: .tag(drinks))?.confidence, .clear)
    }

    func testWeekendsAreComparedWithWeekdays() throws {
        let data = nights(200) { _, night in
            night.values[.sleepingHR] = 55 + (night.isWeekend ? 5 : 0) + self.rng.gaussian() * 2
            night.values[.hrv] = 50 + self.rng.gaussian() * 5
            night.bedtime = night.isWeekend ? 1 : -1
        }
        let report = InsightReport(nights: data, tags: [], rules: AutoTagRules())
        let insight = try XCTUnwrap(report.entry(for: .weekend)?.headline)
        XCTAssertEqual(insight.metric, .sleepingHR)
        XCTAssertEqual(insight.confidence, .clear)
        XCTAssertEqual(insight.headline, "Higher heart rate on weekends")
        XCTAssertEqual(insight.effect.delta, 5, accuracy: 1)
        XCTAssertFalse(report.entries.contains { $0.behaviour == .weekend })

        let rows = try XCTUnwrap(WeekendComparison(report)).rows
        XCTAssertEqual(rows.map(\.name), ["Asleep by", "Heart rate", "HRV"])
        XCTAssertEqual(rows.map(\.isGood), [nil, false, nil])
        XCTAssertNil(InsightReport(nights: data, tags: [], rules: AutoTagRules(), kind: .weekdays).weekend)
    }

    func testOneKindOfNightOnItsOwn() throws {
        // Drinks only do something on weekdays.
        let data = nights(300) { i, night in
            night.values[.sleepingHR] = 55 + (i % 3 == 0 && !night.isWeekend ? 6 : 0) + self.rng.gaussian() * 2
        }
        let tagged = days(data) { $0 % 3 == 0 }
        func report(_ kind: NightKind) -> InsightReport {
            InsightReport(nights: data, tags: [(drinks, tagged)], rules: AutoTagRules(), kind: kind)
        }
        XCTAssertEqual(report(.weekdays).entry(for: .tag(drinks))?.confidence, .clear)
        XCTAssertNotEqual(report(.weekends).entry(for: .tag(drinks))?.confidence, .clear)
        XCTAssertEqual(report(.weekdays).nights.count + report(.weekends).nights.count, report(.all).nights.count)
        // Friday and Saturday nights end on a Saturday or Sunday.
        XCTAssertEqual(Set(report(.weekends).nights.map { Calendar.current.component(.weekday, from: $0.date) }), [1, 7])
    }

    func testPlaceboTagsAreRarelyClear() {
        var clear = 0
        for _ in 0..<60 {
            let data = nights(120) { _, night in
                for metric in InsightMetric.allCases { night.values[metric] = 50 + self.rng.gaussian() * 5 }
            }
            let picks = data.indices.map { _ in self.rng.next() < 0.3 }
            let found = InsightEngine.insights(for: [("placebo", picks.map(Optional.some))], nights: data)
            if found.contains(where: { $0.confidence == .clear }) { clear += 1 }
        }
        XCTAssertLessThanOrEqual(clear, 6)
    }

    // MARK: - Automatic tags

    func testBigStepDayIsMeasuredAgainstOwnDays() {
        let data = nights(40) { i, night in night.steps = i == 39 ? 9_000 : 5_000 + Double(i % 4) * 1_000 }
        let found = AutoTag.detect(.bigStepDay, in: data)
        XCTAssertNil(found[5], "too little history")
        XCTAssertEqual(found[39], true)
        XCTAssertEqual(found[36], false)
    }

    func testLateWorkoutComparesWorkoutDaysOnly() {
        var data = nights(30) { i, night in
            night.bedtime = -1   // 11 PM
            night.workoutEnd = i == 27 ? -8 : i == 28 ? -3.5 : nil
        }
        data = InsightNight.addingUsualBedtimes(to: data)
        XCTAssertEqual(AutoTag.detect(.lateWorkout, in: data).suffix(3), [false, true, nil])
        XCTAssertEqual(AutoTag.detect(.lateWorkout, in: data, lateWorkoutHours: 2).suffix(3), [false, false, nil])
    }

    func testLateBedtimeCrossesMidnight() {
        var data = nights(30) { i, night in night.bedtime = i == 29 ? 0.25 : -1 }
        data = InsightNight.addingUsualBedtimes(to: data)
        XCTAssertEqual(AutoTag.detect(.lateBedtime, in: data).last, true)
        XCTAssertEqual(AutoTag.detect(.lateBedtime, in: data)[28], false)
    }

    func testRemovedTagCountsAsNotDone() {
        let data = nights(40) { i, night in night.steps = i == 39 ? 12_000 : 5_000 }
        var rules = AutoTagRules()
        rules.removed[.bigStepDay] = [DayKey.string(for: data[39].date)]
        XCTAssertEqual(rules.detect(.bigStepDay, in: data).last, false)
    }

    // MARK: - Report

    private func drinking(_ count: Int, effectFrom start: Int = 0) -> ([InsightNight], Set<String>) {
        let data = nights(count) { i, night in
            night.values[.sleepingHR] = 54 + (i % 4 == 0 && i >= start ? 6 : 0) + self.rng.gaussian() * 1.5
        }
        return (data, days(data) { $0 % 4 == 0 })
    }

    func testStrongEffectIsClearAndOnTop() throws {
        let (data, tagged) = drinking(120)
        let report = InsightReport(nights: data, tags: [(drinks, tagged)], rules: AutoTagRules())
        let headline = try XCTUnwrap(report.top?.headline)
        XCTAssertEqual(headline.behaviour, .tag(drinks))
        XCTAssertEqual(headline.isGood, false)
        XCTAssertEqual(headline.headline, "Higher heart rate after drinks")
    }

    func testClearHasToHoldForTwoWeeks() throws {
        // Clear today, but it can't have been two weeks ago: 8 nights with it are needed.
        let (data, tagged) = drinking(38)
        let now = InsightEngine.insights(for: [("drinks", data.map { tagged.contains(DayKey.string(for: $0.date)) })], nights: data)
        XCTAssertEqual(now.first?.confidence, .clear)
        let report = InsightReport(nights: data, tags: [(drinks, tagged)], rules: AutoTagRules())
        XCTAssertEqual(report.entry(for: .tag(drinks))?.confidence, .early)
        XCTAssertNil(report.top)
    }

    func testNightsBeforeATagExistedDoNotCount() {
        let data = nights(100) { _, night in night.values[.sleepingHR] = 55 }
        let report = InsightReport(nights: data, tags: [(drinks, days(data) { $0 >= 95 })], rules: AutoTagRules())
        XCTAssertEqual(report.entry(for: .tag(drinks))?.nightsMissing, 8)
    }

    func testTwinHabitsAreCalledOut() throws {
        let (data, tagged) = drinking(120)
        let smoke = SleepTag(name: "Smoking")
        let report = InsightReport(nights: data, tags: [(drinks, tagged), (smoke, tagged)], rules: AutoTagRules())
        let insight = try XCTUnwrap(report.entry(for: .tag(drinks))?.headline)
        XCTAssertEqual(report.overlap(of: insight), .init(other: .tag(smoke), shared: 30, total: 30))
    }

    func testObviousResultsStayOffTheTopCard() {
        var data = nights(200) { i, night in
            let late = i % 4 == 0
            night.bedtime = late ? 1 : -1
            night.values[.duration] = 440 - (late ? 90 : 0) + self.rng.gaussian() * 10
        }
        data = InsightNight.addingUsualBedtimes(to: data)
        let report = InsightReport(nights: data, tags: [], rules: AutoTagRules())
        XCTAssertEqual(report.entry(for: .auto(.lateBedtime))?.confidence, .clear)
        XCTAssertNil(report.top)
    }

    // MARK: - Reading stored nights

    func testHistoryFromSummaries() throws {
        let calendar = Calendar.current, today = calendar.startOfDay(for: Date())
        func summary(_ offset: Int, hours: Double, steps: Double) -> NightSummary {
            var night = NightSummary(night: calendar.date(byAdding: .day, value: offset, to: today)!, score: 80, sleepScore: 80,
                                     recoveryScore: 80, metrics: ["Sleep Duration": hours, "Bedtime Consistency": 11], dayType: .weekday)
            night.steps = steps
            return night
        }
        let history = InsightNight.history(from: [summary(0, hours: 7, steps: 100), summary(-1, hours: 8, steps: 50), summary(-2, hours: 0, steps: 1)])
        XCTAssertEqual(history.count, 2)
        XCTAssertEqual(history[0].values[.nextDaySteps], 100, "the next record holds the day this night ended on")
        XCTAssertEqual(history[0].values[.duration], 480)
        XCTAssertEqual(history[0].bedtime, -1)
        XCTAssertNil(history[1].values[.nextDaySteps])
    }

    func testWorkoutEndIsKeptWithTheNightThatFollows() throws {
        let calendar = Calendar.current, night = calendar.startOfDay(for: Date())
        let end = night.addingTimeInterval(-3 * 3600)
        let workout = WorkoutSummary(id: UUID(), activityName: "Run", durationMinutes: 30, activeCalories: nil,
                                     startDate: end.addingTimeInterval(-1800), endDate: end)
        let activity = DailyActivitySnapshot(date: end, steps: nil, activeCalories: nil, exerciseMinutes: nil, standMinutes: nil,
                                             floorsClimbed: nil, peakHR: nil, vo2Max: nil, workouts: [workout])
        let made = NightSummary.make(night: night, indicators: [], summary: nil, activity: activity)
        XCTAssertEqual(made.workoutEnd, -3)

        let ends = HistoryBackfill.lastWorkoutEnds([
            DateInterval(start: end.addingTimeInterval(-9000), duration: 600), DateInterval(start: workout.startDate, end: end),
        ])
        XCTAssertEqual(ends, [DayKey.string(for: night): end])
    }

    @MainActor
    func testRulesSurviveARelaunch() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "InsightEngineTests"))
        defaults.removePersistentDomain(forName: "InsightEngineTests")
        let store = AutoTagStore(defaults: defaults)
        store.setOn(false, for: .lotsOfStairs)
        store.setLateWorkoutHours(9)
        store.setRemoved(true, tag: .bigStepDay, on: Date())
        let reloaded = AutoTagStore(defaults: defaults).rules
        XCTAssertEqual(reloaded, store.rules)
        XCTAssertEqual(reloaded.lateWorkoutHours, 6)
        XCTAssertFalse(reloaded.active.contains(.lotsOfStairs))
        XCTAssertTrue(reloaded.isRemoved(.bigStepDay, on: Date()))
    }

    // MARK: - Wording

    func testChangeText() {
        XCTAssertEqual(InsightMetric.sleepingHR.changeText(4.2), "+4 bpm")
        XCTAssertEqual(InsightMetric.sleepingHR.changeText(-1.66), "−1.7 bpm")
        XCTAssertEqual(InsightMetric.efficiency.changeText(-2.04), "−2%")
        XCTAssertEqual(InsightMetric.duration.changeText(-47.6), "−48 min")
        XCTAssertEqual(InsightMetric.nextDaySteps.changeText(-1_432), "−1,400 steps")
        XCTAssertEqual(InsightMetric.sleepingHR.changeText(-0.02), "0 bpm")
    }
}
