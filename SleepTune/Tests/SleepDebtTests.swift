import XCTest
@testable import SleepTune

final class SleepDebtTests: XCTestCase {

    private let cal = Calendar.current

    /// hours[0] is the selected night (age 0), hours[1] the night before, etc.
    private func nights(_ hours: [Double], exercise: [Double?]? = nil) -> [SleepDebtNight] {
        let base = cal.startOfDay(for: Date())
        return hours.enumerated().map { i, h in
            SleepDebtNight(
                date: cal.date(byAdding: .day, value: -i, to: base)!,
                hours: h,
                exerciseMinutesPrevDay: exercise?[i] ?? nil
            )
        }
    }

    private func debt(_ hours: [Double], need: Double = 7.5) -> Double {
        SleepDebt.compute(nights: nights(hours), need: need).totalDebt
    }

    // MARK: Step

    func testShortNightAddsItsShortfallAndCarriesTheRest() {
        XCTAssertEqual(SleepDebt.step(debt: 0, delta: 2), 2, accuracy: 1e-9)
        XCTAssertEqual(SleepDebt.step(debt: 4, delta: 2), 4 * SleepDebt.carry + 2, accuracy: 1e-9)
    }

    func testNightAtNeedHalvesWhatIsLeft() {
        XCTAssertEqual(SleepDebt.step(debt: 4, delta: 0), 4 * SleepDebt.carry * 0.5, accuracy: 1e-9)
    }

    func testSurplusRepaysHourForHour() {
        let atNeed = SleepDebt.step(debt: 4, delta: 0)
        XCTAssertEqual(SleepDebt.step(debt: 4, delta: -1), atNeed - 1, accuracy: 1e-9)
        XCTAssertEqual(SleepDebt.step(debt: 4, delta: -5), 0, "never negative")
    }

    func testNearMissClearsDebtProRata() {
        // 15 min short is halfway through the 30 min slack: a quarter of the debt is cleared.
        XCTAssertEqual(SleepDebt.step(debt: 4, delta: 0.25), 4 * SleepDebt.carry * 0.75 + 0.25, accuracy: 1e-9)
        // At the edge of the slack nothing extra is cleared.
        XCTAssertEqual(SleepDebt.step(debt: 4, delta: 0.5), 4 * SleepDebt.carry + 0.5, accuracy: 1e-9)
    }

    // MARK: Compute

    func testZeroDebtWhenAlwaysAtNeed() {
        let s = SleepDebt.compute(nights: nights(Array(repeating: 7.5, count: 14)), need: 7.5)
        XCTAssertEqual(s.totalDebt, 0, accuracy: 1e-9)
        XCTAssertEqual(s.severity, .low)
        XCTAssertEqual(s.trend, .steady)
        XCTAssertEqual(s.ledger.count, 14)
    }

    func testSteadyOneHourShortfallSettlesOnTarget() {
        // 1h short every night converges on 1 / (1 − carry) = the 5h target.
        let expected = SleepDebt.targetDebt * (1 - pow(SleepDebt.carry, 14))
        XCTAssertEqual(debt(Array(repeating: 6.5, count: 14)), expected, accuracy: 1e-9)
        XCTAssertEqual(SleepDebt.targetDebt, 1 / (1 - SleepDebt.carry), accuracy: 1e-9)
    }

    func testSelectedNightCountsInFull() {
        XCTAssertEqual(debt([5.5]), 2, accuracy: 1e-9)
    }

    /// The reported bug: three really good nights in a row must clear a bad week.
    func testThreeGoodNightsClearABadWeek() {
        let badWeek = Array(repeating: 5.5, count: 7)
        let before = debt(badWeek)
        XCTAssertGreaterThan(before, SleepDebt.targetDebt)

        let atNeed = SleepDebt.compute(nights: nights([7.5, 7.5, 7.5] + badWeek), need: 7.5)
        XCTAssertLessThan(atNeed.totalDebt, 0.6)
        XCTAssertEqual(atNeed.severity, .low)
        XCTAssertEqual(atNeed.recoveryStreak, 3)

        // Sleeping an hour past need gets there in two nights.
        XCTAssertEqual(debt([8.5, 8.5] + badWeek), 0, accuracy: 1e-9)
    }

    func testNightsJustUnderNeedStillRecover() {
        // 10 min short of need three nights running should not read as "behind".
        let badWeek = Array(repeating: 5.5, count: 7)
        let nearly = 7.5 - 10.0 / 60
        let s = SleepDebt.compute(nights: nights([nearly, nearly, nearly] + badWeek), need: 7.5)
        XCTAssertLessThan(s.totalDebt, 2)
        XCTAssertEqual(s.severity, .low)
        XCTAssertEqual(s.recoveryStreak, 3)
    }

    func testLongNightRepaysMoreThanNightAtNeed() {
        let bad = [5.5, 5.5, 5.5]
        XCTAssertEqual(debt([7.5] + bad) - debt([9.0] + bad), 1.5, accuracy: 1e-9)
    }

    func testShortNightAfterRecoveryDoesNotBringOldDebtBack() {
        let bad = Array(repeating: 5.5, count: 10)
        let cleared = debt([7.5, 7.5, 7.5] + bad)
        let relapse = debt([5.0, 7.5, 7.5, 7.5] + bad)
        // Only the new 2.5h shortfall is added on top of what was left.
        XCTAssertEqual(relapse, cleared * SleepDebt.carry + 2.5, accuracy: 1e-9)
    }

    func testStreakCountsConsecutiveOnTargetNightsFromSelected() {
        XCTAssertEqual(SleepDebt.compute(nights: nights([7.5, 7.5, 5.5, 7.5]), need: 7.5).recoveryStreak, 2)
        XCTAssertEqual(SleepDebt.compute(nights: nights([5.5, 7.5, 7.5]), need: 7.5).recoveryStreak, 0)
        // 15 min slack: 7.3h against a 7.5h need still counts, 7.0h does not.
        XCTAssertEqual(SleepDebt.compute(nights: nights([7.3, 5.5]), need: 7.5).recoveryStreak, 1)
        XCTAssertEqual(SleepDebt.compute(nights: nights([7.0, 5.5]), need: 7.5).recoveryStreak, 0)
    }

    func testDebtNeverNegative() {
        XCTAssertEqual(debt(Array(repeating: 9.5, count: 14)), 0)
    }

    func testDebtCappedAtTwiceNeed() {
        XCTAssertEqual(debt(Array(repeating: 3.0, count: 14)), 15, accuracy: 1e-9)
    }

    func testSubThreeHourNightsAreTreatedAsMissing() {
        let s = SleepDebt.compute(nights: nights([7.5, 1.0, 5.5]), need: 7.5)
        XCTAssertEqual(s.nightsCounted, 2)
        // 2h → carried over the missing night → halved by the night at need.
        XCTAssertEqual(s.totalDebt, 2 * SleepDebt.carry * SleepDebt.carry * 0.5, accuracy: 1e-9)
        XCTAssertEqual(s.recoveryStreak, 1)
    }

    func testOlderThanFourteenNightsIgnored() {
        let s = SleepDebt.compute(nights: nights(Array(repeating: 7.5, count: 14) + [3.5]), need: 7.5)
        XCTAssertEqual(s.totalDebt, 0, accuracy: 1e-9)
        XCTAssertEqual(s.nightsCounted, 14)
    }

    func testAgeComesFromDatesNotOrder() {
        let base = cal.startOfDay(for: Date())
        let shuffled = [
            SleepDebtNight(date: cal.date(byAdding: .day, value: -3, to: base)!, hours: 7.5),
            SleepDebtNight(date: base, hours: 5.5),
            SleepDebtNight(date: cal.date(byAdding: .day, value: -1, to: base)!, hours: 7.5),
        ]
        let s = SleepDebt.compute(nights: shuffled, need: 7.5)
        XCTAssertEqual(s.totalDebt, 2, accuracy: 1e-9)
        XCTAssertEqual(s.ledger.map(\.hours), [7.5, 7.5, 5.5])
    }

    func testLedgerCarriesRunningBalance() {
        let s = SleepDebt.compute(nights: nights([7.5, 5.5, 5.5]), need: 7.5)
        XCTAssertEqual(s.ledger.map(\.debtAfter)[0], 2, accuracy: 1e-9)
        XCTAssertEqual(s.ledger.map(\.debtAfter)[1], 2 * SleepDebt.carry + 2, accuracy: 1e-9)
        XCTAssertEqual(s.ledger.last?.debtAfter ?? -1, s.totalDebt, accuracy: 1e-9)
    }

    // MARK: Quality adjustment

    func testOrdinaryDeepRemVariationIsNotPenalised() {
        // 10 % under baseline is inside the 15 % deadband.
        let n = SleepDebtNight(date: Date(), hours: 8, deepRemMinutes: 162)
        XCTAssertEqual(SleepDebt.effectiveHours(n, baselineDeepRem: 180), 8, accuracy: 1e-9)
        let noBaseline = SleepDebtNight(date: Date(), hours: 8, deepRemMinutes: 40)
        XCTAssertEqual(SleepDebt.effectiveHours(noBaseline, baselineDeepRem: nil), 8, accuracy: 1e-9)
    }

    func testThinDeepRemTrimsBankedHours() {
        // 25 % under baseline → 10 % past the deadband → 5 % trimmed.
        let n = SleepDebtNight(date: Date(), hours: 8, deepRemMinutes: 135)
        XCTAssertEqual(SleepDebt.effectiveHours(n, baselineDeepRem: 180), 8 * 0.95, accuracy: 1e-9)
    }

    func testQualityNeverRemovesMoreThanTenPercent() {
        let n = SleepDebtNight(date: Date(), hours: 8, deepRemMinutes: 10)
        XCTAssertEqual(SleepDebt.effectiveHours(n, baselineDeepRem: 180), 8 * 0.9, accuracy: 1e-9)
    }

    // MARK: Strain

    func testStrainBonusOnlyAboveFortyFiveMinutesAndCapped() {
        XCTAssertEqual(SleepDebt.strainBonus(exerciseMinutes: nil), 0)
        XCTAssertEqual(SleepDebt.strainBonus(exerciseMinutes: 30), 0)
        XCTAssertEqual(SleepDebt.strainBonus(exerciseMinutes: 105), 0.25, accuracy: 1e-9)
        XCTAssertEqual(SleepDebt.strainBonus(exerciseMinutes: 400), 0.5, accuracy: 1e-9)
    }

    func testHardDayRaisesNeedForThatNight() {
        let s = SleepDebt.compute(nights: nights([7.5], exercise: [105]), need: 7.5)
        XCTAssertEqual(s.ledger.first?.need ?? 0, 7.75, accuracy: 1e-9)
        XCTAssertEqual(s.totalDebt, 0.25, accuracy: 1e-9)
        // 15 min under an adjusted need still counts as on target.
        XCTAssertEqual(s.recoveryStreak, 1)
    }

    // MARK: Need

    func testBaselineNeedFallsBackWithLittleHistory() {
        XCTAssertEqual(SleepDebt.baselineNeed(from: nights([7, 7, 7])), SleepDebt.defaultNeed)
    }

    func testBaselineNeedUsesBestRestedFortnight() {
        // 14 great nights at 8.2h (score 90) followed by 14 bad nights at 6h (score 50).
        // A rolling mean would say ~7.1; the best-rested window says ~8.2.
        let base = cal.startOfDay(for: Date())
        var history: [SleepDebtNight] = []
        for i in 0..<28 {
            let good = i >= 14
            history.append(SleepDebtNight(
                date: cal.date(byAdding: .day, value: -i, to: base)!,
                hours: good ? 8.2 : 6.0, score: good ? 90 : 50
            ))
        }
        XCTAssertEqual(SleepDebt.baselineNeed(from: history), 8.2, accuracy: 0.01)
    }

    func testBaselineNeedIsTheMedianOfTheBestFortnightNotItsLongNights() {
        // Half the best fortnight at 7h, half at 8h: need is the middle, so a
        // typical good night is not booked as a shortfall.
        let base = cal.startOfDay(for: Date())
        let history = (0..<14).map { i in
            SleepDebtNight(date: cal.date(byAdding: .day, value: -i, to: base)!,
                           hours: i.isMultiple(of: 2) ? 7.0 : 8.0, score: 85)
        }
        XCTAssertEqual(SleepDebt.baselineNeed(from: history), 7.5, accuracy: 1e-9)
    }

    func testBaselineNeedIsClamped() {
        XCTAssertEqual(SleepDebt.baselineNeed(from: nights(Array(repeating: 5.0, count: 10))), 6.5)
        XCTAssertEqual(SleepDebt.baselineNeed(from: nights(Array(repeating: 10.0, count: 10))), 9.0)
    }

    // MARK: Trend

    func testTrendWorseningAfterRecentShortNights() {
        let s = SleepDebt.compute(nights: nights([5, 5, 5] + Array(repeating: 7.5, count: 11)), need: 7.5)
        XCTAssertEqual(s.trend, .worsening)
    }

    func testTrendImprovingAfterRecentGoodNights() {
        let s = SleepDebt.compute(nights: nights([7.5, 7.5, 7.5, 5, 5, 5] + Array(repeating: 7.5, count: 8)), need: 7.5)
        XCTAssertEqual(s.trend, .improving)
    }

    // MARK: Formatting

    func testHoursText() {
        XCTAssertEqual(SleepDebt.hoursText(0.2), "0h")
        XCTAssertEqual(SleepDebt.hoursText(2.3), "2.5h")
        XCTAssertEqual(SleepDebt.hoursText(3.0), "3h")
    }
}

final class SleepDebtTextTests: XCTestCase {
    private func summary(_ debts: [Double]) -> SleepDebtSummary {
        let today = Date().startOfDay
        let ledger = debts.enumerated().map { index, debt in
            SleepDebtLedgerEntry(date: Calendar.current.date(byAdding: .day, value: index - debts.count + 1, to: today)!,
                                 need: 8, effectiveHours: 7, hours: 7, debtAfter: debt)
        }
        return SleepDebtSummary(totalDebt: debts.last ?? 0, nightsCounted: debts.count, avgHours: 7, need: 8, trend: .steady, ledger: ledger)
    }

    func testWeekText() {
        XCTAssertEqual(summary([1, 0, 0, 0, 0, 0, 0, 2.5]).weekText, "Up 1.5h this week")
        XCTAssertEqual(summary([4, 0, 0, 0, 0, 0, 0, 2]).weekText, "Down 2h this week")
        XCTAssertEqual(summary([2, 0, 0, 0, 0, 0, 0, 2.1]).weekText, "Same as a week ago")
        XCTAssertEqual(summary([2, 2.1]).weekText, "Over 2 nights")
    }
}
