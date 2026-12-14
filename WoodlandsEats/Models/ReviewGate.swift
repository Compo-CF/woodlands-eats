import Foundation

/// v3.2: when the App Store rating prompt may be shown (house 5.6.3 rule, see
/// `~/.claude/portfolio/playbooks/app-store-connect.md`).
///
/// Eligible only when ALL hold:
/// - 2nd or later launch, and 2+ days since the first open we recorded
/// - 5+ ranked spots (a real engagement count)
/// - not already asked in this app version, and 120+ days since the last ask
/// Callers ask only at a happy moment (rank-up celebration dismissed, a new S-tier pick),
/// never right after a purchase.
///
/// Replaces the v1.5 one-time-ever Critic prompt, which left most users never asked.
struct ReviewGate {
    struct State: Equatable {
        var launchCount: Int = 0
        var firstOpen: Date?
        var lastAsked: Date?
        var lastAskedVersion: String?
    }

    static let minLaunches = 2
    static let minDaysSinceFirstOpen = 2.0
    static let minRanked = 5
    static let floorDays = 120.0

    var state: State

    func isEligible(now: Date, rankedCount: Int, appVersion: String) -> Bool {
        guard state.launchCount >= Self.minLaunches,
              let first = state.firstOpen,
              now.timeIntervalSince(first) >= Self.minDaysSinceFirstOpen * 86_400,
              rankedCount >= Self.minRanked
        else { return false }
        if state.lastAskedVersion == appVersion { return false }
        if let last = state.lastAsked, now.timeIntervalSince(last) < Self.floorDays * 86_400 {
            return false
        }
        return true
    }

    mutating func recordLaunch(now: Date) {
        state.launchCount += 1
        if state.firstOpen == nil { state.firstOpen = now }
    }

    mutating func recordAsked(now: Date, appVersion: String) {
        state.lastAsked = now
        state.lastAskedVersion = appVersion
    }
}

/// UserDefaults persistence for `ReviewGate` (kept out of the struct so tests stay pure).
enum ReviewGateStore {
    private static let launchesKey = "WoodlandsEats.review.launches"
    private static let firstOpenKey = "WoodlandsEats.review.firstOpen"
    private static let lastAskedKey = "WoodlandsEats.review.lastAsked"
    private static let lastVersionKey = "WoodlandsEats.review.lastAskedVersion"
    // The v1.5 one-shot flag (`hasSeenReviewPrompt.v1.5`) is intentionally ignored: anyone
    // asked under it was asked in 2026-06..11, and iOS itself caps prompts at 3 per 365 days.

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    static func load(_ d: UserDefaults = .standard) -> ReviewGate {
        var s = ReviewGate.State()
        s.launchCount = d.integer(forKey: launchesKey)
        if let t = d.object(forKey: firstOpenKey) as? Double { s.firstOpen = Date(timeIntervalSince1970: t) }
        if let t = d.object(forKey: lastAskedKey) as? Double { s.lastAsked = Date(timeIntervalSince1970: t) }
        s.lastAskedVersion = d.string(forKey: lastVersionKey)
        return ReviewGate(state: s)
    }

    static func save(_ gate: ReviewGate, _ d: UserDefaults = .standard) {
        let s = gate.state
        d.set(s.launchCount, forKey: launchesKey)
        if let f = s.firstOpen { d.set(f.timeIntervalSince1970, forKey: firstOpenKey) }
        if let l = s.lastAsked { d.set(l.timeIntervalSince1970, forKey: lastAskedKey) }
        if let v = s.lastAskedVersion { d.set(v, forKey: lastVersionKey) }
    }

    /// Call once per cold launch.
    static func recordLaunch(now: Date = .now, _ d: UserDefaults = .standard) {
        var gate = load(d)
        gate.recordLaunch(now: now)
        save(gate, d)
    }

    static func isEligible(rankedCount: Int, now: Date = .now, _ d: UserDefaults = .standard) -> Bool {
        load(d).isEligible(now: now, rankedCount: rankedCount, appVersion: appVersion)
    }

    static func recordAsked(now: Date = .now, _ d: UserDefaults = .standard) {
        var gate = load(d)
        gate.recordAsked(now: now, appVersion: appVersion)
        save(gate, d)
    }
}
