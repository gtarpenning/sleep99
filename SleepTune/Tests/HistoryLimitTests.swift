import XCTest
@testable import SleepTune

@MainActor
final class HistoryLimitTests: XCTestCase {
    private final class Client: HealthKitClient {
        var limit: Date?
        var isLocked = false
        var sharedNights = 10
        override func authorizationState() async -> HealthAuthorizationState { .authorized }
        override func requestNewAccessIfNeeded() async {}
        override func historyLimit() async throws -> HistoryLimit {
            if isLocked { throw CancellationError() }
            return HistoryLimit(date: limit)
        }
        override func fetchSleepIndicators(for date: Date) async throws -> [SleepIndicator] {
            let age = Calendar.current.dateComponents([.day], from: date.startOfDay, to: Date().startOfDay).day ?? 0
            guard age < sharedNights else { return [] }
            return [SleepIndicator(name: "Sleep Duration", detail: "", value: 7.5, unit: "hr", category: .sleepArchitecture, source: .appleWatch)]
        }
        override func fetchActivitySnapshot(for date: Date) async -> DailyActivitySnapshot { 
            DailyActivitySnapshot(date: date, steps: nil, activeCalories: nil, exerciseMinutes: nil, standMinutes: nil,
                                  floorsClimbed: nil, peakHR: nil, vo2Max: nil, workouts: [])
        }
        override func fetchSignals(for date: Date) async throws -> [SleepSignalSample] { [] }
        override func fetchSleepingHeartRate(for date: Date) async throws -> [SleepChartPoint] { [] }
        override func firstOvernightHRVDate() async throws -> Date? { nil }
        override func wakingHeart(for first: Date, through last: Date) async throws -> WakingHeart? { nil }
    }

    private let keys = [HistoryBackfill.completeKey, HistoryBackfill.longKey, HistoryBackfill.cursorKey, HistoryBackfill.wakeTopUpKey, HistoryBackfill.medianTopUpKey,
                        HistoryBackfill.workoutTopUpKey, HistoryBackfill.rescoreKey, HistoryBackfill.eveningTopUpKey,
                        HistoryBackfill.hrvTopUpKey, HistoryBackfill.limitKey]
    private var saved: [String: Any] = [:]

    override func setUp() {
        for key in keys { saved[key] = UserDefaults.standard.object(forKey: key) }
        for key in keys { UserDefaults.standard.set(true, forKey: key) }
        UserDefaults.standard.set(0, forKey: HistoryBackfill.cursorKey)
        UserDefaults.standard.set(false, forKey: HistoryBackfill.completeKey)
        UserDefaults.standard.removeObject(forKey: HistoryBackfill.limitKey)
    }

    override func tearDown() {
        for key in keys { UserDefaults.standard.set(saved[key], forKey: key) }
    }

    func testWarnsOnlyWhileTheHistoryIsShort() {
        let now = Date()
        XCTAssertNil(HistoryLimit(date: nil).tooRecent(now: now))
        XCTAssertEqual(HistoryLimit(date: now - 30 * 86_400).tooRecent(now: now), now - 30 * 86_400)
        XCTAssertNil(HistoryLimit(date: now - 120 * 86_400).tooRecent(now: now))
    }

    /// The import used to stop after a year, which is too little for the forecast.
    func testAnOlderInstallGetsTheNightsBeforeTheLastYear() async throws {
        let client = Client(), store = NightRecordStore(modelContainer: NightRecordStore.makeContainer(inMemory: true))
        try await store.upsert(NightFixture.nights(365, endingDaysAgo: 0) { _ in ["HRV": 45] })
        client.sharedNights = 420
        UserDefaults.standard.set(true, forKey: HistoryBackfill.completeKey)
        UserDefaults.standard.set(false, forKey: HistoryBackfill.longKey)
        let backfill = HistoryBackfill(healthKitClient: client, scoreEngine: SleepScoreEngine(), store: store)
        backfill.startIfNeeded()
        try await wait(for: 420, in: store, backfill)
        let stored = try await store.records(from: .distantPast, to: Date())
        XCTAssertEqual(stored.count { $0.metrics["HRV"] == 45 }, 365)   // Kept, not read again.
    }

    func testSharingTheRestLaterImportsIt() async throws {
        let client = Client(), store = NightRecordStore(modelContainer: NightRecordStore.makeContainer(inMemory: true))
        let backfill = HistoryBackfill(healthKitClient: client, scoreEngine: SleepScoreEngine(), store: store)
        client.limit = Date() - 10 * 86_400
        await backfill.resumeIfMoreIsShared()
        backfill.startIfNeeded()
        try await wait(for: 10, in: store, backfill)

        // Asked again with nothing new, or while Health can't say: leave it alone.
        await backfill.resumeIfMoreIsShared()
        client.isLocked = true
        await backfill.resumeIfMoreIsShared()
        XCTAssertTrue(backfill.isComplete)

        client.isLocked = false
        client.limit = nil
        client.sharedNights = 50
        await backfill.resumeIfMoreIsShared()
        try await wait(for: 50, in: store, backfill)
        await backfill.resumeIfMoreIsShared()
        XCTAssertTrue(backfill.isComplete)
    }

    private func wait(for nights: Int, in store: NightRecordStore, _ backfill: HistoryBackfill) async throws {
        for _ in 0..<200 {
            if backfill.isComplete, try await store.count() == nights { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        let count = try await store.count()
        XCTAssertEqual(count, nights)
        try await Task.sleep(for: .milliseconds(200))   // The passes after the import.
    }
}
