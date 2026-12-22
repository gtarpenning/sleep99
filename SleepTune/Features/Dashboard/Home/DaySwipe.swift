import SwiftUI

/// Swipe sideways to go to the night before or after.
struct DaySwipe: ViewModifier {
    private static let distance = 56.0

    let onShift: (Int) -> Void

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            DragGesture(minimumDistance: 16).onEnded { drag in
                let sideways = drag.translation.width
                guard abs(sideways) > abs(drag.translation.height), abs(sideways) >= Self.distance else { return }
                onShift(sideways < 0 ? 1 : -1)
            }
        )
    }
}
