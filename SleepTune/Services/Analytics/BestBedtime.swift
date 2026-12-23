import Foundation

/// When to fall asleep for the best HRV, if the nights so far show it: before
/// some time, or within one hour.
struct BestBedtime: Equatable, Sendable {
    /// Nights that started within the same half hour.
    struct Slot: Identifiable, Equatable, Sendable {
        /// Hours from noon, as bedtimes are stored.
        let start: Double
        let hrv: Double
        let nights: Int
        var id: Double { start }
    }

    static let history = 180
    static let minimumNights = 40
    private static let slotLength = 0.5
    private static let windowLength = 1.0
    private static let minimumSlotNights = 4
    private static let minimumSide = 8

    let slots: [Slot]
    /// Hours from noon. Nil when no time stands out from luck.
    let window: Range<Double>?
    /// Any time before the end of the window is as good.
    let isOpenStart: Bool
    /// Milliseconds more in the window than outside it, weekends and slow drift removed.
    let gain: Double
    let confidence: InsightConfidence
    let nights: Int

    /// - Parameter all: Ascending. Nights after drinks are left out: they are late and
    ///   low for a reason that isn't the clock.
    init?(nights all: [NightSummary]) {
        let recent = all.suffix(Self.history)
        let key = HRVMeasure.key(across: Array(recent))
        let used = recent.compactMap { night -> (bed: Double, hrv: Double, night: NightSummary)? in
            guard night.alcoholFlag != true, let bed = night.metrics[HomeMetric.bedtime.rawValue], let hrv = night.metrics[key], hrv > 0
            else { return nil }
            return (bed, hrv, night)
        }
        guard used.count >= Self.minimumNights else { return nil }
        nights = used.count
        slots = Dictionary(grouping: used) { ($0.bed / Self.slotLength).rounded(.down) * Self.slotLength }
            .filter { $0.value.count >= Self.minimumSlotNights }
            .map { Slot(start: $0.key, hrv: TrendMath.median($0.value.map(\.hrv)) ?? 0, nights: $0.value.count) }
            .sorted { $0.start < $1.start }

        let earliest = used.map(\.bed).min() ?? 0
        let starts = slots.map(\.start)
        let candidates = starts.dropFirst().map { (window: min(earliest, $0)..<$0, isOpen: true) }
            + starts.map { (window: $0..<($0 + Self.windowLength), isOpen: false) }
        let tried = candidates.compactMap { candidate -> (window: Range<Double>, isOpen: Bool, effect: Effect)? in
            let did = used.map { candidate.window.contains($0.bed) }
            let inside = did.count { $0 }
            guard inside >= Self.minimumSide, used.count - inside >= Self.minimumSide,
                  let effect = EffectEstimator.estimate(
                    values: used.map(\.hrv), did: did, weekend: used.map { $0.night.dayType == .weekend },
                    time: used.map { $0.night.night.timeIntervalSinceReferenceDate / 86_400 }) else { return nil }
            return (candidate.window, candidate.isOpen, effect)
        }
        // The split that accounts for most of the differences between nights. Going by
        // strength alone would pick a cut that only sets a few very late nights apart.
        func explained(_ effect: Effect) -> Double {
            Double(effect.nightsWith * effect.nightsWithout) * effect.delta * effect.delta
        }
        guard let best = tried.filter({ $0.effect.delta > 0 }).max(by: { explained($0.effect) < explained($1.effect) }) else {
            window = nil; isOpenStart = false; gain = 0; confidence = .learning
            return
        }
        // Picking the best of several times gives luck several tries.
        let chance = InsightEngine.chance(ofStrength: best.effect.strength, nights: min(best.effect.nightsWith, best.effect.nightsWithout))
            * Double(tried.count)
        confidence = chance < 0.05 ? .clear : chance < 0.3 ? .early : .learning
        window = confidence == .learning ? nil : best.window
        isOpenStart = best.isOpen
        gain = best.effect.delta
    }
}
