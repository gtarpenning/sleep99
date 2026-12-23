import SwiftUI

/// An icon, a name with a line under it, and what there is to say about it.
struct IconRow<Trailing: View>: View {
    let icon: String
    let name: String
    let subtitle: String
    var opens = true
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(DS.textPrimary)
                .frame(width: 38, height: 38)
                .background(DS.surfaceHigh, in: .rect(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(DS.textPrimary)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
            }
            Spacer(minLength: 8)
            trailing
            if opens {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(DS.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(14)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
