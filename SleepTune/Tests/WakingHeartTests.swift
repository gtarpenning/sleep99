import XCTest
@testable import SleepTune

final class WakingHeartTests: XCTestCase {
    private let calendar = Calendar.current
    private let night = Date().startOfDay

    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: night) ?? night }

    /// 7 am to midnight for the 30 days before `night`: 60 at rest, a daily rhythm, and `rise` per 100 steps a minute.
    private func slices(rise: Double = 40, evening: Double = 0) -> [WakingSlice] {
        (-30..<0).flatMap { offset in
            (84..<288).map { index in
                let hour = Double(index) / 12, steps = Double((index * 7 + offset * offset) % 12 * 10)
                let extra = offset == -1 && hour >= 18 ? evening : 0
                return WakingSlice(start: day(offset) + hour * 3600,
                                   heartRate: 60 + 4 * sin(hour / 24 * 2 * .pi) + rise * steps / 100 + extra, stepsPerMinute: steps)
            }
        }
    }

    private var sleeps: [DateInterval] { (-30...0).map { DateInterval(start: day($0), duration: 7 * 3600) } }

    /// Steps and time of day are taken out, so only the extra is left.
    func testEveningIsWhatStepsAndTheHourDoNotExplain() throws {
        let heart = WakingHeart(slices: slices(evening: 9), asleep: sleeps, workouts: [])
        let evening = try XCTUnwrap(heart.evening(before: night))
        XCTAssertEqual(evening.difference, 9, accuracy: 0.1)
        XCTAssertEqual(evening.points.first?.start, calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day(-1)))
        XCTAssertEqual(evening.points.count, 60)   // 6 to 11 pm: the hour before sleep is left out.
    }

    func testAFewWildReadingsDoNotBendIt() throws {
        var wild = slices()
        for index in stride(from: 0, to: wild.count, by: 40) {
            wild[index] = WakingSlice(start: wild[index].start, heartRate: 170, stepsPerMinute: 0)
        }
        let evening = try XCTUnwrap(WakingHeart(slices: wild, asleep: sleeps, workouts: []).evening(before: night))
        XCTAssertEqual(evening.difference, 0, accuracy: 0.5)
    }

    /// An evening workout and the hour after it say nothing about the evening.
    func testWorkoutsAreLeftOut() throws {
        let six = try XCTUnwrap(calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day(-1)))
        let run = DateInterval(start: six + 1800, duration: 3600)
        let heart = WakingHeart(slices: slices(), asleep: sleeps, workouts: [run])
        let evening = try XCTUnwrap(heart.evening(before: night))
        XCTAssertFalse(evening.points.contains { $0.start >= run.start - 300 && $0.start <= run.end + 3600 })
        XCTAssertTrue(evening.points.contains { $0.start < run.start - 300 })
    }

    func testStillAwakeItGoesUpToNow() throws {
        let nine = try XCTUnwrap(calendar.date(bySettingHour: 21, minute: 0, second: 0, of: day(-1)))
        let heart = WakingHeart(slices: slices(evening: 12).filter { $0.start < nine }, asleep: sleeps.dropLast(), workouts: [])
        XCTAssertEqual(try XCTUnwrap(heart.evening(before: night, now: nine)).points.count, 36)
        // Half an hour is too little to say anything, and a night without the watch has no end.
        XCTAssertNil(heart.evening(before: night, now: nine - 2.5 * 3600))
        XCTAssertNil(heart.evening(before: night, now: night + 86_400))
    }

    /// A new watch that reads 6 higher must not make its first weeks look hot.
    func testDoesNotCompareAcrossWatches() throws {
        let change = day(-15)
        let mixed = slices().map { WakingSlice(start: $0.start, heartRate: $0.heartRate + ($0.start >= change ? 6 : 0), stepsPerMinute: $0.stepsPerMinute) }
        let evening = WakingHeart(slices: mixed, asleep: sleeps, workouts: [], watchStarts: [change]).evening(before: night)
        XCTAssertEqual(try XCTUnwrap(evening).difference, 0, accuracy: 0.01)
        XCTAssertNil(WakingHeart(slices: mixed, asleep: sleeps, workouts: [], watchStarts: [day(-5)]).evening(before: night))
    }

    func testNeedsHistoryAndSteps() {
        XCTAssertNil(WakingHeart(slices: slices().suffix(1_000), asleep: sleeps, workouts: []).evening(before: night))
        let still = slices().map { WakingSlice(start: $0.start, heartRate: $0.heartRate, stepsPerMinute: 0) }
        XCTAssertNil(WakingHeart(slices: still, asleep: sleeps, workouts: []).evening(before: night))
    }

    /// What is known three hours before midnight ends at 9 pm; workouts count, since the heart is what it is.
    func testReadingsStopAtTheirMoment() throws {
        let nine = day(0) - 3 * 3600
        var slices = slices(rise: 0).map { WakingSlice(start: $0.start, heartRate: 70, stepsPerMinute: $0.stepsPerMinute) }
        for index in slices.indices where slices[index].start >= nine { slices[index] = WakingSlice(start: slices[index].start, heartRate: 50, stepsPerMinute: 0) }
        let heart = WakingHeart(slices: slices, asleep: sleeps, workouts: [DateInterval(start: nine - 3600, end: nine)])
        let evening = try XCTUnwrap(heart.readings(before: night, at: .evening)), bedtime = try XCTUnwrap(heart.readings(before: night, at: .bedtime))
        XCTAssertEqual(evening.lastHour, 70)
        XCTAssertEqual(evening.low6, 70)
        XCTAssertEqual(bedtime.low3, 50)
        XCTAssertEqual(bedtime.hoursAwake ?? 0, 17, accuracy: 1.1)   // An hour of play for the clock change.
        XCTAssertNotNil(evening.riseAfternoon)
    }

    func testUsualBedtimeIsThatOfSimilarDays() throws {
        let asleep = (-28..<0).map { offset in
            let isWeekend = DayType.classify(wakeDate: day(offset)) == .weekend
            return DateInterval(start: day(offset) + (isWeekend ? 1.5 : -0.5) * 3600, duration: 7 * 3600)
        }
        let heart = WakingHeart(slices: slices(), asleep: asleep, workouts: [])
        let isWeekend = DayType.classify(wakeDate: night) == .weekend
        XCTAssertEqual(heart.usualBedtime(before: night), night + (isWeekend ? 1.5 : -0.5) * 3600)
        XCTAssertNil(WakingHeart(slices: slices(), asleep: [], workouts: []).usualBedtime(before: night))
    }
}
