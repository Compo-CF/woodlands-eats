import SwiftUI
// StoreKit provides the EnvironmentValues.requestReview extension —
// without this import, `\.requestReview` can't be resolved as an
// EnvironmentValues key path and the compiler emits 'Cannot infer
// key path type from context'.
import StoreKit

struct ContentView: View {
    @Environment(CloudKitService.self) private var cloudKit
    @Environment(RestaurantStore.self) private var store
    @Environment(TierListStore.self) private var tierStore
    @Environment(VisitedStore.self) private var visitedStore
    @Environment(FriendsStore.self) private var friendsStore
    @Environment(NotificationService.self) private var notifications
    @Environment(PurchaseStore.self) private var purchases
    @Environment(TabRouter.self) private var tabRouter
    /// v1.7 Feature G: scene-active observer drives cross-device merge.
    @Environment(\.scenePhase) private var scenePhase

    /// v1.4: gates the rank-up celebration. Stores the displayName of
    /// the most-recently-celebrated FoodieRank so we don't show the
    /// sheet twice for the same tier. Empty on a fresh install — set
    /// in .task as a one-time silent migration (so v1.3 → v1.4
    /// upgraders with 30+ placements don't get spammed for tiers they
    /// already earned).
    @AppStorage("WoodlandsEats.lastCelebratedRank") private var lastCelebratedRank = ""
    /// v1.5: one-shot flags for the milestone prompts. Keys suffix-
    /// versioned so a future major release can re-ask (bump to .v1.6
    /// in a later major and users get one more chance to engage).
    @AppStorage("WoodlandsEats.hasSeenReviewPrompt.v1.5") private var hasSeenReviewPrompt = false
    /// v1.7 Feature I: one-time gate for the orphan-placement cleanup.
    /// Set after first successful run so we don't pay the CloudKit-walk
    /// cost again — re-seeds in future versions can bump the key suffix
    /// to re-run.
    @AppStorage("WoodlandsEats.hasCleanedOrphans.v1.7") private var hasCleanedOrphans = false
    /// v1.5: Apple's native review-request action. Internally capped
    /// by Apple to 3 prompts/year regardless of how often we call it,
    /// so the hasSeenReviewPrompt flag is just to control WHEN we ask.
    @Environment(\.requestReview) private var requestReview
    @State private var celebratingRank: FoodieRank?
    /// v1.5: remembers which tier just got celebrated so the onDismiss
    /// of the celebration sheet can fire the right secondary prompt
    /// (review at Critic). Cleared after handling.
    @State private var pendingPostCelebrationRank: FoodieRank?
    /// Guards .onChange against firing celebrations during the launch-
    /// time CloudKit restore (which retroactively sets placements from
    /// 0 to the user's actual count). Flipped to true at the end of
    /// .task once we've absorbed any restored data and migrated the
    /// lastCelebratedRank baseline.
    @State private var hasFinishedLaunchSync = false
    /// v2.1: restaurant to open in detail after tapping a "new restaurant"
    /// push notification (routed via NotificationService.pendingRestaurantID).
    @State private var deepLinkedRestaurant: Restaurant?
    /// v2.1: the occasional tip reminder (eligibility gated in PurchaseStore).
    @State private var showTipReminder = false
    /// v3.1: one-shot gate for the notifications value-moment prompt (after the 3rd rank).
    @AppStorage("WoodlandsEats.hasOfferedNotifPrompt") private var hasOfferedNotifPrompt = false
    /// v3.1: drives the explainer alert shown before the system notification prompt.
    @State private var showNotifExplainer = false
    var body: some View {
        @Bindable var tabRouter = tabRouter
        TabView(selection: $tabRouter.selectedTab) {
            MapTabView()
                .tag(AppTab.map)
                .tabItem { Label("Map", systemImage: "map") }
            ListTabView()
                .tag(AppTab.browse)
                .tabItem { Label("Browse", systemImage: "fork.knife") }
            MyTiersView()
                .tag(AppTab.myTiers)
                .tabItem { Label("My Tiers", systemImage: "list.number") }
            CommunityTiersView()
                .tag(AppTab.community)
                .tabItem { Label("Community", systemImage: "person.3.fill") }
            ProfileView()
                .tag(AppTab.profile)
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
        }
        .task {
            await cloudKit.refreshClosureCounts()
            // v1.5: mirror CloudKit's confirmed-closed set into the
            // store so Map + Browse drop closed spots from discovery.
            store.confirmedClosedIDs = cloudKit.confirmedClosedIDs
            // v1.5 (build 48): warm the Community/Pros tier caches in
            // the background. Fire-and-forget — the user can tap into
            // Community before this finishes and the existing stale-
            // while-revalidate cache still handles it; by the time
            // they DO tap, the cache is fresh and the in-tab refresh
            // is invisible.
            Task {
                await CommunityTiersView.prefetchCache(via: cloudKit)
            }
            await store.refreshLive(via: cloudKit)
            // Build 36: hydrate the local tier cache from CloudKit on
            // launch so reinstalls / device restores don't appear to lose
            // ranking data. Only fires when local cache is empty — see
            // TierListStore.restoreFromCloud for the guard rationale.
            await tierStore.restoreFromCloud(via: cloudKit)
            // v1.3: same idea for the personal visited list. Recovers
            // visited badges after reinstall and pulls in updates from
            // other devices (toggled on iPhone, restored next iPad launch).
            await visitedStore.restoreFromCloud(via: cloudKit)
            // v2.0 Feature 3: hydrate the follow graph after reinstall /
            // on a fresh device. Only runs when local is empty.
            await friendsStore.restoreFromCloud(via: cloudKit)
            // v1.4: silent rank-migration baseline. After the CloudKit
            // restore has settled, stamp lastCelebratedRank to match
            // wherever the user actually is so future .onChange events
            // only fire celebrations for genuinely-new tier-ups.
            //  • Fresh install with 0 placements → stamps "Newcomer"
            //    (sentinel; the first real celebration is Foodie at 5).
            //  • v1.3 user with 30 placements → stamps "Connoisseur"
            //    silently; next celebration is Tastemaker at 60.
            //  • Returning v1.4 user — lastCelebratedRank is whatever
            //    they earned last session; only bump if restore brought
            //    them up further (unlikely but possible cross-device).
            let restoredRank = FoodieRank.from(placementCount: tierStore.placements.count)
            if lastCelebratedRank.isEmpty {
                lastCelebratedRank = restoredRank?.displayName ?? FoodieRank.newcomer.displayName
            } else if let restoredRank,
                      let lastIdx = FoodieRank.allCases.firstIndex(where: { $0.displayName == lastCelebratedRank }),
                      restoredRank.rawValue > lastIdx {
                // CloudKit restore lifted the user past the last
                // recorded tier — sync silently rather than fire a
                // celebration for a tier earned on another device.
                lastCelebratedRank = restoredRank.displayName
            }
            hasFinishedLaunchSync = true

            // v3.2: count this launch for the review gate, then diff the catalog for New in Town.
            ReviewGateStore.recordLaunch()
            await ingestNewSpots()

            // v1.7 Feature I: one-time orphan cleanup. After the restores
            // settle, drop any local placements / visits referencing
            // restaurants no longer in the catalog (dedup-merged or
            // removed across re-seeds) and delete the corresponding
            // CloudKit Placement records so they stop polluting the
            // community aggregates. Gated by hasCleanedOrphans so it
            // only runs once per device.
            if !hasCleanedOrphans {
                await tierStore.cleanupOrphans(via: cloudKit, against: store.restaurants)
                await visitedStore.cleanupOrphans(via: cloudKit, against: store.restaurants)
                hasCleanedOrphans = true
            }

            // v2.1: gentle, infrequent tip reminder. All cadence/opt-out
            // logic lives in PurchaseStore; only fire if nothing else is
            // already on screen. Recording it here resets the 60-day clock.
            if celebratingRank == nil, deepLinkedRestaurant == nil,
               purchases.tipReminderEligible {
                purchases.recordTipPromptShown()
                showTipReminder = true
            }

            // v3.1: local notifications (Night Out reminder etc. — see NotificationScheduler).
            NotificationScheduler.shared.registerAsDelegate()
            NotificationScheduler.shared.rankedSpotCount = { tierStore.rankedCount }
            await NotificationScheduler.shared.rescheduleAll()
            // If a tapped notification cold-launched the app, honor its route now.
            if let url = NotificationScheduler.pendingRoute {
                NotificationScheduler.pendingRoute = nil
                routeNotification(url)
            }
        }
        // v1.7 Feature G: cross-device live-ish sync. When the scene
        // returns to .active from .inactive/.background (app switcher
        // return, or unlock, or returning from another app), merge any
        // CloudKit-side updates into local. Picks up placements / visits
        // made on another device since the last foreground.
        // Only fires after the initial .task launch sync has settled —
        // before that we're still hydrating from scratch and the merge
        // would just duplicate work.
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active, hasFinishedLaunchSync else { return }
            Task {
                await tierStore.mergeFromCloud(via: cloudKit)
                await visitedStore.mergeFromCloud(via: cloudKit)
                // v3.2: the Pages catalog may have grown since launch.
                await store.refreshFromRemoteIfStale()
                await ingestNewSpots()
                // v3.1: re-assert local notifications (iOS drops pending requests past a cap).
                await NotificationScheduler.shared.rescheduleAll()
            }
        }
        // v2.1: tapped a "new restaurant" push → open that restaurant. If the
        // freshly-added LiveRestaurant isn't in the local catalog yet (warm
        // launch before a refresh), pull live records once, then present.
        .onChange(of: notifications.pendingRestaurantID) { _, id in
            guard let id else { return }
            Task {
                if let r = store.restaurants.first(where: { $0.id == id }) {
                    deepLinkedRestaurant = r
                } else {
                    await store.refreshLive(via: cloudKit)
                    deepLinkedRestaurant = store.restaurants.first(where: { $0.id == id })
                }
                notifications.pendingRestaurantID = nil
            }
        }
        .sheet(item: $deepLinkedRestaurant) { r in
            NavigationStack { RestaurantDetailView(restaurant: r) }
        }
        .sheet(isPresented: $showTipReminder) { TipReminderView() }
        // v3.1: a tapped local notification posts its stier:// route here.
        // v3.2: so do Siri intents and stier:// deep links (WoodlandsEatsApp.onOpenURL).
        .onReceive(NotificationCenter.default.publisher(for: .stierOpenRoute)) { note in
            if let url = note.object as? URL {
                NotificationScheduler.pendingRoute = nil
                routeNotification(url)
            }
        }
        // v3.2: a Siri intent / notification that cold-launched the app; don't wait for the
        // CloudKit restores at the end of .task.
        .onAppear {
            if let url = NotificationScheduler.pendingRoute {
                NotificationScheduler.pendingRoute = nil
                routeNotification(url)
            }
        }
        // v3.1: explainer shown before the system notification prompt (value moment).
        .alert("Get a weekly nudge?", isPresented: $showNotifExplainer) {
            Button("Turn on notifications") { Task { await NotificationScheduler.shared.requestAuthorization() } }
            Button("Not now", role: .cancel) { }
        } message: {
            Text("A quick weekly reminder to plan a night out from your tiers — plus new spots and friend activity. No spam; change it anytime in Settings.")
        }
        .onChange(of: tierStore.placements.count) { _, newCount in
            // Suppress all celebrations until launch sync settles —
            // otherwise restoreFromCloud's retroactive jump from 0 to
            // N would trigger a spurious celebration for the user's
            // existing rank on every app launch.
            guard hasFinishedLaunchSync else { return }
            // v3.1: after the user has ranked a few spots, offer notifications once (value moment).
            if !hasOfferedNotifPrompt, newCount >= 3 {
                hasOfferedNotifPrompt = true
                Task { if await NotificationScheduler.shared.isUndetermined() { showNotifExplainer = true } }
            }
            // Newcomer is skipped — too quiet a milestone to interrupt
            // the flow on a first placement.
            guard let current = FoodieRank.from(placementCount: newCount),
                  current != .newcomer,
                  current.displayName != lastCelebratedRank else { return }
            celebratingRank = current
            pendingPostCelebrationRank = current
            lastCelebratedRank = current.displayName
        }
        // v3.2: a new S-tier pick is a happy moment for the (gated) review prompt.
        .onChange(of: tierStore.lastNewSTierAt) { _, at in
            guard at != nil, hasFinishedLaunchSync, celebratingRank == nil else { return }
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                if celebratingRank == nil { askForReviewIfEligible() }
            }
        }
        .sheet(item: $celebratingRank, onDismiss: handlePostCelebration) { rank in
            RankCelebrationView(rank: rank, placementCount: tierStore.placements.count)
        }
    }

    /// v1.5: fires after a rank-up celebration sheet dismisses. Drives the
    /// milestone-specific secondary prompt — the App Store review request at
    /// Critic. (v2.0: the Connoisseur Ko-fi tip prompt was removed for App
    /// Review Guideline 3.1.1 — donations for a digital service must use IAP,
    /// not an external link.) Other tier-ups get just the celebration.
    private func handlePostCelebration() {
        guard let rank = pendingPostCelebrationRank else { return }
        pendingPostCelebrationRank = nil

        // v3.2: any rank-up (Foodie at 5 and above) is a happy moment; ReviewGate applies the
        // house 5.6.3 rule (2nd+ launch, 2+ days, 5+ ranks, once per version, 120-day floor).
        if rank != .newcomer { askForReviewIfEligible() }
    }

    /// v3.2: the only path to the App Store rating prompt.
    private func askForReviewIfEligible() {
        guard ReviewGateStore.isEligible(rankedCount: tierStore.rankedCount) else { return }
        ReviewGateStore.recordAsked()
        hasSeenReviewPrompt = true
        requestReview()
    }

    /// v3.2 New in Town: stamp spots this device hasn't seen and queue the alert for a new batch.
    @MainActor
    private func ingestNewSpots() async {
        let added = NewSpotsStore.ingest(catalogIDs: store.catalogIDs)
        store.refreshNewSpots()
        guard !added.isEmpty else { return }
        let addedSet = Set(added)
        let visible = store.restaurants.filter { addedSet.contains($0.id) && !store.confirmedClosedIDs.contains($0.id) }
        guard !visible.isEmpty else { return }
        await NotificationScheduler.shared.announceNewSpots(count: visible.count, sampleName: visible.first?.name)
    }

    /// v3.1: route a tapped local notification (stier://…) to the right tab / sheet.
    /// v3.2: also the single router for Siri/App Intents and stier:// deep links
    /// (nightout, new, community, mytiers, search?q=).
    private func routeNotification(_ url: URL) {
        guard url.scheme == "stier" else { return }
        switch url.host {
        case "nightout":
            tabRouter.selectedTab = .map
            tabRouter.pendingNightOut = true
        case "community":
            tabRouter.selectedTab = .community
        case "new":
            tabRouter.selectedTab = .browse
            tabRouter.pendingNewSpots = true
        case "mytiers":
            tabRouter.selectedTab = .myTiers
        case "search":
            let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "q" })?.value ?? ""
            tabRouter.selectedTab = .browse
            store.filter.searchText = q
            // A clear name hit ("Find Goode Company in S-Tier Eats") opens the restaurant itself.
            let catalog = store.restaurants.filter { !store.confirmedClosedIDs.contains($0.id) }
            if let best = SearchMatcher.ranked(catalog, query: q).first,
               SearchMatcher.normalize(best.name).hasPrefix(SearchMatcher.normalize(q)),
               !SearchMatcher.normalize(q).isEmpty {
                deepLinkedRestaurant = best
            }
        default:
            break
        }
    }
}
