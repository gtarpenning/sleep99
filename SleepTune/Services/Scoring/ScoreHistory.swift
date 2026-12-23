import Foundation

/// Keeps stored scores comparable. A night read from Health in bulk is scored
/// before the nights around it are known, which makes it look better or worse
/// than one opened on the Sleep tab. This scores each against its own past.
enum ScoreHistory {
    /// `nights`, ascending, with every score worked out anew.
    static func rescored(_ nights: [NightSummary], engine: SleepScoreEngine, weekdayOnly: Bool,
                         calendar: Calendar = .current) -> [NightSummary] {
        nights.indices.map { index in
            var night = nights[index]
            guard night.score > 0, (night.durationHours ?? 0) > 0 else { return night }
            let recent = nights[max(0, index - NightBaseline.nights)..<index]
            let past = NightBaseline.past(of: night.night, in: recent, calendar: calendar)
            let stats = NightBaseline.stats(of: past)
            let scores = engine.scores(values: HRVMeasure.scored(night.metrics, past: past),
                                       targets: NightBaseline.targets(stats, weekdayOnly: weekdayOnly))
            night.score = scores.overall
            night.sleepScore = scores.sleep
            night.recoveryScore = scores.recovery
            return night
        }
    }

    /// Rescores the stored nights and saves the ones that changed.
    static func refresh(_ store: NightRecordStore, engine: SleepScoreEngine) async {
        guard let nights = try? await store.records(from: .distantPast, to: Date()) else { return }
        let weekdayOnly = ScoringBaselineSetting.weekdayOnly
        let changed = await Task.detached(priority: .utility) {
            zip(nights, rescored(nights, engine: engine, weekdayOnly: weekdayOnly)).filter { old, new in
                old.score != new.score || abs(old.sleepScore - new.sleepScore) > 0.01
                    || abs(old.recoveryScore - new.recoveryScore) > 0.01
            }.map(\.1)
        }.value
        for night in changed {
            // Only the scores: anything else may have been saved since.
            try? await store.update(key: night.key) {
                $0.score = night.score
                $0.sleepScore = night.sleepScore
                $0.recoveryScore = night.recoveryScore
            }
        }
    }
}
