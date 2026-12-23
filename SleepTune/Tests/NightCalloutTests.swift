import XCTest
@testable import SleepTune

final class NightCalloutTests: XCTestCase {
    private let past = NightFixture.nights(30) {
        let wobble = Double($0 % 5) - 2
        return ["Overnight Heart Rate": 52 + wobble, "HRV": 60 - 3 * wobble, "Respiratory Rate": 14 + 0.2 * wobble, "Wrist Temperature": 35 + 0.1 * wobble]
    }
    private let ordinary = ["Overnight Heart Rate": 53.0, "HRV": 58, "Respiratory Rate": 14.1, "Wrist Temperature": 35.1]

    private func readings(_ values: [String: Double]) -> [MetricReading] {
        ScoreBreakdown(category: .sleepArchitecture, score: 50, values: values, targets: [:], past: past, asleep: nil).readings
            + ScoreBreakdown(category: .recovery, score: 50, values: values, targets: [:], past: past, asleep: nil).readings
    }

    func testOrdinaryNightIsQuiet() {
        XCTAssertNil(OffNight(values: ordinary, past: past))
        XCTAssertNil(NightCallout(verdict: .none, offNight: nil, readings: readings(ordinary)))
    }

    func testOneOddReadingIsNotEnough() {
        XCTAssertNil(OffNight(values: ordinary.merging(["Overnight Heart Rate": 70]) { $1 }, past: past))
    }

    func testTwoTogetherAre() throws {
        let values = ordinary.merging(["Overnight Heart Rate": 62, "Wrist Temperature": 36.2]) { $1 }
        let off = try XCTUnwrap(OffNight(values: values, past: past))
        XCTAssertEqual(Set(off.signals.map(\.metric)), [.medianHR, .wristTemperature])
        let callout = try XCTUnwrap(NightCallout(verdict: .none, offNight: off, readings: readings(values)))
        XCTAssertEqual(callout.title, "Something's off")
        XCTAssertEqual(callout.readings.map(\.metric), [.medianHR, .wristTemperature])
        XCTAssertEqual(NightCallout(verdict: .likely, offNight: off, readings: readings(values))?.title, "Looks like drinks")
    }

    func testAHeartRateNobodySawComingAsksToo() throws {
        let callout = try XCTUnwrap(NightCallout(verdict: .none, offNight: nil, isSurprise: true, readings: readings(ordinary)))
        XCTAssertEqual(callout.title, "Something's off")
        XCTAssertEqual(callout.readings.map(\.metric), [.medianHR])
    }

    func testGoodSurprisesDoNotCount() {
        XCTAssertNil(OffNight(values: ["Overnight Heart Rate": 40, "HRV": 100, "Respiratory Rate": 12, "Wrist Temperature": 34], past: past))
    }

    func testNeedsTwoWeeks() {
        let values = ["Overnight Heart Rate": 70.0, "HRV": 20]
        XCTAssertNotNil(OffNight(values: values, past: past))
        XCTAssertNil(OffNight(values: values, past: Array(past.suffix(13))))
    }

    @MainActor
    func testAnswersAreKept() {
        let store = SleepTagStore()
        let day = Date(timeIntervalSinceReferenceDate: 0), name = "Test \(UUID().uuidString)"
        XCTAssertTrue(store.toggle(named: name, for: day))
        XCTAssertEqual(SleepTagStore().activeTags(for: day).map(\.name).filter { $0 == name }, [name])
        XCTAssertFalse(store.toggle(named: name.lowercased(), for: day))
        store.tag(named: name).map(store.deleteTag)
        store.markUnexplained(day)
        XCTAssertTrue(SleepTagStore().isUnexplained(day))
        XCTAssertFalse(store.isUnexplained(day + 86_400))
    }
}
