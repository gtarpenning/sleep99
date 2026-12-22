import SwiftUI

/// The frame every page opened from home shares.
struct DetailPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 18) { content }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
        .background(DS.bg)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
