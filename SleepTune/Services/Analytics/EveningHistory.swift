import Foundation

/// Adds the evening heart rate to stored nights.
@MainActor
enum EveningHistory {
    /// Nights worked out from one read of Health, newest first.
    private static let batch = 60

    /// Fills in the nights since `start` that don't have them yet.
    /// - Throws: When Health can't be read; nights done so far are kept.
    static func fill(_ store: NightRecordStore, from start: Date = .distantPast, client: HealthKitClient) async throws {
        var missing = try await store.records(from: start, to: Date()).filter { $0.eveningRise == nil && ($0.durationHours ?? 0) > 0 }
        while let last = missing.last?.night, !Task.isCancelled {
            let nights = missing.suffix(batch)
            missing.removeLast(nights.count)
            guard let first = nights.first?.night,
                  let heart = try await client.wakingHeart(for: first, through: last) else { continue }
            let days = nights.map(\.night)
            let found = await Task.detached(priority: .utility) { days.map { heart.evening(before: $0)?.difference } }.value
            for (night, rise) in zip(nights, found) {
                guard let rise else { continue }
                try await store.update(key: night.key) { $0.metrics[NightSummary.eveningRiseKey] = rise }
            }
        }
    }
}
