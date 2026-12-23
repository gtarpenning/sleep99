import XCTest
@testable import SleepTune

final class BodyFindingsTests: XCTestCase {
    // MARK: - Body age

    func testTypicalPersonIsTheirOwnAge() throws {
        let age = try XCTUnwrap(BodyAge(age: 40, sex: .male, averages: [.fitness: 34, .steps: 6_000, .exercise: 20, .restingHR: 65, .hrv: 36]))
        XCTAssertEqual(age.years, 40, accuracy: 0.01)
        XCTAssertEqual(age.differenceText, "The same as your age")
    }

    func testYearsAddUpAndStopAtTheirLimit() throws {
        let fit = try XCTUnwrap(BodyAge(age: 40, sex: .male, averages: [.fitness: 80, .steps: 30_000, .exercise: 300, .restingHR: 40, .hrv: 200]))
        XCTAssertEqual(fit.difference, -4 - 1.5 - 2 - 1 - 1, accuracy: 0.01)
        let unfit = try XCTUnwrap(BodyAge(age: 40, sex: .male, averages: [.fitness: 10, .steps: 0, .exercise: 0, .restingHR: 110, .hrv: 5]))
        XCTAssertEqual(unfit.difference, 4 + 4 + 2 + 3 + 2, accuracy: 0.01)
        XCTAssertEqual(unfit.differenceText, "15.0 years older than you are")
    }

    func testBodyAgeNeedsItsMeasures() {
        let all: [BodyAge.Factor: Double] = [.fitness: 40, .steps: 8_000, .exercise: 30, .restingHR: 60]
        XCTAssertNotNil(BodyAge(age: 30, sex: nil, averages: all))   // HRV is a bonus.
        XCTAssertNil(BodyAge(age: 19, sex: nil, averages: all))
        for factor in all.keys { XCTAssertNil(BodyAge(age: 30, sex: nil, averages: all.filter { $0.key != factor })) }
    }

    func testBodyAgeHistoryFromStoredNights() throws {
        let nights = MockSleepData.nightSummaries(count: 120).sorted { $0.night < $1.night }
        let profile = BodyProfile(birthday: Calendar.current.date(byAdding: .year, value: -34, to: Date())!, sex: .female)
        let history = try XCTUnwrap(BodyAgeHistory(profile: profile, nights: nights, restingHR: MockSleepData.restingHeartRates))
        XCTAssertEqual(try XCTUnwrap(history.points.last).value, history.current.years, accuracy: 0.01)
        XCTAssertGreaterThan(history.points.count, 10)
        XCTAssertLessThan(history.points.count, 20)   // Only where there are nights.
        XCTAssertNil(BodyAgeHistory(profile: profile, nights: nights, restingHR: [:]))
    }

    // MARK: - Bedtime

    private func bedtimes(_ hrv: @escaping (Double) -> Double) -> [NightSummary] {
        var rng = SeededRandom(seed: 3)
        return NightFixture.nights(120) { _ in
            let bed = 10 + rng.next() * 3
            return ["Bedtime Consistency": bed, "HRV": hrv(bed) + rng.gaussian() * 6]
        }
    }

    func testFindsTheBestHour() throws {
        let best = try XCTUnwrap(BestBedtime(nights: bedtimes { $0 >= 11 && $0 < 12 ? 70 : 50 }))
        XCTAssertEqual(best.window, 11..<12)
        XCTAssertEqual(best.confidence, .clear)
        XCTAssertEqual(best.gain, 20, accuracy: 4)
        XCTAssertEqual(best.windowText?.replacing("\u{202F}", with: " "), "11 pm–12 am")
        XCTAssertEqual(best.slots.map(\.start), [10, 10.5, 11, 11.5, 12, 12.5])
    }

    func testFindsWhenLaterIsWorse() throws {
        let best = try XCTUnwrap(BestBedtime(nights: bedtimes { $0 < 12 ? 70 : 50 }))
        XCTAssertEqual(best.window?.upperBound, 12)
        XCTAssertTrue(best.isOpenStart)
        XCTAssertEqual(best.windowText?.replacing("\u{202F}", with: " "), "Before 12 am")
        XCTAssertEqual(best.gain, 20, accuracy: 4)
    }

    /// Luck must rarely pass for a finding.
    func testNoiseIsSeldomClear() {
        var clear = 0
        for seed in 1...60 {
            var rng = SeededRandom(seed: UInt64(seed))
            let nights = NightFixture.nights(90) { _ in ["Bedtime Consistency": 10 + rng.next() * 3, "HRV": 50 + rng.gaussian() * 8] }
            if BestBedtime(nights: nights)?.confidence == .clear { clear += 1 }
        }
        XCTAssertLessThanOrEqual(clear, 6)
    }

    func testShuffling() {
        let split = (0..<40).map { $0 < 20 }
        let wave = (0..<40).map { Double($0 % 2) }
        let raised = zip(wave, split).map { $1 ? $0 + 1 : $0 }
        XCTAssertLessThan(ShuffleTest.chance(values: raised, isFirst: split), 0.01)
        XCTAssertGreaterThan(ShuffleTest.chance(values: wave, isFirst: split), 0.5)
        XCTAssertEqual(ShuffleTest.chance(values: [1, 2], isFirst: [true, true]), 1)
    }

    func testNoBestHourInNoise() throws {
        let best = try XCTUnwrap(BestBedtime(nights: bedtimes { _ in 50 }))
        XCTAssertNotEqual(best.confidence, .clear)
        XCTAssertNil(BestBedtime(nights: Array(bedtimes { _ in 50 }.suffix(39))))
    }

    func testDrinksAreLeftOut() throws {
        let nights = bedtimes { _ in 50 }
        let findings = BodyFindings(nights: nights, drinks: Set(nights.prefix(20).map(\.key)), profile: nil, restingHR: [:], workouts: [])
        XCTAssertEqual(findings.bedtime?.nights, 100)
        XCTAssertEqual(findings.bodyAgeLine, "Needs your birthday from Health")
    }

    // MARK: - Regularity

    func testRegularity() throws {
        func index(_ bed: @escaping (Int) -> Double) -> Double? {
            SleepRegularity.index(of: NightFixture.nights(30) { ["Bedtime Consistency": bed($0), WakeTiming.metricName: bed($0) - 4] }, endingOn: Date())
        }
        XCTAssertEqual(try XCTUnwrap(index { _ in 11 }), 100, accuracy: 0.01)
        // An hour later and earlier in turn: two of 24 hours differ.
        XCTAssertEqual(try XCTUnwrap(index { $0.isMultiple(of: 2) ? 11 : 12 }), 100 - 200 * 2 / 24, accuracy: 0.01)
        XCTAssertNil(SleepRegularity.index(of: NightFixture.nights(10) { _ in ["Bedtime Consistency": 11, WakeTiming.metricName: 7] }, endingOn: Date()))
    }

    // MARK: - Workouts

    private func runs(faster: Double) -> (workouts: [WorkoutOutput], nights: [NightSummary]) {
        var rng = SeededRandom(seed: 8)
        var nights = NightFixture.nights(120, endingDaysAgo: 0) { _ in [:] }
        for index in nights.indices { nights[index].recoveryScore = 60 + 35 * rng.next() }
        let workouts = nights.enumerated().filter { $0.offset % 2 == 0 }.map { index, night in
            // Getting fitter all the while, which must not count.
            let speed = (9 + Double(index) / 60) * (1 + (night.recoveryScore >= 77 ? faster : 0) + rng.gaussian() * 0.02)
            return WorkoutOutput(sport: .run, start: night.night.addingTimeInterval(8 * 3600), minutes: 40, kilometers: speed * 40 / 60,
                                 averageHR: nil, power: nil)
        }
        return (workouts, nights)
    }

    func testFasterAfterGoodRecovery() throws {
        let (workouts, nights) = runs(faster: 0.06)
        let found = try XCTUnwrap(WorkoutReadiness(sport: .run, workouts: workouts, nights: nights))
        let headline = try XCTUnwrap(found.headline)
        XCTAssertTrue([.speed, .distance].contains(headline.measure))
        XCTAssertEqual(headline.confidence, .clear)
        XCTAssertEqual(headline.change, 5, accuracy: 2)
        XCTAssertEqual(headline.isGood, true)
        XCTAssertEqual(found.findings.map(\.measure), [.speed, .distance])
    }

    func testNoDifferenceIsSaid() throws {
        let (workouts, nights) = runs(faster: 0)
        let found = try XCTUnwrap(WorkoutReadiness(sport: .run, workouts: workouts, nights: nights))
        XCTAssertNil(found.findings.first { $0.confidence == .clear })
        XCTAssertNil(WorkoutReadiness(sport: .ride, workouts: workouts, nights: nights))
        XCTAssertNil(WorkoutReadiness(sport: .run, workouts: Array(workouts.suffix(19)), nights: nights))
    }

    func testShortWorkoutsAreNotCompared() {
        XCTAssertFalse(WorkoutOutput(sport: .run, start: Date(), minutes: 9, kilometers: 2, averageHR: nil, power: nil).isComparable)
        XCTAssertFalse(WorkoutOutput(sport: .run, start: Date(), minutes: 30, kilometers: 0.4, averageHR: nil, power: nil).isComparable)
    }
}
