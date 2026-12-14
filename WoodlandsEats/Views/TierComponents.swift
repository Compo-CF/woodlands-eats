import SwiftUI

/// Small colored letter chip showing a tier (S/A/B/C/F).
struct TierBadge: View {
    let tier: Tier
    var size: CGFloat = 28

    var body: some View {
        Text(tier.label)
            .font(.grotesk(size * 0.58, .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tier.color, in: RoundedRectangle(cornerRadius: size * 0.28))
            // v3.2: VoiceOver reads "S tier" instead of the bare letter.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(tier.label) tier")
    }
}

/// Horizontal S A B C F selector. Tapping a tier sets it; tapping the
/// currently-selected tier again clears the placement.
struct TierPicker: View {
    let current: Tier?
    let onSelect: (Tier) -> Void
    let onClear: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Tier.allCases) { tier in
                Button {
                    if current == tier { onClear() } else { onSelect(tier) }
                } label: {
                    Text(tier.label)
                        .font(.grotesk(20, .bold))
                        .foregroundStyle(current == tier ? .white : tier.color)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(current == tier ? tier.color : tier.color.opacity(0.15))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(tier.color, lineWidth: current == tier ? 0 : 1.5)
                        )
                }
                .buttonStyle(.plain)
                // v3.2: meaningful VoiceOver ("S tier, Elite — always worth it, selected").
                .accessibilityLabel("\(tier.label) tier, \(tier.blurb)")
                .accessibilityAddTraits(current == tier ? .isSelected : [])
                .accessibilityHint(current == tier ? "Double-tap to remove your ranking." : "Double-tap to rank it \(tier.label) tier.")
            }
        }
        // v3.2: light haptic whenever the user sets, changes or clears a tier.
        .sensoryFeedback(.selection, trigger: current)
    }
}
