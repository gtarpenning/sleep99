import Foundation

/// Adds `SleepStress` to stored nights. It can't be read from Health night by
/// night like the other metrics, because it depends on the nights before.
@MainActor
enum StressHistory {
    /// Fills in the nights since `start` that don't have it yet. Only for a finished
    /// import: what is usual depends on the 30 nights before, so all of them must be in.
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

    /// Forgets values saved while an import was still running.
    static func clear(_ store: NightRecordStore) async throws {
        for night in try await store.records(from: .distantPast, to: Date()) where night.stressMinutes != nil {
            try await store.update(key: night.key) { $0.stressMinutes = nil }
        }
    }
}
