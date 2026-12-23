import Foundation

/// Adds to stored nights what the hours before them were like: the evening heart rate, and what the forecast learns from.
@MainActor
enum EveningHistory {
    /// Nights worked out from one read of Health, newest first.
    private static let batch = 60

    /// Every night the watch was worn before has this one.
    private static let marker = ForecastReadings.Moment.bedtime.key("Low 6h")

    /// Everything worth keeping about the hours before `night`; empty without the watch.
    nonisolated static func metrics(_ heart: WakingHeart, before night: Date) -> [String: Double] {
        ForecastReadings.Moment.allCases.reduce(into: [:]) { known, moment in
            if let readings = heart.readings(before: night, at: moment) { known.merge(readings.metrics(at: moment)) { $1 } }
        }.merging(heart.evening(before: night).map { [NightSummary.eveningRiseKey: $0.difference] } ?? [:]) { $1 }
    }

    /// Fills in the nights since `start` that don't have them yet.
    /// - Throws: When Health can't be read; nights done so far are kept.
    static func fill(_ store: NightRecordStore, from start: Date = .distantPast, client: HealthKitClient) async throws {
        var missing = try await store.records(from: start, to: Date()).filter {
            ($0.eveningRise == nil || $0.metrics[marker] == nil) && ($0.durationHours ?? 0) > 0
        }
        while let last = missing.last?.night, !Task.isCancelled {
            let nights = missing.suffix(batch)
            missing.removeLast(nights.count)
            guard let first = nights.first?.night,
                  let heart = try await client.wakingHeart(for: first, through: last) else { continue }
            let days = nights.map(\.night)
            let found = await Task.detached(priority: .utility) { days.map { metrics(heart, before: $0) } }.value
            for (night, known) in zip(nights, found) where !known.isEmpty {
                try await store.update(key: night.key) { $0.metrics.merge(known) { $1 } }
            }
        }
    }
}
