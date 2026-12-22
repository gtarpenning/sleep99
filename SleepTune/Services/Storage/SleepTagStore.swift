import Foundation
import Observation

@MainActor
@Observable
final class SleepTagStore {
    /// All user-defined tags.
    var availableTags: [SleepTag] = []

    /// Tags active for a given date, by `DayKey`.
    private var activeTags: [String: Set<UUID>] = [:]

    private let tagsKey   = "sleepTags.available"
    private let activeKey = "sleepTags.active"

    init() { load() }

    // MARK: - Tag management

    func addTag(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !availableTags.contains(where: { $0.name.lowercased() == trimmed.lowercased() })
        else { return }
        availableTags.append(SleepTag(name: trimmed))
        save()
    }

    func deleteTag(_ tag: SleepTag) {
        availableTags.removeAll { $0.id == tag.id }
        for key in activeTags.keys { activeTags[key]?.remove(tag.id) }
        save()
    }

    // MARK: - Per-night tagging

    func isActive(_ tag: SleepTag, for date: Date) -> Bool {
        (activeTags[key(for: date)] ?? []).contains(tag.id)
    }

    func toggle(_ tag: SleepTag, for date: Date) {
        let k = key(for: date)
        var set = activeTags[k] ?? []
        if set.contains(tag.id) { set.remove(tag.id) } else { set.insert(tag.id) }
        activeTags[k] = set
        save()
    }

    func activeTags(for date: Date) -> [SleepTag] {
        let ids = activeTags[key(for: date)] ?? []
        return availableTags.filter { ids.contains($0.id) }
    }

    /// Every `DayKey` the tag was set on.
    func days(with tag: SleepTag) -> Set<String> {
        Set(activeTags.filter { $0.value.contains(tag.id) }.keys)
    }

    // MARK: - Persistence

    private func key(for date: Date) -> String {
        DayKey.string(for: date)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(availableTags) {
            UserDefaults.standard.set(data, forKey: tagsKey)
        }
        let encoded = activeTags.mapValues { $0.map(\.uuidString) }
        if let data = try? JSONEncoder().encode(encoded) {
            UserDefaults.standard.set(data, forKey: activeKey)
        }
    }

    private func load() {
        if let data = UserDefaults.standard.data(forKey: tagsKey),
           let tags = try? JSONDecoder().decode([SleepTag].self, from: data) {
            availableTags = tags
        }
        if let data = UserDefaults.standard.data(forKey: activeKey),
           let encoded = try? JSONDecoder().decode([String: [String]].self, from: data) {
            // Keys were full UTC timestamps before `DayKey`.
            activeTags = Dictionary(
                encoded.map { (DayKey.migrating($0.key), Set($0.value.compactMap(UUID.init(uuidString:)))) },
                uniquingKeysWith: { $0.union($1) }
            )
        }
    }
}
