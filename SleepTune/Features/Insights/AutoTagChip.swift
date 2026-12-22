import SwiftUI

/// A tag read from Health. Drawn apart from the user's own tags: it has an
/// icon, and opens instead of switching.
struct AutoTagChip: View {
    let tag: AutoTag
    let isRemoved: Bool

    var body: some View {
        Label(tag.name, systemImage: tag.icon)
            .font(.footnote.weight(.semibold))
            .strikethrough(isRemoved)
            .foregroundStyle(isRemoved ? DS.textTertiary : DS.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(isRemoved ? DS.surface : DS.purpleDim.opacity(0.7), in: .capsule)
            .overlay(Capsule().strokeBorder(isRemoved ? DS.border : DS.purple, lineWidth: 1))
            .accessibilityLabel(isRemoved ? "\(tag.name), taken off" : "\(tag.name), tagged for you")
    }
}
