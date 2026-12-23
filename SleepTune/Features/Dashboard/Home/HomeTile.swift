import SwiftUI

/// Small card with one big value: a title, the value with room for a picture
/// next to it, and one more thing under it.
struct HomeTile<Picture: View, Footer: View>: View {
    let title: String
    let value: String
    var color = DS.textPrimary
    @ViewBuilder let picture: Picture
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(DS.textSecondary)
            HStack(spacing: 8) {
                Text(value)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(color)
                Spacer(minLength: 0)
                picture
            }
            .frame(minHeight: 28)
            footer
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .padding(.horizontal, 14)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .dsCard()
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
