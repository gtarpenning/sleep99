import Foundation

/// Adds `SleepStress` to stored nights. It can't be read from Health night by
/// night like the other metrics, because it depends on the nights before.
@MainActor
enum StressHistory {
    /// Fills in the nights since `start` that don't have it yet.
    /// - Throws: When Health can't be read; nights done so far are kept.
    static func fill(_ store: NightRecordStore, from start: Date = .distantPast, client: HealthKitClient) async throws {
        let history = try await store.records(from: .distantPast, to: Date())
        for night in history where night.night >= start && night.stressMinutes == nil && (night.durationHours ?? 0) > 0 {
            guard !Task.isCancelled else { return }
            guard let usual = SleepStress.usualHeartRate(NightBaseline.past(of: night.night, in: history)) else { continue }
            let heartRate = try await client.fetchSleepingHeartRate(for: night.night)
            guard let stress = SleepStress(heartRate: heartRate, usual: usual) else { continue }
            try await store.update(key: night.key) { $0.stressMinutes = stress.minutes }
            await Task.yield()
        }
    }
}
