import SwiftUI

struct NightCalloutSheet: View {
    let callout: NightCallout
    let date: Date
    let tagStore: SleepTagStore
    let onToggle: (String) -> Void
    let onDismiss: () -> Void
    @Environment(\.dismiss) private var dismiss

    /// The usual suspects, then the user's own tags.
    private var causes: [String] {
        NightCallout.causes + tagStore.availableTags.map(\.name).filter { name in
            !NightCallout.causes.contains { $0.lowercased() == name.lowercased() }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    FactCard {
                        ForEach(callout.readings) { ReadingRow(name: $0.metric.name, reading: $0) }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        DSSectionHeader(title: "What was it?")
                        FlowLayout(spacing: 8) {
                            ForEach(causes, id: \.self) { name in
                                TagPill(name: name, isActive: tagStore.tag(named: name).map { tagStore.isActive($0, for: date) } ?? false) {
                                    onToggle(name)
                                }
                            }
                        }
                        Button("Nothing I know of") {
                            onDismiss()
                            dismiss()
                        }
                        .font(.subheadline)
                        .foregroundStyle(DS.textSecondary)
                        .padding(.vertical, 10)
                    }
                }
                .padding(20)
            }
            .background(DS.bg)
            .navigationTitle(callout.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(DS.bg)
        .presentationCornerRadius(28)
    }
}
