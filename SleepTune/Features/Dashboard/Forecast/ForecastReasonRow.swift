import SwiftUI

/// "Hours awake  ──▇▇ +2", to the right when it raises the heart rate and to the left when it lowers it.
struct ForecastReasonRow: View {
    /// Beats a minute that fill half the track.
    private static let widest = 5.0

    @Environment(\.dynamicTypeSize) private var textSize
    let name: String
    let beats: Double

    var body: some View {
        let isSmall = beats.rounded() == 0
        let color = isSmall ? DS.quietBar : beats > 0 ? DS.orange : DS.green
        HStack(spacing: 10) {
            Text(name)
                .font(.subheadline)
                .foregroundStyle(DS.textPrimary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            // Large text needs the room; the number says the same.
            if !textSize.isAccessibilitySize {
                Canvas { context, size in
                    let middle = size.width / 2, length = min(abs(beats) / Self.widest, 1) * middle
                    context.fill(Path(CGRect(x: middle - 0.5, y: 0, width: 1, height: size.height)), with: .color(DS.usualRange))
                    let bar = CGRect(x: beats > 0 ? middle : middle - length, y: 1, width: length, height: size.height - 2)
                    context.fill(Path(roundedRect: bar, cornerRadius: 3), with: .color(color))
                }
                .frame(width: 120, height: 12)
            }
            Text(EveningHeart.text(beats))
                .font(.system(.callout, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(isSmall ? DS.textSecondary : color)
                .frame(minWidth: 28, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue("\(EveningHeart.text(beats)) beats per minute")
    }
}
