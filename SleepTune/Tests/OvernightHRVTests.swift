import XCTest
@testable import SleepTune

final class OvernightHRVTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func readings(hours: Double, _ value: (Double) -> Double) -> [SleepChartPoint] {
        stride(from: 0, to: hours, by: 1.0 / 12).map { SleepChartPoint(date: start + $0 * 3600, value: value($0)) }
    }

    func testMiddleOfTheNightAndItsTwoEnds() throws {
        let night = DateInterval(start: start, duration: 8 * 3600)
        let hrv = try XCTUnwrap(OvernightHRV(readings: readings(hours: 8) { 60 + 5 * $0 }, asleep: night))
        XCTAssertEqual(hrv.typical, 80, accuracy: 0.5)
        XCTAssertEqual(try XCTUnwrap(hrv.early), 67.5, accuracy: 0.5)
        XCTAssertEqual(try XCTUnwrap(hrv.late), 92.5, accuracy: 0.5)
        XCTAssertEqual(hrv.metrics.count, 3)
    }

    func testIrregularBeatsDoNotMoveIt() throws {
        let night = DateInterval(start: start, duration: 8 * 3600)
        let hrv = try XCTUnwrap(OvernightHRV(readings: readings(hours: 8) { $0.truncatingRemainder(dividingBy: 1) < 0.1 ? 400 : 60 }, asleep: night))
        XCTAssertEqual(hrv.typical, 60)
    }

    func testAFewSpotChecksAreNotANight() {
        let night = DateInterval(start: start, duration: 8 * 3600)
        XCTAssertNil(OvernightHRV(readings: Array(readings(hours: 8) { _ in 60 }.prefix(11)), asleep: night))
        // Plenty of readings, but by day.
        XCTAssertNil(OvernightHRV(readings: readings(hours: 8) { _ in 60 }, asleep: DateInterval(start: start + 86_400, duration: 3600)))
    }

    func testShortNightHasNoEnds() throws {
        let hrv = try XCTUnwrap(OvernightHRV(readings: readings(hours: 5) { _ in 60 }, asleep: DateInterval(start: start, duration: 5 * 3600)))
        XCTAssertNil(hrv.early)
        XCTAssertNil(hrv.late)
    }

    // MARK: - Which kind counts

    func testSwitchesOnceThereIsABaselineForIt() {
        let values = ["HRV": 45.0, "Overnight HRV": 70, "Peak HRV": 90]
        let new = NightFixture.nights(9) { _ in ["HRV": 45, "Overnight HRV": 70] }
        XCTAssertEqual(HRVMeasure.key(for: values, past: new), "HRV")
        XCTAssertEqual(HRVMeasure.scored(values, past: new), ["HRV": 45, "Peak HRV": 90])
        let known = NightFixture.nights(10) { _ in ["HRV": 45, "Overnight HRV": 70] }
        XCTAssertEqual(HRVMeasure.scored(values, past: known), ["Overnight HRV": 70])
        XCTAssertEqual(HRVMeasure.shown(values, past: known), ["Overnight HRV": 70, "Peak HRV": 90])
        // A night without it falls back.
        XCTAssertEqual(HRVMeasure.key(for: ["HRV": 45], past: known), "HRV")
        XCTAssertEqual(HRVMeasure.key(for: ["Overnight HRV": 45], past: []), "Overnight HRV")
    }

    /// The new kind reads higher, so it must never be scored against the old kind.
    /// Ten percent under target costs as much either way.
    func testScoresTheSameWithEitherKind() {
        let engine = SleepScoreEngine()
        func recovery(_ metrics: [String: Double], past: [NightSummary]) -> Double {
            engine.scores(values: HRVMeasure.scored(metrics, past: past),
                          targets: NightBaseline.targets(NightBaseline.stats(of: past), weekdayOnly: false)).recovery
        }
        let old = NightFixture.nights(30) { ["Lowest Overnight HR": 50, "HRV": 40 + Double($0 % 5), "Peak HRV": 60 + 1.5 * Double($0 % 5)] }
        let new = NightFixture.nights(30) { ["Lowest Overnight HR": 50, "HRV": 40 + Double($0 % 5), "Overnight HRV": 80 + 2 * Double($0 % 5)] }
        XCTAssertEqual(recovery(["Lowest Overnight HR": 50, "HRV": 38.7, "Peak HRV": 58.05], past: old),
                       recovery(["Lowest Overnight HR": 50, "HRV": 38.7, "Overnight HRV": 77.4], past: new), accuracy: 0.5)
    }

    // MARK: - Steadiness

    func testSteadiness() throws {
        let nights = NightFixture.nights(7) { ["Overnight HRV": $0.isMultiple(of: 2) ? 90 : 110] }
        let last = try XCTUnwrap(nights.last)
        XCTAssertEqual(try XCTUnwrap(HRVSteadiness.value(on: last.night, in: nights)), 10.8, accuracy: 0.1)
        XCTAssertNil(HRVSteadiness.value(on: last.night, in: nights.suffix(4)))
        XCTAssertNil(HRVSteadiness.value(on: last.night, in: NightFixture.nights(7) { _ in ["HRV": 50] }))
    }

    func testSteadinessIsAddedToStoredNightsAndTakenOff() async throws {
        let store = NightRecordStore(modelContainer: NightRecordStore.makeContainer(inMemory: true))
        try await store.upsert(NightFixture.nights(10) { ["Overnight HRV": 90 + Double($0)] })
        try await HRVSteadiness.fill(store)
        func filled() async throws -> Int {
            try await store.records(from: .distantPast, to: Date()).count { $0.metrics[HRVSteadiness.metricName] != nil }
        }
        let after = try await filled()
        XCTAssertEqual(after, 6)   // From the fifth night on.
        try await HRVSteadiness.clear(store)
        let cleared = try await filled()
        XCTAssertEqual(cleared, 0)
    }

    // MARK: - Start and end

    func testHalvesAgainstTheirOwnUsual() throws {
        let past = NightFixture.nights(20) { [OvernightHRV.earlyKey: 60 + Double($0 % 5), OvernightHRV.lateKey: 90 + Double($0 % 5)] }
        func summary(_ early: Double, _ late: Double) -> String? {
            HRVHalves(values: [OvernightHRV.earlyKey: early, OvernightHRV.lateKey: late], past: past)?.summary
        }
        XCTAssertEqual(summary(40, 92), "Slow start, recovered by morning")
        XCTAssertEqual(summary(62, 70), "Good start, faded by morning")
        XCTAssertEqual(summary(40, 70), "Low from start to end")
        XCTAssertNil(summary(62, 92))
        XCTAssertNil(HRVHalves(values: [OvernightHRV.earlyKey: 60], past: past))
    }
}
