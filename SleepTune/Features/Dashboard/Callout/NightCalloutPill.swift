import SwiftUI

/// Under the score on a night that looks different. Shows the user's answer
/// once there is one.
struct NightCalloutPill: View {
    let callout: NightCallout
    /// The tags on the night.
    let answers: [String]
    let onTap: () -> Void

    var body: some View {
        let color = answers.isEmpty ? DS.orange : DS.textSecondary
        Button(action: onTap) {
            Label(answers.isEmpty ? callout.title : answers.formatted(.list(type: .and, width: .narrow)),
                  systemImage: answers.isEmpty ? "questionmark.circle" : "tag")
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(color)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(color.opacity(0.12), in: .capsule)
                .overlay(Capsule().strokeBorder(color.opacity(0.3), lineWidth: 0.5))
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows what was different and lets you say why")
    }
}
