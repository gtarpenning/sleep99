import SwiftUI

struct DayArrowButton: View {
    let title: String
    let icon: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(title, systemImage: icon, action: action)
            .labelStyle(.iconOnly)
            .font(.callout.weight(.semibold))
            .foregroundStyle(isEnabled ? DS.textSecondary : DS.textTertiary)
            .frame(width: 44, height: 44)
            .background(DS.surface, in: .circle)
            .overlay(Circle().strokeBorder(DS.border, lineWidth: 1))
            .buttonStyle(.plain)
    }
}
