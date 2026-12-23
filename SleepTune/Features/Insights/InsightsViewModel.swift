import Foundation
import Observation

@MainActor
@Observable
final class InsightsViewModel {
    /// What the report is worked out from. When it changes, so does the report.
    struct Inputs: Equatable, Sendable {
        var tags: [SleepTag] = []
        var days: [SleepTag.ID: Set<String>] = [:]
        var rules = AutoTagRules()
    }

    /// An automatic tag on the most recent night.
    struct LastNightTag: Identifiable, Equatable {
        let tag: AutoTag
        let reading: AutoTag.Reading
        let isRemoved: Bool
        var id: AutoTag { tag }
    }

    /// One for all nights, and one for each kind on its own.
    private(set) var reports: [NightKind: InsightReport] = [:]
    var report: InsightReport { report(for: .all) }
    private(set) var hasLoaded = false
    /// Last workout of the day before the most recent night.
    private(set) var lastWorkout: WorkoutSummary?
    private var history: [InsightNight] = []

    let tagStore: SleepTagStore
    let autoTagStore: AutoTagStore
    private let nightStore: NightRecordStore
    private let localStore: SleepLocalStore

    init(nightStore: NightRecordStore, localStore: SleepLocalStore, tagStore: SleepTagStore, autoTagStore: AutoTagStore) {
        self.nightStore = nightStore
        self.localStore = localStore
        self.tagStore = tagStore
        self.autoTagStore = autoTagStore
    }

    var inputs: Inputs {
        Inputs(
            tags: tagStore.availableTags,
            days: Dictionary(tagStore.availableTags.map { ($0.id, tagStore.days(with: $0)) }, uniquingKeysWith: { $1 }),
            rules: autoTagStore.rules
        )
    }

    /// Last night, once it has been saved.
    var lastNight: InsightNight? {
        history.last.flatMap { Calendar.current.isDateInToday($0.date) ? $0 : nil }
    }

    /// Automatic tags found for last night, including ones the user took off,
    /// so that a slip can be put right.
    var lastNightTags: [LastNightTag] {
        guard let night = lastNight else { return [] }
        let rules = autoTagStore.rules
        return rules.active.compactMap { tag in
            let readings = AutoTag.readings(tag, in: history, lateWorkoutHours: rules.lateWorkoutHours)
            guard let reading = readings.last ?? nil, reading.isTagged else { return nil }
            return LastNightTag(tag: tag, reading: reading, isRemoved: rules.isRemoved(tag, on: night.date))
        }
    }

    func report(for kind: NightKind) -> InsightReport { reports[kind] ?? .empty }

    func refresh() async {
        // Personal limits look back past the year that is compared.
        let count = InsightReport.historyNights + AutoTag.window
        let stored = (try? await nightStore.latest(count)) ?? []
        let inputs = inputs
        let (history, reports) = await Task.detached(priority: .userInitiated) {
            let history = InsightNight.history(from: stored)
            let tags = inputs.tags.map { (tag: $0, days: inputs.days[$0.id] ?? []) }
            let reports = NightKind.allCases.map { ($0, InsightReport(nights: history, tags: tags, rules: inputs.rules, kind: $0)) }
            return (history, Dictionary(uniqueKeysWithValues: reports))
        }.value
        // A newer refresh has replaced this one.
        guard !Task.isCancelled else { return }
        self.history = history
        self.reports = reports
        hasLoaded = true
        await loadLastWorkout()
    }

    private func loadLastWorkout() async {
        guard let night = lastNight, night.workoutEnd != nil,
              let day = Calendar.current.date(byAdding: .day, value: -1, to: night.date) else {
            lastWorkout = nil
            return
        }
        lastWorkout = await localStore.loadActivitySnapshot(for: day)?.workouts.max { $0.endDate < $1.endDate }
    }
}
