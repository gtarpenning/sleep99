import SwiftUI

/// Two cards of equal height next to each other, or under each other once the
/// text is too large for half the width.
struct SideBySide<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @ViewBuilder let content: Content

    var body: some View {
        if textSize.isAccessibilitySize {
            VStack(spacing: 12) { content }
        } else {
            HStack(spacing: 12) { content }
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
