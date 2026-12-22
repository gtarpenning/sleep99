import SwiftUI

/// What happened before last night: automatic tags first, then the user's own.
struct BeforeLastNightView: View {
    let viewModel: InsightsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DSSectionHeader(title: "Before last night")
                .padding(.horizontal, 20)
            SleepTagBarView(store: viewModel.tagStore, date: Date()) {
                ForEach(viewModel.lastNightTags) { found in
                    NavigationLink(value: found.tag) {
                        AutoTagChip(tag: found.tag, isRemoved: found.isRemoved)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
