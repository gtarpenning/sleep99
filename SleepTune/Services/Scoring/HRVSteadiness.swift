import Foundation

/// How much overnight HRV swings from night to night: its spread over seven
/// nights as a share of its average. It reacts to drinks, short sleep and hard
/// weeks that a single night's HRV can miss.
enum HRVSteadiness {
    static let metricName = "HRV Steadiness"
    static let days = 7
    static let minimumNights = 5

    /// Percent, for the seven days up to and including `night`.
    static func value(on night: Date, in nights: some Sequence<NightSummary>, calendar: Calendar = .current) -> Double? {
        let day = calendar.startOfDay(for: night)
        guard let start = calendar.date(byAdding: .day, value: 1 - days, to: day) else { return nil }
        let values = nights.filter { $0.night >= start && $0.night <= day }.compactMap { $0.metrics[OvernightHRV.metricName] }
        guard values.count >= minimumNights else { return nil }
        let mean = values.reduce(0, +) / Double(values.count)
        guard mean > 0 else { return nil }
        let variance = values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(values.count - 1)
        return variance.squareRoot() / mean * 100
    }

    /// Adds it to stored nights that don't have it yet.
    static func fill(_ store: NightRecordStore) async throws {
        let nights = try await store.records(from: .distantPast, to: Date())
        for (index, night) in nights.enumerated() where night.metrics[metricName] == nil && night.metrics[OvernightHRV.metricName] != nil {
            guard let value = value(on: night.night, in: nights[max(0, index - days)...index]) else { continue }
            try await store.update(key: night.key) { $0.metrics[metricName] = value }
        }
    }

    /// Forgets values worked out while nights were still coming in.
    static func clear(_ store: NightRecordStore) async throws {
        for night in try await store.records(from: .distantPast, to: Date()) where night.metrics[metricName] != nil {
            try await store.update(key: night.key) { $0.metrics[metricName] = nil }
        }
    }
}
