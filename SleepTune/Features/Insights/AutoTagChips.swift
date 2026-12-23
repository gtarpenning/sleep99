import SwiftUI

/// What was tagged for the user before last night. Each opens the way to take it off.
struct AutoTagChips: View {
    let viewModel: InsightsViewModel

    var body: some View {
        ForEach(viewModel.lastNightTags) { found in
            NavigationLink(value: HomeRoute.autoTag(found.tag)) {
                AutoTagChip(tag: found.tag, isRemoved: found.isRemoved)
            }
            .buttonStyle(.plain)
        }
    }
}
