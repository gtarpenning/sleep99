import SwiftUI

/// The one value a page is about, with a line that says what to make of it.
struct BigValue: View {
    let value: String
    let line: String
    var color = DS.textPrimary
    @ScaledMetric(relativeTo: .largeTitle) private var size = 56

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: min(size, 84), weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text(line)
                .font(.callout)
                .foregroundStyle(DS.textSecondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
