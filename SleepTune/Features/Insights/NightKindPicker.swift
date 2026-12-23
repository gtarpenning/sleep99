import SwiftUI

struct NightKindPicker: View {
    @Binding var kind: NightKind

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Nights", selection: $kind) {
                ForEach(NightKind.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            if let explanation = kind.explanation {
                Text(explanation)
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
            }
        }
    }
}
