import SwiftUI

struct DisclosureChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(DS.textSecondary)
            .accessibilityHidden(true)
    }
}
