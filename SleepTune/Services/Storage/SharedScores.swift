import Foundation
import SwiftData

actor SharedScores {
    struct Night: Codable, Equatable {
        let day: String
        let recovery: Double?
        let sleep: Double
        let score: Double

        init(day: String, recovery: Double, sleep: Double, score: Double) {
            self.day = day
            self.recovery = recovery == 0 ? nil : recovery
            self.sleep = sleep
            self.score = score
        }
    }

    private struct Snapshot: Codable {
        let version: Int
        let updatedAt: Date
        let build: String
        let nights: [Night]
    }

    static let shared = SharedScores()

    private var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetSnapshotStore.appGroupIdentifier)?
            .appending(path: "nightly-scores.json")
    }

    func publish(from container: ModelContainer) throws {
        guard !Task.isCancelled, KeychainItem.currentUserID != nil, let file,
              let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String else { return }
        var request = FetchDescriptor<NightRecord>()
        request.propertiesToFetch = [\.key, \.recoveryScore, \.sleepScore, \.score]
        let context = ModelContext(container)
        let nights = try context.fetch(request).map {
            Night(day: $0.key, recovery: $0.recoveryScore, sleep: $0.sleepScore, score: $0.score)
        }
        guard !nights.isEmpty else {
            remove()
            return
        }
        try Self.write(nights, build: build, to: file)
    }

    func remove() {
        if let file { try? FileManager.default.removeItem(at: file) }
    }

    func removeIfSignedOut() {
        if KeychainItem.currentUserID == nil { remove() }
    }

    static func write(_ nights: [Night], build: String, to file: URL, now: Date = Date()) throws {
        let sorted = nights.sorted { $0.day < $1.day }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: file),
           let existing = try? decoder.decode(Snapshot.self, from: data),
           existing.version == 1, existing.build == build, existing.nights == sorted { return }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let snapshot = Snapshot(version: 1, updatedAt: now, build: build, nights: sorted)
        try encoder.encode(snapshot).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
