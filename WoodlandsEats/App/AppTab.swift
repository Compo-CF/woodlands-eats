import SwiftUI
import Observation

/// v1.5: tab identity enum. Used by ContentView's TabView selection
/// binding so child views can programmatically switch tabs (e.g., the
/// rank icon shortcut in Map/Browse → Profile).
enum AppTab: Hashable {
    case map, browse, myTiers, community, profile
}

/// v1.5: programmatic-tab-switching channel. ContentView constructs
/// one and injects it via @Environment. Child views read it and set
/// `selectedTab` to switch tabs from anywhere in the view hierarchy.
///
/// Implemented as an @Observable class rather than an EnvironmentKey
/// + Binding pair because Swift's type checker has trouble inferring
/// the key-path type through generic Binding<T> in EnvironmentValues
/// extensions — the @Observable + Environment(Type.self) pattern
/// sidesteps that ambiguity cleanly on iOS 17+.
@Observable
final class TabRouter {
    /// UI tests pass `-UITestStartTab browse` (the launch argument lands in UserDefaults) to start
    /// off the Map: its ~4,700 pins make the accessibility tree too big for XCUITest queries.
    /// Without the argument (every real launch) the app opens on the Map as before.
    var selectedTab: AppTab = UserDefaults.standard.string(forKey: "UITestStartTab") == "browse" ? .browse : .map
    /// v3.1: set by a tapped "Night Out" notification (stier://nightout). MapTabView observes it
    /// and presents the Plan-a-Night-Out sheet, then resets it to false.
    var pendingNightOut = false
    /// v3.1.1: set by the Best of 2026 deep link (stier://bestof2026, the App Store
    /// In-App Event card). CommunityTiersView presents the board, then resets it.
    var pendingBestOf = false
    /// v3.1.1: set by the Date Night Tiers deep link (stier://datenight, Valentine In-App Event).
    var pendingDateNight = false
    /// v3.2: set by stier://new (New in Town alert, Siri). ListTabView presents the shelf.
    var pendingNewSpots = false
    /// v3.2: set by the Siri "find a restaurant" intent; ContentView opens its detail sheet.
    var pendingRestaurantID: UUID?
}
