import SwiftUI

struct InsightsEmptyView: View {
    var body: some View {
        ContentUnavailableView(
            "Nothing to compare yet",
            systemImage: "sparkles",
            description: Text("Tag what you did before bed. After \(InsightEngine.minimumNights) nights with a tag and \(InsightEngine.minimumNights) without, you'll see what it changes.")
        )
        .foregroundStyle(DS.textSecondary)
    }
}
