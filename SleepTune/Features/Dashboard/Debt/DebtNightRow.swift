import SwiftUI

struct DebtNightRow: View {
    let day: String
    let slept: String
    let difference: String
    let debt: String
    var isShort = false

    var body: some View {
        HStack(spacing: 8) {
            Text(day).frame(maxWidth: .infinity, alignment: .leading)
            Text(slept).frame(maxWidth: .infinity, alignment: .trailing)
            Text(difference)
                .foregroundStyle(isShort ? AnyShapeStyle(DS.orange) : AnyShapeStyle(.foreground))
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(debt).frame(maxWidth: 52, alignment: .trailing)
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .combine)
    }
}
