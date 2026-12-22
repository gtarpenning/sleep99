import SwiftUI

struct CloseButton: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button("Close", systemImage: "xmark") { dismiss() }
            .labelStyle(.iconOnly)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(DS.textSecondary)
            .frame(width: 28, height: 28)
            .background(DS.surface, in: .circle)
            .overlay(Circle().strokeBorder(DS.border, lineWidth: 0.5))
    }
}
