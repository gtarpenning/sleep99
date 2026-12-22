import SwiftUI

/// "How it is measured", which opens in place.
struct MeasuredRow: View {
    let text: String
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { isOpen.toggle() }
            } label: {
                FactRow(name: "How it is measured") {
                    DisclosureChevron()
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Closes the explanation" : "Opens the explanation")
            if isOpen {
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(DS.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 14)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
