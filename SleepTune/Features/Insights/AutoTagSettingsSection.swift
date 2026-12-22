import SwiftUI

/// Switches for the automatic tags, in Settings.
struct AutoTagSettingsSection: View {
    let store: AutoTagStore

    var body: some View {
        Section {
            ForEach(AutoTag.allCases) { tag in
                Toggle(isOn: Binding { !store.rules.switchedOff.contains(tag) } set: { store.setOn($0, for: tag) }) {
                    Label(tag.name, systemImage: tag.icon)
                        .foregroundStyle(DS.textPrimary)
                }
                .tint(DS.purple)
            }
        } header: {
            Text("Automatic tags")
                .font(.footnote.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(DS.textTertiary)
                .textCase(.uppercase)
        } footer: {
            Text("Read from Apple Health and measured against your own last \(AutoTag.window) nights.")
                .font(.caption2)
                .foregroundStyle(DS.textTertiary)
        }
        .listRowBackground(DS.surface)
        .listRowSeparatorTint(DS.border)
    }
}
