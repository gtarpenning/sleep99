import Foundation

/// How the forecast did on the nights up to one of them, or how far it is with learning.
struct ForecastRecord: Equatable, Sendable {
    static let empty = ForecastRecord(nights: [], watchStarts: [])
    /// Nights to load: a year to learn from, the ones looked back at, and room for nights without the watch.
    static let history = 600
    private static let days = 90
    /// Beats a minute that count as close.
    static let close = 3.0

    /// The last 90 days, oldest first.
    let forecasts: [HeartForecast]
    /// Nights there are to learn from.
    let learned: Int
    /// Nights on the current watch.
    let nightsOnWatch: Int

    /// - Parameter nights: Oldest first, the last one being the night in question.
    init(nights: [NightSummary], watchStarts: [Date], calendar: Calendar = .current) {
        let examples = ForecastNight.examples(nights, at: .bedtime, watchStarts: watchStarts, calendar: calendar)
        let first = nights.last.flatMap { calendar.date(byAdding: .day, value: 1 - Self.days, to: $0.night) }
        forecasts = first.map { HeartForecaster.lookBack(examples, since: $0, calendar: calendar) } ?? []
        learned = examples.count
        nightsOnWatch = nights.count { night in night.avgHR != nil && night.night >= watchStarts.last ?? .distantPast }
    }

    /// How far it is with learning; nil once it forecasts.
    var progress: (isWatch: Bool, nights: Int, needed: Int)? {
        if learned < HeartForecaster.minimumNights { return (false, learned, HeartForecaster.minimumNights) }
        return nightsOnWatch < ForecastNight.minimumNights ? (true, nightsOnWatch, ForecastNight.minimumNights) : nil
    }

    func forecast(for night: Date) -> HeartForecast? { forecasts.last { $0.night == night } }

    var closeNights: Int { misses.count { $0 <= Self.close } }
    /// Beats a minute it was off on average.
    var averageMiss: Double { misses.isEmpty ? 0 : misses.reduce(0, +) / Double(misses.count) }
    /// The same for always guessing the usual heart rate.
    var usualMiss: Double {
        let all = forecasts.compactMap { night in night.actual.map { abs($0 - night.usual) } }
        return all.isEmpty ? 0 : all.reduce(0, +) / Double(all.count)
    }

    private var misses: [Double] { forecasts.compactMap(\.surprise).map(abs) }
}
