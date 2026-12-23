import XCTest
@testable import SleepTune

/// Nights stored by an older build get their overnight HRV and a new score.
@MainActor
final class OvernightHRVImportTests: XCTestCase {
    private final class Client: HealthKitClient {
        let first: Date?
        init(first: Date?) { self.first = first }
        override func authorizationState() async -> HealthAuthorizationState { .authorized }
        override func requestNewAccessIfNeeded() async {}
        override func firstOvernightHRVDate() async throws -> Date? { first }
        override func fetchSleepingHeartRate(for date: Date) async throws -> [SleepChartPoint] { [] }
        override func fetchOvernightHRV(for date: Date) async throws -> OvernightHRV? {
            let start = date.startOfDay
            return OvernightHRV(readings: (0..<90).map { SleepChartPoint(date: start + Double($0) * 300, value: 80 + Double($0 % 3)) },
                                asleep: DateInterval(start: start, duration: 7.5 * 3600))
        }
    }

    private let keys = [HistoryBackfill.completeKey, HistoryBackfill.longKey, HistoryBackfill.wakeTopUpKey, HistoryBackfill.medianTopUpKey,
                        HistoryBackfill.workoutTopUpKey, HistoryBackfill.rescoreKey, HistoryBackfill.eveningTopUpKey,
                        HistoryBackfill.hrvTopUpKey]
    private var saved: [String: Any] = [:]

    override func setUp() {
        for key in keys {
            saved[key] = UserDefaults.standard.object(forKey: key)
            UserDefaults.standard.set(key != HistoryBackfill.hrvTopUpKey, forKey: key)
        }
    }

    override func tearDown() {
        for key in keys { UserDefaults.standard.set(saved[key], forKey: key) }
    }

    func testStoredNightsAreBroughtUpToDate() async throws {
        let nights = NightFixture.nights(40) { _ in ["HRV": 45, "Peak HRV": 60, "Lowest Overnight HR": 50] }
        let store = NightRecordStore(modelContainer: NightRecordStore.makeContainer(inMemory: true))
        try await store.upsert(nights)
        let backfill = HistoryBackfill(healthKitClient: Client(first: nights[20].night), scoreEngine: SleepScoreEngine(), store: store)
        let done = expectation(description: "rescored")
        backfill.onRescored = { done.fulfill() }
        backfill.startIfNeeded()
        await fulfillment(of: [done], timeout: 20)

        let stored = try await store.records(from: .distantPast, to: Date())
        XCTAssertEqual(stored.count { $0.metrics[OvernightHRV.metricName] != nil }, 20)   // Only since the new readings began.
        XCTAssertNil(stored[19].metrics[OvernightHRV.metricName])
        XCTAssertNotNil(stored[39].metrics[HRVSteadiness.metricName])
        XCTAssertEqual(stored[39].metrics["HRV"], 45)
        XCTAssertTrue(UserDefaults.standard.bool(forKey: HistoryBackfill.hrvTopUpKey))
    }

    /// An older watch, or permission not given yet: nothing changes, and it looks again next time.
    func testWithoutReadingsItKeepsLooking() async throws {
        let store = NightRecordStore(modelContainer: NightRecordStore.makeContainer(inMemory: true))
        try await store.upsert(NightFixture.nights(3) { _ in ["HRV": 45] })
        HistoryBackfill(healthKitClient: Client(first: nil), scoreEngine: SleepScoreEngine(), store: store).startIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertFalse(UserDefaults.standard.bool(forKey: HistoryBackfill.hrvTopUpKey))
        XCTAssertTrue(UserDefaults.standard.bool(forKey: HistoryBackfill.rescoreKey))
    }
}
