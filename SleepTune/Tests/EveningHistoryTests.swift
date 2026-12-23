import XCTest
@testable import SleepTune

@MainActor
final class EveningHistoryTests: XCTestCase {
    func testFillsStoredNightsAndLeavesTheRestAlone() async throws {
        let store = NightRecordStore(modelContainer: NightRecordStore.makeContainer(inMemory: true))
        try await store.upsert(NightFixture.nights(70) { $0 == 69 ? [NightSummary.eveningRiseKey: 1] : [:] })
        try await EveningHistory.fill(store, client: MockHealthKitClient())
        let stored = try await store.records(from: .distantPast, to: Date())
        XCTAssertTrue(stored.dropLast().allSatisfy { $0.eveningRise != nil })
        XCTAssertTrue(stored.allSatisfy { ForecastReadings(metrics: $0.metrics, at: .bedtime).low6 != nil })
        XCTAssertEqual(stored.last?.metrics["Sleep Duration"], 7)
        XCTAssertTrue(try XCTUnwrap(EveningOutlook(past: stored)).isHot(13))
    }
}
