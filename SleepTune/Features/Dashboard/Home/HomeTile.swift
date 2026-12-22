import SwiftUI

/// Small card with one big value: a title, the value with room for a picture
/// next to it, and a line that puts it in place.
struct HomeTile<Picture: View>: View {
    let title: String
    let value: String
    let detail: String
    @ViewBuilder let picture: Picture

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(DS.textSecondary)
            HStack(spacing: 8) {
                Text(value)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(DS.textPrimary)
                Spacer(minLength: 0)
                picture
            }
            .frame(minHeight: 28)
            Text(detail)
                .font(.footnote)
                .foregroundStyle(DS.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .dsCard()
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
