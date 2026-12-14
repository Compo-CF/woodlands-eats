import Foundation

/// v3.2 "New in Town" (plan A2 in docs/3.1-notifications-plan.md).
///
/// Remembers every restaurant ID this device has seen. When the catalog grows (the live
/// Pages catalog, an app update, or an admin-approved suggestion), the unseen IDs are
/// stamped with the date they first appeared. The Browse shelf shows spots stamped in the
/// last `windowDays`; a local notification announces each new batch.
///
/// First run seeds silently: an install or upgrade must not flag 4,700 spots as new.
struct NewSpotsTracker: Codable, Equatable {
    static let windowDays = 30.0

    private(set) var seen: Set<UUID> = []
    /// ID -> first time this device saw it (only for IDs that arrived after seeding).
    private(set) var firstSeen: [UUID: Date] = [:]

    var isSeeded: Bool { !seen.isEmpty }

    /// Merge the current catalog. Returns the IDs that are new since the last call
    /// (empty on the seeding call).
    @discardableResult
    mutating func update(catalogIDs: [UUID], now: Date) -> [UUID] {
        guard !catalogIDs.isEmpty else { return [] }
        guard isSeeded else {
            seen = Set(catalogIDs)
            return []
        }
        var added: [UUID] = []
        for id in catalogIDs where !seen.contains(id) {
            seen.insert(id)
            firstSeen[id] = now
            added.append(id)
        }
        prune(now: now)
        return added
    }

    /// IDs first seen within the window, newest first.
    func recentIDs(now: Date) -> [UUID] {
        let cutoff = now.addingTimeInterval(-Self.windowDays * 86_400)
        return firstSeen
            .filter { $0.value >= cutoff }
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.uuidString < $1.key.uuidString }
            .map(\.key)
    }

    /// Drop stamps older than twice the window so the stored map stays small.
    private mutating func prune(now: Date) {
        let cutoff = now.addingTimeInterval(-2 * Self.windowDays * 86_400)
        firstSeen = firstSeen.filter { $0.value >= cutoff }
    }
}

/// UserDefaults persistence + the app-facing entry point.
enum NewSpotsStore {
    private static let key = "WoodlandsEats.newSpots.v1"

    static func load(_ d: UserDefaults = .standard) -> NewSpotsTracker {
        guard let data = d.data(forKey: key),
              let t = try? JSONDecoder().decode(NewSpotsTracker.self, from: data) else { return NewSpotsTracker() }
        return t
    }

    static func save(_ t: NewSpotsTracker, _ d: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(t) { d.set(data, forKey: key) }
    }

    /// Merge the catalog and persist. Returns newly-arrived IDs.
    @discardableResult
    static func ingest(catalogIDs: [UUID], now: Date = .now, _ d: UserDefaults = .standard) -> [UUID] {
        var t = load(d)
        let added = t.update(catalogIDs: catalogIDs, now: now)
        save(t, d)
        return added
    }
}
