import SwiftUI

struct BodyAgePartRow: View {
    let part: BodyAge.Part

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(part.name)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(DS.textPrimary)
                Text("\(part.text(part.value)), typical \(part.text(part.typical))")
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
            }
            Spacer(minLength: 8)
            Text(part.yearsText)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(abs(part.years) < 0.05 ? DS.textSecondary : part.years < 0 ? DS.green : DS.orange)
        }
        .frame(minHeight: 58)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(part.name), \(part.text(part.value)), typical is \(part.text(part.typical))")
        .accessibilityValue("\(part.yearsText) years")
    }
}
