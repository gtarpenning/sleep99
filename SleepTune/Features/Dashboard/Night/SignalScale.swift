import SwiftUI

/// Highest, middle and lowest value of a `SignalLine`, next to it.
struct SignalScale: View {
    let range: ClosedRange<Double>?

    var body: some View {
        VStack(alignment: .trailing) {
            if let range {
                Text(range.upperBound, format: .number.precision(.fractionLength(0)))
                Spacer()
                Text((range.lowerBound + range.upperBound) / 2, format: .number.precision(.fractionLength(0)))
                Spacer()
                Text(range.lowerBound, format: .number.precision(.fractionLength(0)))
            }
        }
        .font(.caption)
        .foregroundStyle(DS.textSecondary)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}
