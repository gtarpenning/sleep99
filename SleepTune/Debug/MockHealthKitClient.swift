#if DEBUG
import Foundation
import HealthKit

/// Drop-in replacement for HealthKitClient that returns MockSleepData.
/// Never touches the real HealthKit store.
final class MockHealthKitClient: HealthKitClient {

    override func authorizationState() async -> HealthAuthorizationState {
        .authorized
    }

    override func requestAuthorization() async throws {
        // No-op — already "authorized"
    }

    override func fetchSleepIndicators(for date: Date) async throws -> [SleepIndicator] {
        MockSleepData.indicators
    }

    override func fetchWakeTime(for date: Date) async throws -> Double? {
        nil
    }

    override func fetchSleepingHeartRate(for date: Date) async throws -> [SleepChartPoint] {
        []
    }

    override func fetchWorkoutTimes(from start: Date, to end: Date) async throws -> [DateInterval] {
        []
    }

    override func fetchSleepStages(for date: Date) async throws -> [SleepStageSample] {
        MockSleepData.stages
    }

    override func fetchSignals(for date: Date) async throws -> [SleepSignalSample] {
        MockSleepData.signals
    }

    override func requestNewAccessIfNeeded() async {}

    override func fetchOvernightHRV(for date: Date) async throws -> OvernightHRV? { nil }

    override func firstOvernightHRVDate() async throws -> Date? { nil }

    override func wakingHeart(for first: Date, through last: Date) async throws -> WakingHeart? {
        MockSleepData.wakingHeart(for: first, through: last)
    }

    override func watchStarts() async throws -> [Date] { [] }

    override func historyLimit() async throws -> HistoryLimit { HistoryLimit(date: nil) }

    override func bodyProfile() -> BodyProfile? {
        Calendar.current.date(byAdding: .month, value: -34 * 12 - 5, to: Date()).map { BodyProfile(birthday: $0, sex: .female) }
    }

    override func restingHeartRates(from start: Date, to end: Date) async throws -> [String: Double] {
        MockSleepData.restingHeartRates
    }

    override func workoutOutputs(from start: Date, to end: Date) async throws -> [WorkoutOutput] {
        MockSleepData.workoutOutputs
    }

    override func fetchActivitySnapshot(for date: Date) async -> DailyActivitySnapshot {
        MockSleepData.activitySnapshot
    }
}
#endif
