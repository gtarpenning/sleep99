import XCTest
@testable import SleepTune

final class CorrelationEngineTests: XCTestCase {
    private func night(_ i: Int, steps: Double, hrv: Double, vo2: Double? = nil, hr: Double? = nil) -> NightSummary {
        let d = Calendar.current.date(byAdding: .day, value: -i, to: Calendar.current.startOfDay(for: Date()))!
        var m: [String: Double] = ["HRV": hrv]
        if let hr { m["Overnight Heart Rate"] = hr }
        return NightSummary(night: d, score: 70, sleepScore: 70, recoveryScore: 70, metrics: m, maxHR: nil,
                            steps: steps, activeCalories: nil, exerciseMinutes: nil, peakHR: nil, vo2Max: vo2,
                            sleepStart: nil, sleepEnd: nil, dayType: .weekday, alcoholFlag: nil)
    }

    func testDetectsSameNightPositiveCorrelation() {
        let nights = (0..<40).map { i in night(i, steps: Double(i * 300), hrv: 30 + Double(i) * 0.5 + Double(i % 3)) }
        let f = CorrelationEngine.compute(nights: nights)
        let stepsHRV = f.first { $0.x == .steps && $0.y == .hrv }
        XCTAssertNotNil(stepsHRV)
        XCTAssertGreaterThan(stepsHRV!.r, 0.8)
        XCTAssertEqual(stepsHRV!.timing, .sameNight)
        XCTAssertEqual(stepsHRV!.n, 40)
    }

    func testEffectTwoNightsLaterIsNotReportedAsThatNight() {
        // HRV tracks steps from two nights earlier; nothing searches for lags.
        var state: UInt64 = 7
        let steps = (0..<50).map { _ -> Double in
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double((state >> 33) % 10_000)
        }
        let nights = (0..<50).map { i -> NightSummary in
            night(i, steps: steps[i], hrv: 20 + (i + 2 < steps.count ? steps[i + 2] : 5000) / 200)
        }
        XCTAssertNil(CorrelationEngine.compute(nights: nights).first { $0.x == .steps && $0.y == .hrv })
    }

    func testSleepIsComparedWithTheFollowingDaysActivity() throws {
        // Steps stored on record i describe the day before night i, i.e. the day
        // after night i+1. Make steps track the HRV of the *previous* night.
        let hrv = (0..<50).map { i in 30 + Double((i * 7919) % 40) }
        let nights = (0..<50).map { i -> NightSummary in
            night(i, steps: (i + 1 < hrv.count ? hrv[i + 1] : 50) * 200, hrv: hrv[i])
        }
        let nextDay = try XCTUnwrap(CorrelationEngine.finding(x: .hrv, y: .steps, timing: .nextDay, nights: nights))
        XCTAssertGreaterThan(nextDay.r, 0.95)
        XCTAssertTrue(nextDay.headline.hasSuffix("next day"))
        XCTAssertTrue(CorrelationEngine.compute(nights: nights).contains { $0.x == .hrv && $0.y == .steps })
    }

    func testFlightsAreComparedWithThatNight() throws {
        let nights = (0..<40).map { i -> NightSummary in
            var n = night(i, steps: 5000, hrv: 30 + Double(i))
            n.metrics[NightSummary.flightsKey] = Double(i * 3)
            // The same-named indicator covers the day the night ends on.
            n.metrics["Flights Climbed"] = Double(100 - i)
            return n
        }
        let f = try XCTUnwrap(CorrelationEngine.compute(nights: nights).first { $0.x == .flights && $0.y == .hrv })
        XCTAssertGreaterThan(f.r, 0.95)
        XCTAssertEqual(f.timing, .sameNight)
        XCTAssertTrue(f.isFavorable)
        let lowerHR = CorrelationFinding(x: .flights, y: .sleepingHR, timing: .sameNight, r: -0.5, n: 40, pairs: [])
        XCTAssertTrue(lowerHR.isFavorable)
        XCTAssertTrue(f.headline.hasSuffix("that night"))
    }

    func testTooFewNightsYieldsNothing() {
        let nights = (0..<10).map { i in night(i, steps: Double(i), hrv: Double(i)) }
        XCTAssertTrue(CorrelationEngine.compute(nights: nights).isEmpty)
    }

    func testWeakCorrelationsFiltered() {
        let nights = (0..<40).map { i in night(i, steps: Double((i * 37) % 11), hrv: Double((i * 53) % 13)) }
        XCTAssertNil(CorrelationEngine.compute(nights: nights).first { $0.x == .steps && $0.y == .hrv })
    }

    func testFitnessSentenceNeedsBothSlopes() {
        let rising = (0..<40).map { i in night(i, steps: 0, hrv: 40, vo2: 40 + Double(40 - i) * 0.1, hr: 60 - Double(40 - i) * 0.1) }
        let s = CorrelationEngine.fitnessSentence(nights: rising)
        XCTAssertNotNil(s)
        XCTAssertTrue(s!.contains("VO₂ max up"))
        XCTAssertTrue(s!.contains("sleeping HR down"))
        let flat = (0..<40).map { i in night(i, steps: 0, hrv: 40, vo2: 42, hr: 55) }
        XCTAssertNil(CorrelationEngine.fitnessSentence(nights: flat))
    }
}
