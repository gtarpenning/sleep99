import XCTest
@testable import SleepTune

@MainActor
final class TrendsViewModelTests: XCTestCase {

    /// An empty defaults suite private to the calling test.
    private func freshDefaults(_ test: String = #function) throws -> UserDefaults {
        let suite = "TrendsViewModelTests.\(test)"
        UserDefaults.standard.removePersistentDomain(forName: suite)
        return try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    private func makeViewModel(_ defaults: UserDefaults, seed nights: [NightSummary] = []) async throws -> TrendsViewModel {
        let store = NightRecordStore(modelContainer: NightRecordStore.makeContainer(inMemory: true))
        try await store.upsert(nights)
        return TrendsViewModel(store: store, defaults: defaults)
    }

    func testStartsWithOneMetric() async throws {
        let vm = try await makeViewModel(freshDefaults())
        XCTAssertEqual(vm.selected, [.score])
    }

    func testToggleAddsThenRemoves() async throws {
        let vm = try await makeViewModel(freshDefaults())
        vm.toggle(.hrv)
        vm.toggle(.sleepStress)
        XCTAssertEqual(vm.selected, [.score, .hrv, .sleepStress])
        vm.toggle(.score)
        XCTAssertEqual(vm.selected, [.hrv, .sleepStress], "removing the first keeps the rest in order")
    }

    func testLastMetricCannotBeRemoved() async throws {
        let vm = try await makeViewModel(freshDefaults())
        vm.toggle(.score)
        XCTAssertEqual(vm.selected, [.score])
    }

    func testStopsAtFourMetrics() async throws {
        let vm = try await makeViewModel(freshDefaults())
        for metric in [TrendMetric.hrv, .sleepingHR, .duration, .deep] { vm.toggle(metric) }
        XCTAssertEqual(vm.selected, [.score, .hrv, .sleepingHR, .duration])
        XCTAssertFalse(vm.canAddMetric)
    }

    func testSelectionSurvivesRelaunch() async throws {
        let defaults = try freshDefaults()
        let first = try await makeViewModel(defaults)
        first.toggle(.hrv)
        first.range = .oneMonth
        let second = try await makeViewModel(defaults)
        XCTAssertEqual(second.selected, [.score, .hrv])
        XCTAssertEqual(second.range, .oneMonth)
        // And the restore itself must not have clobbered what was saved.
        let third = try await makeViewModel(defaults)
        XCTAssertEqual(third.selected, [.score, .hrv])
    }

    func testOlderSavedPrimaryBecomesTheSingleStartingMetric() async throws {
        let defaults = try freshDefaults()
        let legacy = #"{"range":"6M","primary":"hrv","compare":"steps"}"#
        defaults.set(Data(legacy.utf8), forKey: "trends.prefs")
        let vm = try await makeViewModel(defaults)
        XCTAssertEqual(vm.selected, [.hrv])
        XCTAssertEqual(vm.range, .sixMonths)
    }

    func testBuildsOneSeriesPerSelectedMetricIncludingDerivedOnes() async throws {
        let vm = try await makeViewModel(freshDefaults(), seed: MockSleepData.nightSummaries(count: 80))
        vm.toggle(.sleepStress)
        vm.toggle(.wakeLead)
        await vm.load()
        XCTAssertEqual(vm.series.map(\.metric), [.score, .sleepStress, .wakeLead])
        XCTAssertGreaterThan(vm.series[1].points.count, 60)
        // Wake-vs-alarm exists only where an alarm could be inferred (weekdays here).
        XCTAssertGreaterThan(vm.series[2].points.count, 30)
        XCTAssertNotNil(vm.series[2].average)
    }
}
