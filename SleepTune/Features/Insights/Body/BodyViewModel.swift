import Foundation
import Observation

@MainActor
@Observable
final class BodyViewModel {
    private(set) var findings = BodyFindings.empty
    private(set) var hasLoaded = false
    /// The first day Health shares, when that is too recent for good insights.
    private(set) var historyLimit: Date?

    private let nightStore: NightRecordStore
    private let tagStore: SleepTagStore
    private let healthKitClient: HealthKitClient

    init(nightStore: NightRecordStore, tagStore: SleepTagStore, healthKitClient: HealthKitClient) {
        self.nightStore = nightStore
        self.tagStore = tagStore
        self.healthKitClient = healthKitClient
    }

    func refresh() async {
        // A year of body ages, each looking back over two months.
        guard let start = Calendar.current.date(byAdding: .day, value: -430, to: Date().startOfDay) else { return }
        let stored = (try? await nightStore.latest(ForecastRecord.history)) ?? []
        let restingHR = (try? await healthKitClient.restingHeartRates(from: start, to: Date())) ?? [:]
        let workouts = (try? await healthKitClient.workoutOutputs(from: start, to: Date())) ?? []
        historyLimit = (try? await healthKitClient.historyLimit())?.tooRecent()
        let watchStarts = try? await healthKitClient.watchStarts()
        let profile = healthKitClient.bodyProfile()
        let drinks = tagStore.tag(named: DashboardViewModel.drinksTagName).map(tagStore.days(with:)) ?? []
        let found = await Task.detached(priority: .userInitiated) {
            var found = BodyFindings(nights: stored.filter { $0.night >= start }, drinks: drinks, profile: profile,
                                     restingHR: restingHR, workouts: workouts)
            found.forecast = watchStarts.map { ForecastRecord(nights: stored, watchStarts: $0) } ?? .empty
            return found
        }.value
        guard !Task.isCancelled else { return }
        findings = found
        hasLoaded = true
    }
}
