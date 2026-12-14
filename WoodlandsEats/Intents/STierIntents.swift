import AppIntents
import Foundation

/// v3.2 Siri & Shortcuts. Every intent opens the app and hands a `stier://` route to the same
/// router a tapped notification uses (ContentView.routeNotification), so there is one routing
/// path for notifications, deep links and Siri. App Shortcuts below need no user setup: they
/// show in Spotlight, the Shortcuts app and Siri as soon as 3.2 is installed.

enum IntentRoute {
    @MainActor
    static func open(_ url: URL) {
        // Cold launch: ContentView reads this on appear. Warm: it observes the notification.
        NotificationScheduler.pendingRoute = url
        NotificationCenter.default.post(name: .stierOpenRoute, object: url)
    }

    /// `stier://search?q=<query>` with the query safely encoded.
    static func searchURL(_ query: String) -> URL {
        var c = URLComponents()
        c.scheme = "stier"
        c.host = "search"
        c.queryItems = [URLQueryItem(name: "q", value: query)]
        return c.url ?? URL(string: "stier://search")!
    }
}

struct PlanNightOutIntent: AppIntent {
    static let title: LocalizedStringResource = "Plan a Night Out"
    static let description = IntentDescription("Get tonight's restaurant pick from your tiers and the community's.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentRoute.open(URL(string: NotificationScheduler.Route.nightOut.rawValue)!)
        return .result()
    }
}

struct ShowMyTiersIntent: AppIntent {
    static let title: LocalizedStringResource = "Show My Tiers"
    static let description = IntentDescription("Open your S to F tier list.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentRoute.open(URL(string: "stier://mytiers")!)
        return .result()
    }
}

struct NewInTownIntent: AppIntent {
    static let title: LocalizedStringResource = "What's New in Town"
    static let description = IntentDescription("See restaurants added to S-Tier Eats in the last 30 days.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentRoute.open(URL(string: NotificationScheduler.Route.newSpots.rawValue)!)
        return .result()
    }
}

struct SearchRestaurantsIntent: AppIntent {
    static let title: LocalizedStringResource = "Search Restaurants"
    static let description = IntentDescription("Search S-Tier Eats by name, dish, cuisine or area. An exact name match opens that restaurant.")
    static let openAppWhenRun = true

    @Parameter(title: "Search", requestValueDialog: "What are you hungry for?")
    var query: String

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentRoute.open(IntentRoute.searchURL(query))
        return .result()
    }
}

struct STierShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PlanNightOutIntent(),
            phrases: [
                "Where should we eat with \(.applicationName)",
                "Plan a night out with \(.applicationName)",
                "Pick a restaurant with \(.applicationName)",
            ],
            shortTitle: "Plan a Night Out",
            systemImageName: "sparkles"
        )
        AppShortcut(
            intent: ShowMyTiersIntent(),
            phrases: [
                "Show my tiers in \(.applicationName)",
                "Open my \(.applicationName) tier list",
            ],
            shortTitle: "My Tiers",
            systemImageName: "list.number"
        )
        AppShortcut(
            intent: NewInTownIntent(),
            phrases: [
                "What's new in \(.applicationName)",
                "Show new restaurants in \(.applicationName)",
            ],
            shortTitle: "New in Town",
            systemImageName: "fork.knife"
        )
        AppShortcut(
            intent: SearchRestaurantsIntent(),
            phrases: [
                "Search \(.applicationName)",
                "Find a restaurant in \(.applicationName)",
            ],
            shortTitle: "Search",
            systemImageName: "magnifyingglass"
        )
    }
}
