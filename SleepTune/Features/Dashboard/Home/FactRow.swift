import SwiftUI

/// "Weekdays      52 ms", one of a list in a card.
struct FactRow<Value: View>: View {
    let name: String
    @ViewBuilder let value: Value

    var body: some View {
        HStack(spacing: 8) {
            Text(name)
                .font(.subheadline)
                .foregroundStyle(DS.textSecondary)
            Spacer(minLength: 8)
            value
                .font(.callout.weight(.semibold))
                .foregroundStyle(DS.textPrimary)
        }
        .frame(minHeight: 46)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

extension FactRow where Value == Text {
    init(_ name: String, _ value: String) {
        self.init(name: name) { Text(value) }
    }
}

extension FactRow where Value == DisclosureChevron {
    /// A row that opens another page.
    init(opening name: String) {
        self.init(name: name) { DisclosureChevron() }
    }
}
