import SwiftUI

/// v3.2 "New in Town": spots that landed in the catalog in the last 30 days (see
/// NewSpotsTracker). Reached from the Browse shelf, the New in Town notification and
/// Siri ("What's new in S-Tier Eats").
struct NewInTownView: View {
    @Environment(RestaurantStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if !store.newSpots.isEmpty {
                    Section {
                        ForEach(store.newSpots) { r in
                            NavigationLink(value: r) {
                                RestaurantRow(restaurant: r)
                            }
                        }
                    } footer: {
                        Text("Spots added to S-Tier Eats in the last 30 days. Rank one and you help set its community tier.")
                    }
                }
            }
            .screenBackground()
            .overlay {
                if store.newSpots.isEmpty {
                    ContentUnavailableView {
                        Label("Nothing new yet", systemImage: "sparkles")
                    } description: {
                        Text("When new restaurants are added near you, they show up here first. Know a spot we're missing? Suggest it from Profile.")
                    }
                }
            }
            .navigationTitle("New in Town")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Restaurant.self) { r in
                RestaurantDetailView(restaurant: r)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

/// Compact Browse shelf row that opens New in Town. Shown only when there are new spots
/// and no search/filter is active.
struct NewInTownShelf: View {
    let spots: [Restaurant]
    let rankedIDs: Set<UUID>
    let onOpen: () -> Void

    private var unranked: Int { spots.filter { !rankedIDs.contains($0.id) }.count }

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 36, height: 36)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text("New in Town")
                        .font(.headline)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(12)
            .background(Color.cardSurface, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.cardBorder, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("New in Town. \(subtitle)")
        .accessibilityHint("Opens the list of newly added restaurants.")
    }

    private var subtitle: String {
        let names = spots.prefix(2).map(\.name).joined(separator: ", ")
        let count = spots.count
        let lead = count == 1 ? "1 new spot" : "\(count) new spots"
        let tail = unranked > 0 ? "" : " · all ranked"
        return "\(lead): \(names)\(count > 2 ? "…" : "")\(tail)"
    }
}
